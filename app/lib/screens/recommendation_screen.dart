import 'package:flutter/material.dart';

import '../models/auth_user.dart';
import '../data/mock_recommendations.dart';
import '../models/event.dart';
import '../pages/recommendation_page.dart';
import 'edit_block_screen.dart';
import 'temporality_screen.dart';

/// Screen anfitriona del paso 2 del asistente (F-04).
/// Guarda los bloques sugeridos y la decisión de cada uno; la página solo
/// dibuja y reporta.
class RecommendationScreen extends StatefulWidget {
  final AuthUser user;

  /// Evento armado en el paso 1, todavía sin bloques decididos.
  final Event draft;
  final Event? baseEvent;

  /// Eventos anteriores de la organización, que llegan por el constructor
  /// desde EventsScreen. De aquí salen los eventos similares.
  final List<Event> history;

  /// Tiempo simulado de búsqueda de eventos similares.
  final Duration searchDelay;
  final ValueChanged<Event>? onEventCreated;

  const RecommendationScreen({
    super.key,
    required this.user,
    required this.draft,
    required this.history,
    this.baseEvent,
    this.searchDelay = const Duration(milliseconds: 600),
    this.onEventCreated,
  });

  @override
  State<RecommendationScreen> createState() => _RecommendationScreenState();
}

class _RecommendationScreenState extends State<RecommendationScreen> {
  var _loading = true;
  var _usesTypicalConfiguration = false;
  var _showMissingDecisions = false;
  var _blocks = <RecommendationBlock>[];

  @override
  void initState() {
    super.initState();
    _loadSuggestions();
  }

  Future<void> _loadSuggestions() async {
    await Future<void>.delayed(widget.searchDelay);
    if (!mounted) return;

    final suggestions = suggestBlocks(
      draft: widget.draft,
      history: widget.history,
      baseEvent: widget.baseEvent,
    );
    setState(() {
      _blocks = suggestions.blocks;
      _usesTypicalConfiguration = suggestions.usesTypicalConfiguration;
      _loading = false;
    });
  }

  void _updateBlock(
    RecommendationBlockType type,
    RecommendationBlock Function(RecommendationBlock block) change,
  ) {
    setState(() {
      _blocks = [
        for (final block in _blocks) block.type == type ? change(block) : block,
      ];
      _showMissingDecisions = false;
    });
  }

  Future<void> _editBlock(RecommendationBlockType type) async {
    final block = _blocks.firstWhere((block) => block.type == type);
    final items = await EditBlockScreen.open(context, block);
    if (!mounted || items == null) return;
    _updateBlock(type, (block) => block.edit(items));
  }

  void _next() {
    final allDecided = _blocks.every(
      (block) => block.decision != RecommendationDecision.pendiente,
    );
    if (!allDecided) {
      setState(() => _showMissingDecisions = true);
      return;
    }
    _goToNextStep(_eventWithDecisions());
  }

  /// Aplica las decisiones a la configuración operativa del evento:
  /// - un bloque rechazado deja su parte vacía;
  /// - un bloque editado reemplaza su parte con lo que escribió el
  ///   administrador (antes se quedaba con el contenido anterior);
  /// - un bloque aceptado conserva la configuración que ya traía el evento.
  Event _eventWithDecisions() {
    final draft = widget.draft;
    final form = _blockOf(RecommendationBlockType.formulario);
    final schedule = _blockOf(RecommendationBlockType.cronograma);
    final tasks = _blockOf(RecommendationBlockType.tareas);

    return draft.copyWith(
      registrationFields: switch (form?.decision) {
        RecommendationDecision.rechazado => const [],
        RecommendationDecision.editado => [
          for (final item in form!.finalItems) _fieldFromItem(item),
        ],
        _ => null,
      },
      schedule: switch (schedule?.decision) {
        RecommendationDecision.rechazado => const [],
        RecommendationDecision.editado => [
          for (final (index, item) in schedule!.finalItems.indexed)
            _activityFromItem(item, index),
        ],
        _ => null,
      },
      tasks: switch (tasks?.decision) {
        RecommendationDecision.rechazado => const [],
        RecommendationDecision.editado => [
          for (final (index, item) in tasks!.finalItems.indexed)
            _taskFromItem(item, index),
        ],
        _ => null,
      },
      recommendation: draft.recommendation.copyWith(blocks: _blocks),
    );
  }

  RecommendationBlock? _blockOf(RecommendationBlockType type) =>
      _blocks.where((block) => block.type == type).firstOrNull;

  /// Convierte una línea del bloque editado en un campo del formulario.
  /// "Teléfono (obligatorio)" queda como el campo obligatorio "Teléfono";
  /// sin la marca, el campo queda opcional.
  RegistrationField _fieldFromItem(String item) {
    final isRequired = item.toLowerCase().contains('(obligatorio)');
    final name = item
        .replaceAll(
          RegExp(r'\s*\((obligatorio|opcional)\)\s*$', caseSensitive: false),
          '',
        )
        .trim();
    return RegistrationField(
      name: name.isEmpty ? item : name,
      required: isRequired,
    );
  }

  /// Convierte una línea del bloque editado en una actividad. Conserva el
  /// día y la hora de la actividad que estaba en la misma posición; si es
  /// una actividad nueva, queda el día del evento y la hora por definir.
  ScheduleActivity _activityFromItem(String item, int index) {
    final previous = widget.draft.schedule;
    final old = index < previous.length ? previous[index] : null;
    return ScheduleActivity(
      name: item,
      dayRelative: old?.dayRelative ?? 0,
      time: old?.time ?? '--:--',
    );
  }

  /// Convierte una línea del bloque editado en una tarea. Conserva el
  /// responsable y el plazo de la tarea que estaba en la misma posición; si
  /// es una tarea nueva, queda sin responsable y para el día del evento.
  EventTask _taskFromItem(String item, int index) {
    final previous = widget.draft.tasks;
    final old = index < previous.length ? previous[index] : null;
    return EventTask(
      name: item,
      responsible: old?.responsible ?? 'Sin responsable',
      daysBeforeDue: old?.daysBeforeDue ?? 0,
    );
  }

  /// Conecta con el paso 3 (F-05 · Fechas sugeridas) pasando el evento
  /// con los bloques y decisiones tomadas.
  void _goToNextStep(Event event) {
    Navigator.of(context).push(
      MaterialPageRoute<void>(
        builder: (_) => TemporalityScreen(
          user: widget.user,
          draft: event,
          baseEvent: widget.baseEvent,
          history: widget.history,
          onEventCreated: widget.onEventCreated,
        ),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    return Scaffold(
      appBar: AppBar(
        title: const Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Text('Nuevo evento'),
            Text(
              'Paso 2 de 3 · Bloques sugeridos',
              style: TextStyle(
                color: Color(0xFF737373),
                fontSize: 11,
                fontWeight: FontWeight.w600,
              ),
            ),
          ],
        ),
      ),
      body: RecommendationPage(
        eventName: widget.draft.name,
        categoryLabel: widget.draft.category.label,
        loading: _loading,
        usesTypicalConfiguration: _usesTypicalConfiguration,
        showMissingDecisions: _showMissingDecisions,
        blocks: _blocks,
        onAccept: (type) => _updateBlock(type, (block) => block.accept()),
        onEdit: _editBlock,
        onReject: (type) => _updateBlock(type, (block) => block.reject()),
        onBack: () => Navigator.of(context).pop(),
        onNext: _next,
      ),
    );
  }
}
