/// Parses the structured XML output that the on-device LLM is instructed to produce.
///
/// Expected format:
///   <thought>inner thought text</thought><response>reply to user</response>
///
/// If the model omits tags (hallucination / edge case), the raw text is placed
/// entirely in [ParsedAiResponse.response] and [thought] is left empty.
class ParsedAiResponse {
  const ParsedAiResponse({required this.thought, required this.response});

  final String thought;
  final String response;

  @override
  String toString() =>
      'ParsedAiResponse(thought: "$thought", response: "$response")';
}

class XmlParser {
  XmlParser._();

  static final RegExp _thoughtRegex =
      RegExp(r'<thought>([\s\S]*?)<\/thought>', caseSensitive: false);
  static final RegExp _responseRegex =
      RegExp(r'<response>([\s\S]*?)<\/response>', caseSensitive: false);
  static final RegExp _traitRegex = RegExp(
    r"<trait\s+category=['\"]([^'\"]*)['\"]>([\s\S]*?)<\/trait>",
    caseSensitive: false,
  );

  /// Parses a full LLM response into thought + response parts.
  static ParsedAiResponse parse(String rawText) {
    final thoughtMatch = _thoughtRegex.firstMatch(rawText);
    final responseMatch = _responseRegex.firstMatch(rawText);

    final thought = thoughtMatch?.group(1)?.trim() ?? '';
    final response = responseMatch?.group(1)?.trim() ?? rawText.trim();

    return ParsedAiResponse(thought: thought, response: response);
  }

  /// Parses a memory-extraction response.
  /// Returns `(category, traitText)` or null if the LLM produced no trait.
  static ({String category, String trait})? parseTrait(String rawText) {
    final match = _traitRegex.firstMatch(rawText);
    if (match == null) return null;
    final category = match.group(1)?.trim() ?? 'general';
    final trait = match.group(2)?.trim() ?? '';
    if (trait.isEmpty) return null;
    return (category: category, trait: trait);
  }
}
