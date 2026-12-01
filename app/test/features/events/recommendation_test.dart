import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:app/data/mock_users.dart';
import 'package:app/data/mock_events.dart';
import 'package:app/data/mock_recommendations.dart';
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
  group('suggestBlocks', () {
    test('CA-1: usa los eventos similares de la organización', () {
      final result = suggestBlocks(
        draft: _draft(EventCategory.congreso, EventModality.hibrida),
        history: mockEvents,
      );

      expect(result.usesTypicalConfiguration, isFalse);
      expect(result.blocks, hasLength(3));
      for (final block in result.blocks) {
        expect(block.decision, RecommendationDecision.pendiente);
        expect(
          block.originEvents,
          contains('Congreso Internacional de Tecnología 2025'),
        );
      }
    });

    test('CA-2: sin eventos similares usa la configuración típica', () {
      final result = suggestBlocks(
        draft: _draft(EventCategory.taller, EventModality.presencial),
        history: mockEvents,
      );

      expect(result.usesTypicalConfiguration, isTrue);
      expect(result.blocks, hasLength(3));
      expect(
        result.blocks.every(
          (block) => block.decision == RecommendationDecision.pendiente,
        ),
        isTrue,
      );
    });
  });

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
          searchDelay: Duration.zero,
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
