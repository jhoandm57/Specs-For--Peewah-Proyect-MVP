import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import '../../helpers/fake_recommendations_service.dart';
import '../../helpers/test_users.dart';
import 'package:app/data/mock_events.dart';
import 'package:app/models/event.dart';
import 'package:app/screens/recommendation_screen.dart';

Event _draft(EventCategory category, EventModality modality) {
  return buildMockEventFromForm(
    name: 'Evento de prueba',
    category: category,
    modality: modality,
    attendees: '150',
    date: DateTime(2027, 3, 1),
  );
}

Future<void> _tapKey(WidgetTester tester, String key) async {
  final target = find.byKey(Key(key));
  await tester.ensureVisible(target);
  await tester.pumpAndSettle();
  await tester.tap(target);
  await tester.pumpAndSettle();
}

String _decisionOf(WidgetTester tester, String type) {
  final badge = find.byKey(ValueKey('decision_$type'));
  return tester
      .widget<Text>(find.descendant(of: badge, matching: find.byType(Text)))
      .data!;
}

void main() {
  group('RecommendationBlock', () {
    const block = RecommendationBlock(
      type: RecommendationBlockType.formulario,
      decision: RecommendationDecision.pendiente,
      suggestedItems: ['Nombre', 'Correo'],
    );

    test('editar conserva lo sugerido aparte', () {
      final edited = block.edit(['Nombre', 'Correo', 'Teléfono']);
      expect(edited.decision, RecommendationDecision.editado);
      expect(edited.suggestedItems, ['Nombre', 'Correo']);
      expect(edited.currentItems, ['Nombre', 'Correo', 'Teléfono']);
    });

    test('CA-3: rechazar deja el bloque vacío', () {
      final rejected = block.reject();
      expect(rejected.decision, RecommendationDecision.rechazado);
      expect(rejected.currentItems, isEmpty);
    });

    test('A4: vale la última decisión', () {
      final changed = block.reject().accept();
      expect(changed.decision, RecommendationDecision.aceptado);
      expect(changed.currentItems, ['Nombre', 'Correo']);
    });
  });

  Widget screen(FakeRecommendationsService service) => MaterialApp(
    home: RecommendationScreen(
      user: mockAdminUser,
      draft: _draft(EventCategory.taller, EventModality.presencial),
      history: mockEvents,
      service: service,
    ),
  );

  testWidgets('CA-1: con eventos similares no sale el aviso de configuración típica', (
    tester,
  ) async {
    await tester.pumpWidget(screen(FakeRecommendationsService(typical: false)));
    await tester.pumpAndSettle();

    expect(find.byKey(const Key('typical_configuration_notice')), findsNothing);
    expect(find.byKey(const Key('accept_formulario')), findsOneWidget);
  });

  testWidgets('CA-4: cada decisión se guarda en el servicio', (tester) async {
    final service = FakeRecommendationsService();
    await tester.pumpWidget(screen(service));
    await tester.pumpAndSettle();

    await _tapKey(tester, 'accept_formulario');
    await _tapKey(tester, 'reject_cronograma');

    expect(service.saved, hasLength(2));
    expect(service.saved.first.decision, RecommendationDecision.aceptado);
    expect(service.saved.last.decision, RecommendationDecision.rechazado);
    expect(service.saved.last.id, 'block-cronograma');
  });

  testWidgets('CA-6: si no se puede guardar la decisión, el bloque no cambia', (
    tester,
  ) async {
    await tester.pumpWidget(screen(FakeRecommendationsService(failSave: true)));
    await tester.pumpAndSettle();

    await _tapKey(tester, 'accept_formulario');

    expect(find.byKey(const Key('save_decision_error')), findsOneWidget);
    await _tapKey(tester, 'recommendation_next_button');
    expect(find.text('Decide qué haces con los tres bloques'), findsOneWidget);
  });

  testWidgets('CA-7: error al buscar las sugerencias y reintento', (
    tester,
  ) async {
    final service = FakeRecommendationsService(failLoad: true);
    await tester.pumpWidget(screen(service));
    await tester.pumpAndSettle();

    expect(find.text('No se pudieron generar las sugerencias'), findsOneWidget);

    service.failLoad = false;
    await _tapKey(tester, 'recommendation_retry_button');

    expect(find.text('No se pudieron generar las sugerencias'), findsNothing);
    expect(find.byKey(const Key('accept_formulario')), findsOneWidget);
    expect(service.generateCalls, 2);
  });

  testWidgets('CA-8: sin sugerencias muestra el mensaje', (tester) async {
    await tester.pumpWidget(screen(FakeRecommendationsService(empty: true)));
    await tester.pumpAndSettle();

    expect(
      find.text('No hay sugerencias para este tipo de evento'),
      findsOneWidget,
    );
  });

  testWidgets('CA-2: mientras busca muestra "Buscando eventos similares…"', (
    tester,
  ) async {
    await tester.pumpWidget(screen(FakeRecommendationsService()));
    expect(find.text('Buscando eventos similares…'), findsOneWidget);
    await tester.pumpAndSettle();
  });

  testWidgets('Paso 2: decidir los tres bloques y ver las decisiones', (
    tester,
  ) async {
    // El evento confirmado sube por onEventCreated, como en la app.
    Event? delivered;
    await tester.pumpWidget(
      MaterialApp(
        home: RecommendationScreen(
          user: mockAdminUser,
          draft: _draft(EventCategory.taller, EventModality.presencial),
          history: mockEvents,
          service: FakeRecommendationsService(),
          onEventCreated: (event) => delivered = event,
        ),
      ),
    );
    await tester.pumpAndSettle();

    // CA-2: aviso de configuración típica.
    expect(
      find.byKey(const Key('typical_configuration_notice')),
      findsOneWidget,
    );

    // CA-5: no avanza sin decidir los tres bloques.
    await _tapKey(tester, 'recommendation_next_button');
    expect(find.text('Decide qué haces con los tres bloques'), findsOneWidget);
    expect(find.text('Revisa los bloques sugeridos'), findsOneWidget);

    // CA-3: rechazar el cronograma.
    await _tapKey(tester, 'reject_cronograma');
    expect(_decisionOf(tester, 'cronograma'), 'Rechazado');

    // CA-4: agregar un campo al formulario y guardar.
    await _tapKey(tester, 'edit_formulario');
    await _tapKey(tester, 'add_item_button');
    final lastInput = find.byType(TextFormField).last;
    await tester.enterText(lastInput, 'Teléfono (opcional)');
    await _tapKey(tester, 'save_block_button');
    expect(_decisionOf(tester, 'formulario'), 'Editado');
    expect(find.text('Teléfono (opcional)'), findsOneWidget);

    await _tapKey(tester, 'accept_tareas');
    expect(_decisionOf(tester, 'tareas'), 'Aceptado');

    // CA-6: el detalle muestra las tres decisiones.
    await _tapKey(tester, 'recommendation_next_button');
    expect(find.text('Paso 3 de 3 · Fechas sugeridas'), findsOneWidget);

    await _tapKey(tester, 'accept_apertura');
    await _tapKey(tester, 'temporality_next_button');

    expect(find.text('Confirmar evento'), findsWidgets);
    await _tapKey(tester, 'confirm_event_button');

    // CA-6: el evento entregado guarda las tres decisiones.
    expect(delivered, isNotNull);
    final decisions = {
      for (final block in delivered!.recommendation.blocks)
        block.type: block.decision,
    };
    expect(
      decisions[RecommendationBlockType.cronograma],
      RecommendationDecision.rechazado,
    );
    expect(
      decisions[RecommendationBlockType.formulario],
      RecommendationDecision.editado,
    );
    expect(
      decisions[RecommendationBlockType.tareas],
      RecommendationDecision.aceptado,
    );

    // La configuración operativa refleja la edición: el campo nuevo aparece
    // en el formulario, como opcional, y el cronograma rechazado queda vacío.
    final telefono = delivered!.registrationFields.where(
      (field) => field.name == 'Teléfono',
    );
    expect(telefono, hasLength(1));
    expect(telefono.first.required, isFalse);
    expect(delivered!.schedule, isEmpty);
  });
}
