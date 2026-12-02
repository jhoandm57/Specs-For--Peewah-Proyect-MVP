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
      'categories(name), '
      'base_event:events!base_event_id(name), '
      'registrations(count), '
      'form_fields(name, is_required, sort_order), '
      'activities(name, relative_day, activity_time), '
      'tasks(name, days_before_due, members(name)), '
      'recommendations('
      'recommendation_blocks(type, suggested_content, decision, final_content, '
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
      return rows.map(Event.fromMap).toList();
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

  Future<Event> updateEvent(Event event) async {
    try {
      final categories = await _client.from('categories').select('id, name');
      final category = categories.firstWhere(
        (c) => EventCodes.category(c['name'] as String?) == event.category,
        orElse: () => throw const EventsServiceException(EventsError.notFound),
      );
      await _client
          .from('events')
          .update({
            'name': event.name,
            'category_id': category['id'],
            'modality': EventCodes.modalityValue(event.modality),
            'estimated_size': event.estimatedAttendees,
            'event_date': _dateValue(event.date),
          })
          .eq('id', event.id);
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
