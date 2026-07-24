import 'dart:math';

import 'package:flutter/widgets.dart';
import 'package:workmanager/workmanager.dart';

import '../../../core/database/memory_db.dart';
import '../../../core/utils/app_constants.dart';
import '../../../core/utils/notification_helper.dart';

// ─────────────────────────────────────────────────────────────────────────────
// DESIGN DECISION — WHY THE LLM IS NOT CALLED IN THE BACKGROUND WORKER
// ─────────────────────────────────────────────────────────────────────────────
// WorkManager's callbackDispatcher runs in a *headless* Flutter isolate.
// Platform-channel plugins (MethodChannel-based) ARE supported in this isolate
// when WidgetsFlutterBinding.ensureInitialized() is called — WorkManager itself
// relies on this for its own channel.  Lightweight plugins like
// flutter_local_notifications and sqflite therefore work fine here.
//
// The LLM (llama_cpp_dart) is intentionally excluded for two practical reasons:
//
//   1. RESOURCE LIMITS — Android gives background processes very little memory
//      and CPU time.  Loading a 1 GB+ GGUF model in a background isolate would
//      trigger an OOM kill on most devices before the first token is generated.
//
//   2. TIME LIMITS — WorkManager tasks on Android 12+ have a hard ~10-minute
//      execution window.  On-device LLM inference (cold-load + generate) easily
//      exceeds this on mid-range hardware.
//
// RESULT: Background notifications always use the pre-written fallback thought
// list.  The real LLM (with full memory context) runs only inside the main app
// isolate where there are no resource or time constraints imposed by the OS.
// ─────────────────────────────────────────────────────────────────────────────

/// Top-level callback required by WorkManager.
/// Must be annotated with @pragma('vm:entry-point') so the Dart AOT compiler
/// does not tree-shake it.
@pragma('vm:entry-point')
void callbackDispatcher() {
  Workmanager().executeTask((taskName, inputData) async {
    WidgetsFlutterBinding.ensureInitialized();
    await NotificationHelper().init();

    try {
      await _runThoughtTask();
    } catch (_) {
      // Even if the DB read fails, still show a notification so the companion
      // always sends some signal to the user.
      await NotificationHelper().showNotification(
        '💭 Karakterin Düşüncesi',
        _randomFallbackThought(category: null),
      );
    }

    return true;
  });
}

/// Picks a contextual fallback thought and shows a notification.
/// Reads the user's trait categories from SQLite (lightweight, MethodChannel-
/// based, safe in background) to choose a thematically relevant sentence.
Future<void> _runThoughtTask() async {
  final db = MemoryDatabase();
  String? dominantCategory;

  try {
    final traits = await db.getAllTraits();
    if (traits.isNotEmpty) {
      dominantCategory = traits.first.toLowerCase();
    }
  } catch (_) {
    // DB read is best-effort; proceed with generic thought on failure.
  }

  final thought = _randomFallbackThought(category: dominantCategory);
  await NotificationHelper().showNotification(
    '💭 Karakterin Düşüncesi',
    thought,
  );
}

/// Returns a thought from the pre-written list.
/// When [category] is provided, prefers thematically related sentences.
String _randomFallbackThought({required String? category}) {
  const hobbyThoughts = [
    'Bugün hobilerinden biri için vakit buldun mu?',
    'Aklım biraz önce sevdiğin şeylere takıldı...',
  ];
  const eveningThoughts = [
    'Günün nasıl geçti acaba?',
    'Bu saatte ne yapıyorsun dersin?',
    'Umarım bugün güzel şeyler olmuştur.',
  ];

  final hour = DateTime.now().hour;
  final isEvening = hour >= 18 || hour < 6;

  List<String> pool;

  if (category != null &&
      (category.contains('hobby') || category.contains('interest'))) {
    pool = hobbyThoughts;
  } else if (isEvening) {
    pool = eveningThoughts;
  } else {
    pool = AppConstants.fallbackThoughts;
  }

  return pool[Random().nextInt(pool.length)];
}
