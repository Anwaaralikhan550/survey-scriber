import 'models/inspection_models.dart';

/// The words an admin typed as the label of a tick box, for the report.
///
/// The verbatim rules carry a word for each tick (`VerbatimToken.options`). The admin edits the label in the portal and
/// writes the bank sentence to fit it ("constructed of {H1_WALLS}." with the label "single skin brick walls"), so the
/// label is what the report must print where it says something else than the rule's word. A label that only differs in
/// case, punctuation or a trailing "(s)" is the same words: the rule's own word stays (it can carry "(s)" for the
/// number agreement).
class FieldWords {
  const FieldWords(this._byScreen);

  /// screen id -> tick box id -> label
  final Map<String, Map<String, String>> _byScreen;

  static const empty = FieldWords({});

  factory FieldWords.fromSections(Iterable<InspectionSectionDefinition> sections) {
    final byScreen = <String, Map<String, String>>{};
    for (final section in sections) {
      for (final node in section.nodes) {
        for (final field in node.fields) {
          if (field.type != InspectionFieldType.checkbox) continue;
          final label = field.label.trim();
          if (label.isEmpty) continue;
          (byScreen[node.id] ??= {})[field.id] = label;
        }
      }
    }
    return byScreen.isEmpty ? empty : FieldWords(byScreen);
  }

  bool get isEmpty => _byScreen.isEmpty;

  /// The words to print for tick [fieldId] of [screenId] instead of the rule's [ruleWord]; null when the rule's own word
  /// stands (no label, or the same words).
  String? instead(String screenId, String fieldId, String ruleWord) {
    final label = _byScreen[screenId]?[fieldId];
    if (label == null || same(label, ruleWord)) return null;
    return label;
  }

  /// "family bathroom(s)" and "Family bathroom" are the same words.
  static bool same(String a, String b) => _plain(a) == _plain(b);

  static String _plain(String s) =>
      s.toLowerCase().replaceAll('(s)', '').replaceAll(RegExp(r'[^a-z0-9 ]'), ' ').replaceAll(RegExp(r'\s+'), ' ').trim();
}
