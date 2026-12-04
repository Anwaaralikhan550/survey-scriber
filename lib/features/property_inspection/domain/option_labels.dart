import 'models/inspection_models.dart';

/// The words an admin chose for dropdown options, without touching what is stored.
///
/// A survey keeps the option's original value, so saved answers, report rules and
/// conditions carry on working. Only what people read changes: the dropdown and
/// the sentence in the report.
class OptionLabels {
  const OptionLabels(this._byScreen);

  /// screen id -> field id -> stored value -> words to show
  final Map<String, Map<String, Map<String, String>>> _byScreen;

  static const empty = OptionLabels({});

  factory OptionLabels.fromSections(Iterable<InspectionSectionDefinition> sections) {
    final byScreen = <String, Map<String, Map<String, String>>>{};
    for (final section in sections) {
      for (final node in section.nodes) {
        for (final field in node.fields) {
          final labels = field.optionLabels;
          if (labels == null || labels.isEmpty) continue;
          (byScreen[node.id] ??= {})[field.id] = labels;
        }
      }
    }
    return byScreen.isEmpty ? empty : OptionLabels(byScreen);
  }

  bool get isEmpty => _byScreen.isEmpty;

  /// These labels also for [screens]: a form screen that holds other screens carries the words an admin chose for its
  /// fields, while the rules still ask by the id of the screen they were written for.
  ///
  /// [renamed] names, for a held screen, the fields that have another id on the merged screen (rule id -> id on the merged
  /// screen): the rules of that screen ask for the words of the field by the id they know.
  OptionLabels alsoFor(
    Iterable<String> screens,
    String from, {
    Map<String, Map<String, String>> renamed = const {},
  }) {
    final fields = _byScreen[from];
    if (fields == null) return this;
    Map<String, Map<String, String>> forScreen(String screen) {
      final renames = renamed[screen];
      if (renames == null) return fields;
      final out = {...fields};
      renames.forEach((ruleId, mergedId) {
        final words = fields[mergedId];
        if (words == null) {
          out.remove(ruleId);
        } else {
          out[ruleId] = words;
        }
      });
      return out;
    }

    return OptionLabels({..._byScreen, for (final s in screens) if (s != from) s: forScreen(s)});
  }

  /// [answers] as the rules of a screen read them when its fields have other ids on the screen that holds them: [ids] maps
  /// the id in [answers] to the id the rules use. The words chosen for an option move with their field.
  static Map<String, String> withIds(Map<String, String> answers, Map<String, String> ids) {
    final out = {...answers};
    ids.forEach((from, to) {
      out.remove(to);
      out.remove('$_sayPrefix$to');
      final value = answers[from];
      if (value != null) out[to] = value;
      final words = answers['$_sayPrefix$from'];
      if (words != null) out['$_sayPrefix$to'] = words;
    });
    return out;
  }

  /// The words for [value], or [value] itself when it was not renamed.
  String show(String screenId, String fieldId, String value) =>
      _byScreen[screenId]?[fieldId]?[value] ?? value;

  static const _sayPrefix = '\u0000say:';

  /// [answers] plus the words to print for this screen's renamed options. The
  /// stored values stay as they are, because rules compare against them.
  Map<String, String> withWords(String screenId, Map<String, String> answers) {
    final fields = _byScreen[screenId];
    if (fields == null) return answers;
    final out = {...answers};
    fields.forEach((fieldId, labels) {
      final word = labels[(answers[fieldId] ?? '').trim()];
      if (word != null) out['$_sayPrefix$fieldId'] = word;
    });
    return out;
  }

  /// What to print for [fieldId]: the renamed words, otherwise the stored
  /// value. "Other" with words typed in its `<field>_other_text` box prints
  /// those words.
  static String say(Map<String, String> answers, String fieldId) {
    final value = (answers[fieldId] ?? '').trim();
    if (value.toLowerCase() == 'other') {
      final typed = (answers['${fieldId}_other_text'] ?? '').trim();
      if (typed.isNotEmpty) return typed;
    }
    return (answers['$_sayPrefix$fieldId'] ?? value).trim();
  }

  /// True unless [fieldId] is "Other" with nothing typed for it.
  static bool named(Map<String, String> answers, String fieldId) =>
      (answers[fieldId] ?? '').trim().toLowerCase() != 'other' ||
      (answers['${fieldId}_other_text'] ?? '').trim().isNotEmpty;
}
