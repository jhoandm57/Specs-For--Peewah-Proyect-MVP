import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_events_service.dart';
import '../../helpers/fake_recommendations_service.dart';
import '../../helpers/test_users.dart';
import 'package:app/models/event.dart';
import 'package:app/screens/new_event_screen.dart';

Future<void> _pumpStep1(
  WidgetTester tester,
  FakeEventsService service,
) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    MaterialApp(
      home: NewEventScreen(
        user: mockAdminUser,
        events: const [],
        service: service,
        recommendationsService: FakeRecommendationsService(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _fillForm(WidgetTester tester) async {
  await tester.enterText(
    find.byKey(const Key('event_name_input')),
    'Seminario Nuevo 2026',
  );
  await tester.enterText(
    find.byKey(const Key('event_attendees_input')),
    '150',
  );
  await tester.tap(find.byKey(const ValueKey('category-none')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Seminario').last);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const ValueKey('modality-none')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Presencial').last);
  await tester.pumpAndSettle();
  await tester.tap(find.byKey(const Key('event_date_field')));
  await tester.pumpAndSettle();
  await tester.tap(find.text('Aceptar'));
  await tester.pumpAndSettle();
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

void main() {
  group('F-03 · Describir el evento (NewEventScreen + NewEventPage)', () {
    testWidgets('CA-1: Siguiente guarda el evento y pasa al paso 2', (
      tester,
    ) async {
      final service = FakeEventsService([]);
      await _pumpStep1(tester, service);
      await _fillForm(tester);

      await _tapKey(tester, 'save_event_button');

      expect(service.created, hasLength(1));
      final draft = service.created.single;
      expect(draft.name, 'Seminario Nuevo 2026');
      expect(draft.category, EventCategory.seminario);
      expect(draft.modality, EventModality.presencial);
      expect(draft.estimatedAttendees, 150);
      expect(find.text('Revisa los bloques sugeridos'), findsOneWidget);
    });

    testWidgets('CA-2, CA-3: con campos vacíos no guarda y marca cada error', (
      tester,
    ) async {
      final service = FakeEventsService([]);
      await _pumpStep1(tester, service);

      await _tapKey(tester, 'save_event_button');

      expect(service.created, isEmpty);
      expect(find.text('Escribe el nombre del evento'), findsOneWidget);
      expect(find.text('Selecciona el tipo de evento'), findsOneWidget);
      expect(find.text('Selecciona la modalidad'), findsOneWidget);
      expect(find.text('Revisa los bloques sugeridos'), findsNothing);
    });

    testWidgets('CA-4: si falla el guardado, conserva los datos y reintenta', (
      tester,
    ) async {
      final service = FakeEventsService([])..failSave = true;
      await _pumpStep1(tester, service);
      await _fillForm(tester);

      await _tapKey(tester, 'save_event_button');

      expect(
        find.text('No se pudo guardar. Revisa tu conexión'),
        findsOneWidget,
      );
      expect(find.text('Seminario Nuevo 2026'), findsOneWidget);
      expect(find.text('Revisa los bloques sugeridos'), findsNothing);

      service.failSave = false;
      await _tapKey(tester, 'save_event_button');

      expect(service.created, hasLength(1));
      expect(find.text('Revisa los bloques sugeridos'), findsOneWidget);
    });

    testWidgets('CA-6: volver del paso 2 conserva los datos y no duplica', (
      tester,
    ) async {
      final service = FakeEventsService([]);
      await _pumpStep1(tester, service);
      await _fillForm(tester);
      await _tapKey(tester, 'save_event_button');

      await _tapKey(tester, 'recommendation_back_button');

      expect(find.text('Seminario Nuevo 2026'), findsOneWidget);

      await _tapKey(tester, 'save_event_button');

      // Solo se creó una fila: la segunda vez se actualizó la misma.
      expect(service.created, hasLength(1));
      expect(service.updated, hasLength(1));
      expect(service.updated.single.id, 'new-1');
    });
  });
}
