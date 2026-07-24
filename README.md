# AI Companion — Android

Offline-first Android AI companion app with:

- **On-device LLM** — [Qwen2.5-1.5B-Instruct Q4\_K\_M](https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF) via `llama_cpp_dart`
- **2D animated character** — Rive state machine (`CharacterStateMachine`) with emotion-driven animations; built-in fallback animated avatar when `.riv` is absent
- **Voice interaction** — real on-device STT (`speech_to_text`) + TTS (`flutter_tts`)
- **Thought bubble** — character's inner monologue (`<thought>`) displayed but not spoken
- **Adaptive memory** — SQLite (`sqflite`) stores learned user traits; injected into every LLM prompt
- **Background notifications** — WorkManager triggers periodic companion thoughts via `flutter_local_notifications`

---

## Quick Start

```bash
cd companion-app
flutter pub get
flutter run            # dev build on a connected Android device
flutter build apk --release --target-platform android-arm64
```

The app downloads the ~1 GB GGUF model on first launch. You need an internet
connection for that step only; all inference runs fully offline afterward.

---

## Project Structure

```
lib/
├── main.dart
├── core/
│   ├── database/memory_db.dart          # SQLite trait storage
│   └── utils/
│       ├── app_constants.dart           # Model URL, hash, prompts
│       ├── notification_helper.dart     # Local notifications
│       └── xml_parser.dart             # <thought>/<response> parser
└── features/
    ├── ai_engine/
    │   ├── background/background_worker.dart   # WorkManager dispatcher
    │   └── services/
    │       ├── local_llm_service.dart          # llama_cpp_dart wrapper
    │       ├── memory_service.dart             # Trait extraction + storage
    │       └── model_manager.dart             # Download / SHA-256 verify
    └── character/
        ├── controllers/
        │   ├── background_theme_controller.dart  # Day/night palette
        │   ├── character_controller.dart         # STT + TTS + LLM flow
        │   └── emotion_controller.dart           # Keyword → Emotion
        └── presentation/
            └── character_screen.dart            # Single-screen Stack UI
```

---

## Rive Character

Place your `character.riv` file in `assets/` and declare it in `pubspec.yaml`
(already done). The file must contain a state machine named exactly
`CharacterStateMachine` with boolean inputs:

| Input | Triggered when |
|---|---|
| `isHappy` | Response classified as happy |
| `isExcited` | Response classified as excited |
| `isSad` | Response classified as sad |
| `isThinking` | Generating a response |
| `isListening` | Microphone is active |

If the file or state machine is absent, the app renders a fully animated
fallback avatar (pixel-art face with emotion colours + idle pulse + blink).

---

## Model

| Property | Value |
|---|---|
| Name | `qwen2.5-1.5b-instruct-q4_k_m.gguf` |
| Source | Qwen/Qwen2.5-1.5B-Instruct-GGUF (HuggingFace) |
| Size | ~1 GB |
| Context | 2 048 tokens |
| GPU layers | 0 (CPU-only) |
| Languages | Turkish + multilingual |

Update `AppConstants.modelSha256` in `lib/core/utils/app_constants.dart`
with the correct SHA-256 digest before shipping.

---

## GitHub Actions

Push to `main` or `master` to trigger `.github/workflows/build.yml`.
The workflow builds a signed-debug `app-release.apk` for `arm64-v8a`
and uploads it as an artifact.

> **NDK version:** `26.3.11579264` — required by `llama_cpp_dart` for native
> llama.cpp compilation.
