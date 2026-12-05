/// The lines a repair screen prints for its Recommended Action / Priority ("Urgent: Action required urgently to prevent ...").
///
/// Every repair screen has its own line, so equal lines of different repairs are separate answers, not repeats, and the
/// report layers must not drop them as repeats. What the line says can change (an admin renames the options, the phrase
/// portal edits the line), so the engine that makes the lines tells the report layers which ones it made.
class RecommendedPriorityLines {
  RecommendedPriorityLines._();

  static final Set<String> _made = {};

  // the same shape as the key the report layers dedupe by
  static String _key(String line) => line.toLowerCase().replaceAll(RegExp(r'\s+'), ' ').replaceAll(RegExp(r'[^\w\s]'), '').trim();

  /// Called by the engine for each line it makes.
  static void made(String line) {
    final key = _key(line);
    if (key.isNotEmpty) _made.add(key);
  }

  /// True when the engine made this line in this run of the app.
  static bool wasMade(String phrase) => _made.contains(_key(phrase));
}
