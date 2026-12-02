import 'package:app/models/auth_user.dart';
import 'package:app/models/event.dart';
import 'package:app/services/events_service.dart';

/// Servicio de eventos en memoria para probar las pantallas sin Supabase.
class FakeEventsService implements EventsService {
  final List<Event> events;

  FakeEventsService(this.events);

  @override
  Future<List<Event>> fetchEvents(AuthUser user) async {
    return events.where((e) => e.organizationId == user.organizationId).toList();
  }

  @override
  Future<Event> fetchEvent(String eventId, AuthUser user) async {
    final matches = events.where((e) => e.id == eventId);
    if (matches.isEmpty) {
      throw const EventsServiceException(EventsError.notFound);
    }
    final event = matches.first;
    if (event.organizationId != user.organizationId) {
      throw const EventsServiceException(EventsError.noAccess);
    }
    return event;
  }

  @override
  Future<Event> updateEvent(Event event) async {
    final index = events.indexWhere((e) => e.id == event.id);
    if (index != -1) events[index] = event;
    return event;
  }

  @override
  Future<void> deleteEvent(String eventId) async {
    events.removeWhere((e) => e.id == eventId);
  }
}
