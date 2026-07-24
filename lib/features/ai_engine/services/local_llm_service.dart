import 'dart:io';

import 'package:llama_cpp_dart/llama_cpp_dart.dart';

import '../../../core/utils/app_constants.dart';
import '../../../core/utils/xml_parser.dart';
import 'model_manager.dart';

/// Wraps llama_cpp_dart to provide on-device LLM inference.
/// The model runs entirely on the device (CPU-only, no GPU layers)
/// so it works on a wide range of Android devices.
class LocalLlmService {
  LlamaLoad? _llama;
  bool _isLoaded = false;

  bool get isLoaded => _isLoaded;

  /// Loads the GGUF model into memory.
  /// Throws [ModelException] if the file is missing or loading fails.
  Future<void> load(File modelFile) async {
    if (_isLoaded) return;

    if (!await modelFile.exists()) {
      throw ModelException('Model file not found at ${modelFile.path}');
    }

    try {
      _llama = LlamaLoad(
        path: modelFile.path,
        params: ModelParams(),
        contextParams: ContextParams(
          nCtx: AppConstants.llamaContextSize,
        ),
        sampling: SamplingParams(
          temperature: 0.75,
          topP: 0.9,
          topK: 40,
          repeatPenalty: 1.1,
        ),
      );

      _isLoaded = true;
    } catch (e) {
      throw ModelException('LLM model could not be loaded: $e');
    }
  }

  /// Generates a structured AI response for the given user input.
  /// [memoryContext] is formatted user-trait text prepended to the system prompt.
  Future<ParsedAiResponse> generate(
    String userInput,
    String memoryContext,
  ) async {
    if (!_isLoaded || _llama == null) {
      throw StateError('LLM is not loaded. Call load() first.');
    }

    final systemPrompt = _buildSystemPrompt(memoryContext);
    final prompt = _formatPrompt(systemPrompt, userInput);

    final buffer = StringBuffer();
    final stream = _llama!.generateText(prompt);
    await for (final token in stream) {
      buffer.write(token);
      // Stop early when both tags are closed to save computation time.
      final raw = buffer.toString();
      if (raw.contains('</response>')) break;
    }

    return XmlParser.parse(buffer.toString());
  }

  /// Generates a short memory-extraction snippet from the model.
  /// Returns null if the LLM determines there is nothing worth remembering.
  Future<({String category, String trait})?> extractMemoryTrait(
    String userMessage,
  ) async {
    if (!_isLoaded || _llama == null) return null;

    final prompt = _formatPrompt(
      AppConstants.memoryExtractionPrompt,
      userMessage,
    );

    final buffer = StringBuffer();
    final stream = _llama!.generateText(prompt);
    await for (final token in stream) {
      buffer.write(token);
      // Stop early once the closing tag appears.
      if (buffer.toString().contains('</trait>')) break;
      // Also stop if model generates too much without a trait (unlikely to have one).
      if (buffer.length > 300) break;
    }

    return XmlParser.parseTrait(buffer.toString());
  }

  /// Generates a very short "inner thought" for background notifications.
  /// Uses a reduced token budget to keep the background worker fast.
  Future<String> generateBackgroundThought(String memoryContext) async {
    if (!_isLoaded || _llama == null) {
      throw StateError('LLM is not loaded. Call load() first.');
    }

    final hour = DateTime.now().hour;
    final timeOfDay = _timeOfDayContext(hour);

    final system =
        'Sen bir AI arkadaşsın. Kullanıcına $timeOfDay kısa ve içten bir iç düşünce mırıldanıyorsun. '
        'Yanıtın YALNIZCA tek bir cümle olsun, en fazla 15 kelime. '
        'Formatsız, doğrudan cümle yaz. ${memoryContext.isNotEmpty ? memoryContext : ""}';

    final prompt = _formatPrompt(system, '');

    final buffer = StringBuffer();
    int tokenCount = 0;
    final stream = _llama!.generateText(prompt);
    await for (final token in stream) {
      buffer.write(token);
      tokenCount++;
      if (tokenCount >= AppConstants.backgroundMaxNewTokens) break;
      if (buffer.toString().endsWith('.') ||
          buffer.toString().endsWith('!') ||
          buffer.toString().endsWith('?')) break;
    }

    return buffer.toString().trim();
  }

  String _buildSystemPrompt(String memoryContext) {
    if (memoryContext.isEmpty) return AppConstants.mainSystemPrompt;
    return '${AppConstants.mainSystemPrompt}\n\n$memoryContext';
  }

  /// Formats a Qwen2.5-Instruct chat prompt.
  String _formatPrompt(String system, String userMessage) {
    return '<|im_start|>system\n$system<|im_end|>\n'
        '<|im_start|>user\n$userMessage<|im_end|>\n'
        '<|im_start|>assistant\n';
  }

  String _timeOfDayContext(int hour) {
    if (hour >= 5 && hour < 12) return 'sabah';
    if (hour >= 12 && hour < 18) return 'öğleden sonra';
    if (hour >= 18 && hour < 22) return 'akşam';
    return 'gece';
  }

  void dispose() {
    _llama?.dispose();
    _llama = null;
    _isLoaded = false;
  }
}
