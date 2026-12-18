import 'dart:convert';

import 'package:crypto/crypto.dart';

import '../../../../shared/domain/entities/section_ai_enhancement.dart';
import '../../../property_inspection/domain/models/inspection_models.dart';

/// A fingerprint of what the surveyor recorded for a screen: its answers, its note, and the answers of the "Limitations"
/// screens of its section. It does not depend on the sentence engine or on the wording of the sentences, so the app and the
/// report get the same value from the same record, and a change to what was recorded changes it.
class CommentaryRecord {
  CommentaryRecord(this.tree) {
    for (final s in tree.sections) {
      for (final n in s.nodes) {
        _sectionOf[n.id] = s;
      }
    }
  }

  final InspectionTreePayload tree;
  final Map<String, InspectionSectionDefinition> _sectionOf = {};

  String hash(String screenId, Map<String, Map<String, String>> allAnswers, String? note) {
    List<List<String>> answersOf(String id) => [
          for (final e in (allAnswers[id] ?? const <String, String>{}).entries)
            if (e.key != kAiEnhancementKey && e.value.trim().isNotEmpty) [e.key, e.value.trim()],
        ]..sort((a, b) => a[0].compareTo(b[0]));

    final limitation = <List<Object>>[];
    for (final n in _sectionOf[screenId]?.nodes ?? const <InspectionNodeDefinition>[]) {
      if (n.type != InspectionNodeType.screen || n.title.trim().toLowerCase() != 'limitations' || n.id == screenId) continue;
      final a = answersOf(n.id);
      if (a.isNotEmpty) limitation.add([n.id, a]);
    }
    final canonical = jsonEncode({
      'a': answersOf(screenId),
      'n': (note ?? '').trim(),
      'l': limitation,
    });
    return sha256.convert(utf8.encode(canonical)).toString().substring(0, 32);
  }
}
