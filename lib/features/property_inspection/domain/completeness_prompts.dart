import 'dart:convert';

import '../../../shared/domain/entities/survey.dart';

/// The reminders of the optional Inspection Completeness Assistant for one screen.
class CompletenessReminders {
  const CompletenessReminders({required this.key, required this.lines});

  /// The screen or group the reminders are kept under: dismissing them hides them for everything under it.
  final String key;
  final List<String> lines;
}

/// Short reminders shown on the screens of an inspection, kept as a bank of text so that they are changed without an app
/// update (client specification, section 6). They are only reminders: nothing here is added to the report or to the
/// answers, and nothing here is written by AI.
///
/// The bank maps a screen id, or a group id (a group stands for every screen under it), to the reminders, one per line.
/// `<id>@LEVEL_2` and `<id>@LEVEL_3` give a level its own reminders; with none the plain `<id>` is used. A level's entry
/// that is empty switches the reminders off for that level.
class CompletenessPrompts {
  const CompletenessPrompts(this._bank);

  const CompletenessPrompts.empty() : _bank = const {};

  final Map<String, String> _bank;

  bool get isEmpty => _bank.values.every((v) => v.trim().isEmpty);

  /// Null (and so an empty bank) for a value that is missing or not a map of text.
  factory CompletenessPrompts.parse(String? json) {
    if (json == null || json.trim().isEmpty) return const CompletenessPrompts.empty();
    try {
      final decoded = jsonDecode(json);
      if (decoded is! Map<String, dynamic>) return const CompletenessPrompts.empty();
      return CompletenessPrompts({
        for (final e in decoded.entries)
          if (e.value is String) e.key: e.value as String,
      });
    } catch (_) {
      return const CompletenessPrompts.empty();
    }
  }

  /// The reminders for a screen of a survey of [level]. [lineage] is the screen and then its groups, nearest first; the
  /// nearest one that has reminders for the level is used.
  CompletenessReminders? remindersFor({required List<String> lineage, required SurveyLevel level}) {
    final suffix = level == SurveyLevel.level3 ? '@LEVEL_3' : '@LEVEL_2';
    for (final id in lineage) {
      final text = _bank.containsKey('$id$suffix') ? _bank['$id$suffix'] : _bank[id];
      if (text == null) continue;
      final lines = linesOf(text);
      // A level whose entry is empty has none, and the groups above are not asked.
      return lines.isEmpty ? null : CompletenessReminders(key: id, lines: lines);
    }
    return null;
  }

  /// One reminder per line; a leading bullet is dropped.
  static List<String> linesOf(String text) => [
        for (final raw in text.split(RegExp(r'\r?\n')))
          if (raw.replaceFirst(RegExp(r'^\s*[-*•]\s*'), '').trim().isNotEmpty)
            raw.replaceFirst(RegExp(r'^\s*[-*•]\s*'), '').trim(),
      ];
}
