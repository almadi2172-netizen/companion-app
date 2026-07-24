import '../../../core/database/memory_db.dart';
import 'local_llm_service.dart';

/// Runs after every user message to check whether the LLM can extract
/// a new learnable fact about the user.  Saves it to SQLite if found.
class MemoryService {
  MemoryService({required LocalLlmService llmService})
      : _llm = llmService,
        _db = MemoryDatabase();

  final LocalLlmService _llm;
  final MemoryDatabase _db;

  /// Attempts to extract and persist a user trait from [userMessage].
  /// Silent no-op if the model finds nothing worth storing.
  Future<void> maybeLearnFrom(String userMessage) async {
    if (!_llm.isLoaded) return;
    try {
      final result = await _llm.extractMemoryTrait(userMessage);
      if (result != null) {
        await _db.insertTrait(result.trait, result.category);
      }
    } catch (_) {
      // Memory extraction is best-effort; never crash the main flow.
    }
  }

  /// Returns formatted memory context for inclusion in the next LLM prompt.
  Future<String> getMemoryContext() => _db.getFormattedMemoryForPrompt();
}
