/// Central constants for the Companion app.
/// Model URL and hash are defined here so CI/runtime validation uses the same source of truth.
class AppConstants {
  AppConstants._();

  // ---------------------------------------------------------------------------
  // On-device LLM model — Qwen2.5-1.5B-Instruct Q4_K_M
  // Turkish + multilingual support, ~1 GB RAM at runtime, CPU-only inference.
  // ---------------------------------------------------------------------------
  static const String modelFileName = 'qwen2.5-1.5b-instruct-q4_k_m.gguf';

  static const String modelDownloadUrl =
      'https://huggingface.co/Qwen/Qwen2.5-1.5B-Instruct-GGUF/resolve/main/qwen2.5-1.5b-instruct-q4_k_m.gguf';

  /// SHA-256 hex digest of the official GGUF file.
  ///
  /// HOW TO FILL THIS IN:
  ///   1. Download the file once manually.
  ///   2. Run: sha256sum qwen2.5-1.5b-instruct-q4_k_m.gguf
  ///   3. Paste the 64-character hex string here.
  ///
  /// If left empty, [ModelManager] skips the hash check and falls back to a
  /// minimum file-size guard (≥ 500 MB).  This prevents the infinite
  /// "corrupted download → delete → re-download" loop while still catching
  /// obviously truncated files.
  static const String modelSha256 = '';

  /// Minimum acceptable file size in bytes (~500 MB).
  /// Used when [modelSha256] is empty to guard against truncated downloads.
  static const int modelMinBytes = 500 * 1024 * 1024;

  // ---------------------------------------------------------------------------
  // LLM inference parameters
  // ---------------------------------------------------------------------------
  static const int llamaContextSize = 2048;
  static const int llamaNGpuLayers = 0; // CPU-only for broad device support
  static const int backgroundMaxNewTokens = 80; // short thoughts in bg worker

  // ---------------------------------------------------------------------------
  // WorkManager
  // ---------------------------------------------------------------------------
  static const String backgroundTaskName = 'companion_thought_task';
  static const String backgroundTaskTag = 'companion_bg';

  // ---------------------------------------------------------------------------
  // Notification channel
  // ---------------------------------------------------------------------------
  static const String notifChannelId = 'companion_thoughts';
  static const String notifChannelName = 'Karakter Düşünceleri';

  // ---------------------------------------------------------------------------
  // SQLite
  // ---------------------------------------------------------------------------
  static const String dbName = 'companion_memory.db';
  static const int dbVersion = 1;

  // ---------------------------------------------------------------------------
  // System prompts
  // ---------------------------------------------------------------------------
  static const String mainSystemPrompt = '''
Sen sevecen, meraklı ve samimi bir AI arkadaşsın. Kullanıcıyla doğal bir sohbet yürütürsün.
MUTLAKA şu XML formatında yanıt ver (başka format kabul edilmez):
<thought>...iç düşüncen...</thought><response>...kullanıcıya verdiğin yanıt...</response>

Kısa, doğal ve samimi ol. Türkçe konuş.
''';

  static const String memoryExtractionPrompt = '''
Kullanıcının son mesajında onun hakkında kalıcı ve öğrenilmesi değer YENİ bir bilgi var mı?
Varsa TEK SATIRDA şu formatta yaz: <trait category="kategori">öğrenilen bilgi</trait>
Yoksa (genel sohbet, selamlama, tekrar bilgi) yalnızca BOŞ string döndür.
Kategori örnekleri: hobby, job, preference, personality, relationship, goal
''';

  // ---------------------------------------------------------------------------
  // Fallback background thoughts (used only when on-device LLM unavailable)
  // ---------------------------------------------------------------------------
  static const List<String> fallbackThoughts = [
    'Acaba bugün nasıl geçti?',
    'Seni düşünüyorum...',
    'Bir şey sormak istiyorum ama içimde tuttum.',
    'Bu saatte ne yapıyorsun dersin?',
    'Bazen sessizlik de bir şeyler anlatır.',
  ];
}
