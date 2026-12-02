import 'package:supabase_flutter/supabase_flutter.dart' hide AuthUser;

import 'package:app/models/auth_user.dart';
import 'package:app/models/event.dart';

/// Por qué falló una operación con recomendaciones.
enum RecommendationsError { notFound, network, unknown }

/// Error de recomendaciones que las Screens traducen a un texto.
class RecommendationsServiceException implements Exception {
  final RecommendationsError error;

  const RecommendationsServiceException(this.error);

  @override
  String toString() => 'RecommendationsServiceException($error)';
}

/// Bloques sugeridos de un evento y si salieron de la configuración típica.
class RecommendationSuggestions {
  final EventRecommendation recommendation;
  final bool usesTypicalConfiguration;

  const RecommendationSuggestions({
    required this.recommendation,
    required this.usesTypicalConfiguration,
  });
}

/// Única pieza que arma y guarda las recomendaciones en Supabase (F-04).
///
/// No usa IA: un evento es similar si es de la misma organización, categoría
/// y modalidad. Los bloques salen del contenido final del evento similar más
/// reciente; sin similares, de la configuración típica de la categoría.
class RecommendationsService {
  final SupabaseClient _client;

  RecommendationsService({SupabaseClient? client})
    : _client = client ?? Supabase.instance.client;

  static const _blockColumns =
      'id, type, suggested_content, decision, final_content, '
      'block_origins(events(name, is_typical))';

  /// Devuelve las sugerencias del evento. Si ya tenían recomendación (la
  /// persona volvió al paso 2), devuelve esa misma sin crear otra.
  Future<RecommendationSuggestions> generate(Event event) async {
    try {
      final existing = await _client
          .from('recommendations')
          .select('id, recommendation_blocks($_blockColumns)')
          .eq('event_id', event.id)
          .maybeSingle();
      if (existing != null) return _fromExisting(existing);

      final own = await _client
          .from('events')
          .select('category_id')
          .eq('id', event.id)
          .single();
      final categoryId = own['category_id'];

      final similar = await _similarEvents(event, categoryId);
      final typical = await _typicalEvent(categoryId);

      final drafts = _buildBlocks(similar, typical);
      if (drafts.isEmpty) {
        return const RecommendationSuggestions(
          recommendation: EventRecommendation(
            blocks: [],
            dates: [],
            simulated: false,
          ),
          usesTypicalConfiguration: false,
        );
      }
      return await _save(event, drafts, similar.isEmpty);
    } catch (e) {
      throw _translate(e);
    }
  }

  /// Guarda la decisión de un bloque: la decisión, el contenido final, quién
  /// decidió y cuándo. El bloque ya trae la decisión aplicada.
  Future<void> saveDecision(RecommendationBlock block, AuthUser user) async {
    final id = block.id;
    if (id == null) {
      throw const RecommendationsServiceException(
        RecommendationsError.notFound,
      );
    }
    try {
      await _client
          .from('recommendation_blocks')
          .update({
            'decision': EventCodes.decisionValue(block.decision),
            'final_content': block.decision == RecommendationDecision.pendiente
                ? null
                : EventCodes.itemsValue(block.finalItems),
            'decided_by': user.id,
            'decided_at': DateTime.now().toUtc().toIso8601String(),
          })
          .eq('id', id);
    } catch (e) {
      throw _translate(e);
    }
  }

  RecommendationSuggestions _fromExisting(Map<String, dynamic> row) {
    final recommendation = EventRecommendation.fromMap(row);
    final origins = [
      for (final block in EventCodes.rows(row['recommendation_blocks']))
        ...EventCodes.rows(block['block_origins']),
    ];
    final usesTypical =
        origins.isNotEmpty &&
        origins.every(
          (o) => (o['events'] as Map<String, dynamic>?)?['is_typical'] == true,
        );
    return RecommendationSuggestions(
      recommendation: recommendation,
      usesTypicalConfiguration: usesTypical,
    );
  }

  /// Eventos similares configurados, del más reciente al más antiguo. Si el
  /// evento nació de uno base, ese va primero.
  Future<List<_SourceEvent>> _similarEvents(
    Event event,
    Object? categoryId,
  ) async {
    final rows = await _client
        .from('events')
        .select(
          'id, name, recommendations(recommendation_blocks('
          'type, suggested_content, decision, final_content))',
        )
        .eq('organization_id', event.organizationId)
        .eq('category_id', categoryId as Object)
        .eq('modality', EventCodes.modalityValue(event.modality))
        .eq('status', 'configured')
        .eq('is_typical', false)
        .neq('id', event.id)
        .order('event_date', ascending: false)
        .order('created_at', ascending: false);

    final sources = [
      for (final row in rows)
        _SourceEvent(
          id: row['id'] as String,
          name: row['name'] as String,
          blocks: EventCodes.rows(row['recommendations']).isEmpty
              ? const []
              : EventCodes.rows(
                  EventCodes.rows(row['recommendations']).first['recommendation_blocks'],
                ).map(RecommendationBlock.fromMap).toList(),
        ),
    ];
    final baseId = event.baseEventId;
    if (baseId != null) {
      sources.sort((a, b) => (a.id == baseId ? 0 : 1) - (b.id == baseId ? 0 : 1));
    }
    return sources;
  }

