/// Determines the companion's emotional state from LLM response text using
/// lightweight keyword/rule-based classification — no external API needed.
enum Emotion { neutral, happy, excited, sad, thinking, listening }

class EmotionController {
  EmotionController._();

  static const _happyKeywords = [
    'harika', 'süper', 'çok mutlu', 'mutluyum', 'sevindim', 'güzel',
    'mükemmel', 'seviyorum', 'teşekkür', 'muhteşem', 'bravo', 'tebrikler',
    'wonderful', 'great', 'happy', 'love',
  ];

  static const _excitedKeywords = [
    'heyecanlı', 'inanamıyorum', 'wow', 'vay', 'gerçekten mi', 'şaşırdım',
    'inanılmaz', 'olağanüstü', 'bu çok', 'beklemedim', 'amazing',
    'incredible', 'excited', 'omg', 'omg!',
  ];

  static const _sadKeywords = [
    'üzgün', 'üzüldüm', 'kötü', 'yorgunum', 'zor', 'acı', 'hüzün',
    'endişe', 'kaygı', 'sıkıldım', 'can sıkıcı', 'sad', 'sorry', 'tired',
    'difficult', 'hard',
  ];

  static const _thinkingKeywords = [
    'hmm', 'düşünüyorum', 'emin değilim', 'belki', 'sanırım', 'galiba',
    'bilmiyorum', 'let me think', 'not sure', 'maybe', 'perhaps',
    'ilginç', 'interesting',
  ];

  /// Classifies [text] into an [Emotion].
  static Emotion classify(String text) {
    final lower = text.toLowerCase();

    int score(List<String> keywords) =>
        keywords.where((kw) => lower.contains(kw)).length;

    final scores = {
      Emotion.happy: score(_happyKeywords),
      Emotion.excited: score(_excitedKeywords),
      Emotion.sad: score(_sadKeywords),
      Emotion.thinking: score(_thinkingKeywords),
    };

    final best = scores.entries
        .where((e) => e.value > 0)
        .fold<MapEntry<Emotion, int>?>(null, (best, e) {
      if (best == null || e.value > best.value) return e;
      return best;
    });

    return best?.key ?? Emotion.neutral;
  }
}
