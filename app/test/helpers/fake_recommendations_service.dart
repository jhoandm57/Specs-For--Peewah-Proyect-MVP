import 'package:app/data/mock_events.dart';
import 'package:app/models/auth_user.dart';
import 'package:app/models/event.dart';
import 'package:app/services/recommendations_service.dart';

/// Servicio de recomendaciones en memoria para probar el paso 2 sin Supabase.
class FakeRecommendationsService implements RecommendationsService {
  /// Si es verdadero, las sugerencias salen de la configuración típica.
  final bool typical;

  /// Si es verdadero, `generate` devuelve cero bloques.
  final bool empty;

  /// Si es verdadero, `generate` falla como sin conexión.
  bool failLoad;

  /// Si es verdadero, `saveDecision` falla como sin conexión.
  bool failSave;

  int generateCalls = 0;
  final List<RecommendationBlock> saved = [];

  FakeRecommendationsService({
    this.typical = true,
    this.empty = false,
    this.failLoad = false,
    this.failSave = false,
  });

  @override
  Future<RecommendationSuggestions> generate(Event event) async {
    generateCalls++;
    if (failLoad) {
      throw const RecommendationsServiceException(RecommendationsError.network);
    }
    if (empty) {
      return const RecommendationSuggestions(
        recommendation: EventRecommendation(
          blocks: [],
          dates: [],
          simulated: false,
        ),
        usesTypicalConfiguration: false,
      );
    }
    final source = typicalRecommendation(event.category).blocks;
    return RecommendationSuggestions(
      recommendation: EventRecommendation(
        id: 'rec-1',
        blocks: [
          for (final block in source)
            RecommendationBlock(
              id: 'block-${block.type.name}',
              type: block.type,
              decision: RecommendationDecision.pendiente,
              suggestedItems: block.suggestedItems,
              originEvents: typical
                  ? block.originEvents
                  : const ['Evento similar de prueba'],
            ),
        ],
        dates: const [],
        simulated: false,
      ),
      usesTypicalConfiguration: typical,
    );
  }

  @override
  Future<void> saveDecision(RecommendationBlock block, AuthUser user) async {
    if (failSave) {
      throw const RecommendationsServiceException(RecommendationsError.network);
    }
    saved.add(block);
  }
}