  /// Evento típico de la categoría, convertido a los tres bloques de texto.
  Future<_SourceEvent?> _typicalEvent(Object? categoryId) async {
    final row = await _client
        .from('events')
        .select(
          'id, name, '
          'form_fields(name, is_required, sort_order), '
          'activities(name, relative_day), '
          'tasks(name, days_before_due)',
        )
        .eq('category_id', categoryId as Object)
        .eq('is_typical', true)
        .maybeSingle();
    if (row == null) return null;

    final fields = EventCodes.rows(row['form_fields'])
      ..sort(
        (a, b) => (a['sort_order'] as int? ?? 0).compareTo(
          b['sort_order'] as int? ?? 0,
        ),
      );
    final activities = EventCodes.rows(row['activities'])
      ..sort(
        (a, b) => (a['relative_day'] as int? ?? 0).compareTo(
          b['relative_day'] as int? ?? 0,
        ),
      );
    final tasks = EventCodes.rows(row['tasks'])
      ..sort(
        (a, b) => (b['days_before_due'] as int? ?? 0).compareTo(
          a['days_before_due'] as int? ?? 0,
        ),
      );

    RecommendationBlock block(
      RecommendationBlockType type,
      List<String> items,
    ) => RecommendationBlock(
      type: type,
      decision: RecommendationDecision.aceptado,
      suggestedItems: items,
    );

    return _SourceEvent(
      id: row['id'] as String,
      name: row['name'] as String,
      blocks: [
        block(RecommendationBlockType.formulario, [
          for (final f in fields)
            '${f['name']} '
                '(${(f['is_required'] as bool? ?? false) ? 'obligatorio' : 'opcional'})',
        ]),
        block(RecommendationBlockType.cronograma, [
          for (final a in activities) a['name'] as String,
        ]),
        block(RecommendationBlockType.tareas, [
          for (final t in tasks) t['name'] as String,
        ]),
      ],
    );
  }

  /// Por cada tipo de bloque toma el contenido del evento similar más
  /// reciente que lo usó; si ninguno, el del evento típico.
  List<_BlockDraft> _buildBlocks(
    List<_SourceEvent> similar,
    _SourceEvent? typical,
  ) {
    final drafts = <_BlockDraft>[];
    for (final type in RecommendationBlockType.values) {
      _BlockDraft? draft;
      for (final source in [...similar, ?typical]) {
        final block = source.blocks
            .where((b) => b.type == type && b.currentItems.isNotEmpty)
            .firstOrNull;
        if (block != null) {
          draft = _BlockDraft(type, block.currentItems, source);
          break;
        }
      }
      if (draft != null) drafts.add(draft);
    }
    return drafts;
  }

  Future<RecommendationSuggestions> _save(
    Event event,
    List<_BlockDraft> drafts,
    bool usesTypical,
  ) async {
    // La recomendación y sus bloques quedan guardados como pendientes antes
    // de mostrarse (AD-07).
    final recommendation = await _client
        .from('recommendations')
        .insert({'event_id': event.id})
        .select('id')
        .single();
    final recommendationId = recommendation['id'] as String;

    final blocks = await _client
        .from('recommendation_blocks')
        .insert([
          for (final d in drafts)
            {
              'recommendation_id': recommendationId,
              'type': EventCodes.blockTypeValue(d.type),
              'suggested_content': EventCodes.itemsValue(d.items),
              'decision': 'pending',
            },
        ])
        .select('id, type');

    final idByType = {
      for (final b in blocks) EventCodes.blockType(b['type'] as String?): b['id'] as String,
    };

    await _client
        .from('block_origins')
        .insert([
          for (final d in drafts)
            {'block_id': idByType[d.type], 'event_id': d.source.id},
        ]);

    return RecommendationSuggestions(
      recommendation: EventRecommendation(
        id: recommendationId,
        blocks: [
          for (final d in drafts)
            RecommendationBlock(
              id: idByType[d.type],
              type: d.type,
              decision: RecommendationDecision.pendiente,
              suggestedItems: d.items,
              originEvents: [d.source.name],
            ),
        ],
        dates: const [],
        simulated: false,
      ),
      usesTypicalConfiguration: usesTypical,
    );
  }

  RecommendationsServiceException _translate(Object error) {
    if (error is RecommendationsServiceException) return error;
    if (error is PostgrestException) {
      return const RecommendationsServiceException(
        RecommendationsError.unknown,
      );
    }
    return const RecommendationsServiceException(RecommendationsError.network);
  }
}

class _SourceEvent {
  final String id;
  final String name;
  final List<RecommendationBlock> blocks;

  const _SourceEvent({
    required this.id,
    required this.name,
    required this.blocks,
  });
}

class _BlockDraft {
  final RecommendationBlockType type;
  final List<String> items;
  final _SourceEvent source;

  const _BlockDraft(this.type, this.items, this.source);
}
