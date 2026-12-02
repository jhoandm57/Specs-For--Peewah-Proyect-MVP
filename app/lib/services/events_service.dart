import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import 'package:app/models/auth_user.dart';
import 'package:app/models/event.dart';

/// Por qué falló una operación con eventos.
enum EventsError { noAccess, notFound, network, unknown }

/// Error de eventos que las Screens traducen a un texto para el usuario.
class EventsServiceException implements Exception {
  final EventsError error;

  const EventsServiceException(this.error);

  @override
  String toString() => 'EventsServiceException($error)';
}

/// Única pieza que lee, edita y elimina eventos en Supabase (F-02, F-07).
class EventsService {
  final SupabaseClient _client;

  EventsService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static const eventColumns =
      'id, organization_id, name, modality, estimated_size, event_date, status, '
      'base_event_id, '
      'categories(name), '
      'registrations(count), '
      'form_fields(name, is_required, sort_order), '
      'activities(name, relative_day, activity_time), '
      'tasks(name, days_before_due, members(name)), '
      'recommendations(id, '
      'recommendation_blocks(id, type, suggested_content, decision, final_content, '
      'block_origins(events(name))), '
      'suggested_dates(type, suggested_days_before, decision, final_days_before))';

  Future<List<Event>> fetchEvents(AuthUser user) async {
    try {
      final rows = await _client
          .from('events')
          .select(eventColumns)
          .eq('organization_id', user.organizationId)
          .eq('status', 'configured')
          .eq('is_typical', false)
          .order('event_date', ascending: false);
      return (await _withBaseNames(rows)).map(Event.fromMap).toList();
    } catch (e) {
      throw _translate(e);
    }
  }

  Future<Event> fetchEvent(String eventId, AuthUser user) async {
    Map<String, dynamic>? row;
    try {
      row = await _client
          .from('events')
          .select(eventColumns)
          .eq('id', eventId)
          .maybeSingle();
      if (row != null) row = (await _withBaseNames([row])).first;
    } catch (e) {
      throw _translate(e);
    }
    if (row == null) throw const EventsServiceException(EventsError.notFound);
    final event = Event.fromMap(row);
    if (event.organizationId != user.organizationId) {
      throw const EventsServiceException(EventsError.noAccess);
    }
    return event;
  }

  /// Guarda el evento del paso 1 con estado `configuring` (F-03) y lo
  /// devuelve con su id real.
  Future<Event> createEvent(AuthUser user, EventDraft draft) async {
    if (!user.isAdmin) {
      throw const EventsServiceException(EventsError.noAccess);
    }
    try {
      final categoryId = await _categoryId(draft.category);
      final row = await _client
          .from('events')
          .insert({
            'organization_id': user.organizationId,
            'category_id': categoryId,
            'base_event_id': draft.baseEventId,
            'name': draft.name,
            'modality': EventCodes.modalityValue(draft.modality),
            'estimated_size': draft.estimatedAttendees,
            'event_date': _dateValue(draft.date),
            'status': 'configuring',
            'is_typical': false,
            'created_by': user.id,
          })
          .select(eventColumns)
          .single();
      return Event.fromMap((await _withBaseNames([row])).first);
    } on EventsServiceException {
      rethrow;
    } catch (e) {
      throw _translate(e);
    }
  }

  /// Agrega a cada fila el nombre de su evento base. Se consulta aparte
  /// porque una relación de la tabla consigo misma, dentro del `select`,
  /// llega como lista y no como el evento padre.
  Future<List<Map<String, dynamic>>> _withBaseNames(
    List<Map<String, dynamic>> rows,
  ) async {
    final ids = {
      for (final row in rows)
        if (row['base_event_id'] is String) row['base_event_id'] as String,
    };
    if (ids.isEmpty) return rows;
    final bases = await _client
        .from('events')
        .select('id, name')
        .inFilter('id', ids.toList());
    final names = {
      for (final base in bases) base['id'] as String: base['name'] as String,
    };
    return [
      for (final row in rows)
        {
          ...row,
          'base_event': names[row['base_event_id']] == null
              ? null
              : {'name': names[row['base_event_id']]},
        },
    ];
  }

  Future<String> _categoryId(EventCategory category) async {
    final categories = await _client.from('categories').select('id, name');
    final match = categories.firstWhere(
      (c) => EventCodes.category(c['name'] as String?) == category,
      orElse: () => throw const EventsServiceException(EventsError.notFound),
    );
    return match['id'] as String;
  }

  Future<Event> updateEvent(AuthUser user, Event event) async {
    if (!user.isAdmin || event.organizationId != user.organizationId) {
      throw const EventsServiceException(EventsError.noAccess);
    }
    try {
      final categories = await _client.from('categories').select('id, name');
      final category = categories.firstWhere(
        (c) => EventCodes.category(c['name'] as String?) == event.category,
        orElse: () => throw const EventsServiceException(EventsError.notFound),
      );
      final updated = await _client
          .from('events')
          .update({
            'name': event.name,
            'category_id': category['id'],
            'base_event_id': event.baseEventId,
            'modality': EventCodes.modalityValue(event.modality),
            'estimated_size': event.estimatedAttendees,
            'event_date': _dateValue(event.date),
          })
          .eq('id', event.id)
          .eq('organization_id', user.organizationId)
          .select('id');
      if (updated.isEmpty) {
        throw const EventsServiceException(EventsError.notFound);
      }
      return event;
    } on EventsServiceException {
      rethrow;
    } catch (e) {
      throw _translate(e);
    }
  }

  Future<void> deleteEvent(String eventId) async {
    try {
      await _client.from('events').delete().eq('id', eventId);
    } catch (e) {
      throw _translate(e);
    }
  }

  String _dateValue(DateTime date) {
    final month = date.month.toString().padLeft(2, '0');
    final day = date.day.toString().padLeft(2, '0');
    return '${date.year}-$month-$day';
  }

  EventsServiceException _translate(Object error) {
    if (error is EventsServiceException) return error;
    if (error is PostgrestException) {
      return const EventsServiceException(EventsError.unknown);
    }
    return const EventsServiceException(EventsError.network);
  }
}
