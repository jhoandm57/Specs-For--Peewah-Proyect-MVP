import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../helpers/fake_events_service.dart';
import '../../helpers/fake_recommendations_service.dart';
import '../../helpers/test_users.dart';
import 'package:app/models/auth_user.dart';
import 'package:app/models/event.dart';
import 'package:app/screens/new_event_screen.dart';

Future<void> _pumpStep1(
  WidgetTester tester,
  FakeEventsService service, {
  FakeRecommendationsService? recommendations,
  AuthUser user = mockAdminUser,
}) async {
  tester.view.physicalSize = const Size(1200, 1000);
  tester.view.devicePixelRatio = 1.0;
  addTearDown(tester.view.resetPhysicalSize);

  await tester.pumpWidget(
    MaterialApp(
      home: NewEventScreen(
        user: user,
        events: const [],
        service: service,
        recommendationsService: recommendations ?? FakeRecommendationsService(),
      ),
    ),
  );
  await tester.pumpAndSettle();
}

Future<void> _fillForm(WidgetTester tester, {bool withModality = true}) async {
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
  if (withModality) {
    await tester.tap(find.byKey(const ValueKey('modality-none')));
    await tester.pumpAndSettle();
    await tester.tap(find.text('Presencial').last);
    await tester.pumpAndSettle();
  }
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

    testWidgets('CA-2: sin la modalidad marca ese campo y sigue en el paso 1', (
      tester,
    ) async {
      final service = FakeEventsService([]);
      await _pumpStep1(tester, service);
      await _fillForm(tester, withModality: false);

      await _tapKey(tester, 'save_event_button');

      expect(find.text('Selecciona la modalidad'), findsOneWidget);
      expect(service.created, isEmpty);
      expect(find.text('Revisa los bloques sugeridos'), findsNothing);
    });

    testWidgets('A1: con todos los campos vacíos marca cada uno y no guarda', (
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

    testWidgets('CA-3: el selector no deja elegir un día anterior a hoy', (
      tester,
    ) async {
      await _pumpStep1(tester, FakeEventsService([]));

      await tester.tap(find.byKey(const Key('event_date_field')));
      await tester.pumpAndSettle();

      final picker = tester.widget<CalendarDatePicker>(
        find.byType(CalendarDatePicker),
      );
      expect(picker.firstDate, DateUtils.dateOnly(DateTime.now()));
    });

    testWidgets('CA-4: volver del paso 2 conserva los datos escritos', (
      tester,
    ) async {
      await _pumpStep1(tester, FakeEventsService([]));
      await _fillForm(tester);
      await _tapKey(tester, 'save_event_button');

      await _tapKey(tester, 'recommendation_back_button');

      expect(find.text('Seminario Nuevo 2026'), findsOneWidget);
      expect(find.text('150'), findsOneWidget);
      expect(find.text('Seminario'), findsOneWidget);
      expect(find.text('Presencial'), findsOneWidget);
    });

    testWidgets('CA-5: el flujo muestra los tres pasos con el primero actual', (
      tester,
    ) async {
      await _pumpStep1(tester, FakeEventsService([]));

      expect(find.text('Paso 1 de 3 · Características'), findsOneWidget);
      expect(find.text('Bloques sugeridos'), findsOneWidget);
      expect(find.text('Fechas sugeridas'), findsOneWidget);
    });

    testWidgets('CA-6: si falla el guardado conserva los datos y reintenta', (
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

    testWidgets('volver y guardar otra vez actualiza la misma fila', (
      tester,
    ) async {
      final service = FakeEventsService([]);
      final recommendations = FakeRecommendationsService();
      await _pumpStep1(tester, service, recommendations: recommendations);
      await _fillForm(tester);
      await _tapKey(tester, 'save_event_button');
      await _tapKey(tester, 'recommendation_back_button');

      await _tapKey(tester, 'save_event_button');

      // Solo se creó una fila: la segunda vez se actualizó la misma.
      expect(service.created, hasLength(1));
      expect(service.updated, hasLength(1));
      expect(service.updated.single.id, 'new-1');
      // Sin cambiar tipo ni modalidad, las sugerencias se reutilizan.
      expect(recommendations.regenerateFlags, [false, false]);
    });

    testWidgets('cambiar el tipo al volver hace que el paso 2 regenere', (
      tester,
    ) async {
      final service = FakeEventsService([]);
      final recommendations = FakeRecommendationsService();
      await _pumpStep1(tester, service, recommendations: recommendations);
      await _fillForm(tester);
      await _tapKey(tester, 'save_event_button');
      await _tapKey(tester, 'recommendation_back_button');

      await tester.tap(find.byKey(const ValueKey('category-seminario')));
      await tester.pumpAndSettle();
      await tester.tap(find.text('Taller').last);
      await tester.pumpAndSettle();
      await _tapKey(tester, 'save_event_button');

      expect(service.updated.single.category, EventCategory.taller);
      expect(recommendations.regenerateFlags, [false, true]);
    });

    testWidgets('solo un administrador puede crear eventos', (tester) async {
      final service = FakeEventsService([]);
      await _pumpStep1(tester, service, user: mockCollaboratorUser);

      expect(
        find.text('Solo un administrador puede configurar eventos.'),
        findsOneWidget,
      );
      expect(find.byKey(const Key('save_event_button')), findsNothing);
    });
  });
}
