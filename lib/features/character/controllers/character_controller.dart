import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:permission_handler/permission_handler.dart';
import 'package:speech_to_text/speech_to_text.dart' as stt;
import 'package:flutter_tts/flutter_tts.dart';

import '../../../core/utils/xml_parser.dart';
import '../../ai_engine/services/local_llm_service.dart';
import '../../ai_engine/services/memory_service.dart';
import '../../ai_engine/services/model_manager.dart';
import 'emotion_controller.dart';

enum InputMode { text, voice }
enum ConversationState { idle, listening, thinking, speaking, error }

/// Central controller for the character screen.
/// Owns the LLM service, STT, TTS, emotion state, and conversation flow.
class CharacterController extends ChangeNotifier {
  CharacterController({required ModelManager modelManager})
      : _modelManager = modelManager;

  final ModelManager _modelManager;

  final LocalLlmService _llm = LocalLlmService();
  late final MemoryService _memory = MemoryService(llmService: _llm);

  final stt.SpeechToText _stt = stt.SpeechToText();
  final FlutterTts _tts = FlutterTts();

  ConversationState _state = ConversationState.idle;
  Emotion _emotion = Emotion.neutral;
  String _thoughtText = '';
  String _responseText = '';
  String? _errorMessage;
  InputMode _inputMode = InputMode.text;
  bool _sttAvailable = false;

  ConversationState get state => _state;
  Emotion get emotion => _emotion;
  String get thoughtText => _thoughtText;
  String get responseText => _responseText;
  String? get errorMessage => _errorMessage;
  InputMode get inputMode => _inputMode;
  bool get sttAvailable => _sttAvailable;
  bool get isListening => _state == ConversationState.listening;

  // -------------------------------------------------------------------------
  // Initialisation
  // -------------------------------------------------------------------------

  Future<void> init(File modelFile) async {
    await _initTts();
    await _initStt();
    try {
      await _llm.load(modelFile);
    } catch (e) {
      _setState(ConversationState.error,
          error: 'Model yüklenemedi: $e\nRam yetersiz olabilir veya dosya bozuk.');
    }
  }

  Future<void> _initTts() async {
    await _tts.setLanguage('tr-TR');
    await _tts.setSpeechRate(0.5);
    await _tts.setVolume(1.0);
    _tts.setCompletionHandler(() {
      // Return to idle after speaking.
      _setEmotion(Emotion.neutral);
      _setState(ConversationState.idle);
    });
  }

  Future<void> _initStt() async {
    final status = await Permission.microphone.status;
    if (status.isGranted) {
      _sttAvailable = await _stt.initialize();
    } else {
      final result = await Permission.microphone.request();
      if (result.isGranted) {
        _sttAvailable = await _stt.initialize();
      }
    }
    _inputMode = _sttAvailable ? InputMode.voice : InputMode.text;
    notifyListeners();
  }

  // -------------------------------------------------------------------------
  // Voice input
  // -------------------------------------------------------------------------

  Future<void> startListening() async {
    if (!_sttAvailable) return;
    _setEmotion(Emotion.listening);
    _setState(ConversationState.listening);
    await _stt.listen(
      onResult: (result) {
        if (result.finalResult && result.recognizedWords.isNotEmpty) {
          _stt.stop();
          _handleUserInput(result.recognizedWords);
        }
      },
      listenFor: const Duration(seconds: 15),
      pauseFor: const Duration(seconds: 3),
      cancelOnError: true,
    );
  }

  Future<void> stopListening() async {
    await _stt.stop();
    if (_state == ConversationState.listening) {
      _setEmotion(Emotion.neutral);
      _setState(ConversationState.idle);
    }
  }

  // -------------------------------------------------------------------------
  // Text input
  // -------------------------------------------------------------------------

  Future<void> sendText(String text) async {
    if (text.trim().isEmpty) return;
    await _handleUserInput(text.trim());
  }

  // -------------------------------------------------------------------------
  // Core conversation flow
  // -------------------------------------------------------------------------

  Future<void> _handleUserInput(String userInput) async {
    if (!_llm.isLoaded) {
      _setState(ConversationState.error,
          error: 'Model henüz hazır değil. Lütfen bekle.');
      return;
    }

    _setEmotion(Emotion.thinking);
    _setState(ConversationState.thinking);
    _thoughtText = '';
    _responseText = '';
    notifyListeners();

    try {
      final memoryContext = await _memory.getMemoryContext();
      final parsed = await _llm.generate(userInput, memoryContext);

      _thoughtText = parsed.thought;
      _responseText = parsed.response;

      final newEmotion = EmotionController.classify(parsed.response);
      _setEmotion(newEmotion);
      _setState(ConversationState.speaking);
      notifyListeners();

      // Speak only the response, not the inner thought.
      await _tts.speak(parsed.response);

      // Fire-and-forget memory extraction in the background.
      _memory.maybeLearnFrom(userInput);
    } catch (e) {
      _setState(ConversationState.error,
          error: 'Bir hata oluştu: $e');
    }
  }

  // -------------------------------------------------------------------------
  // Helpers
  // -------------------------------------------------------------------------

  void _setState(ConversationState s, {String? error}) {
    _state = s;
    _errorMessage = error;
    notifyListeners();
  }

  void _setEmotion(Emotion e) {
    _emotion = e;
    notifyListeners();
  }

  void clearError() {
    if (_state == ConversationState.error) {
      _setState(ConversationState.idle);
    }
  }

  @override
  void dispose() {
    _stt.cancel();
    _tts.stop();
    _llm.dispose();
    super.dispose();
  }
}
