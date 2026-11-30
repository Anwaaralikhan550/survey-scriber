// Client edit list, 29 Nov 2026 (Survey Scriber Edit Nov 29 2026.docx), Inspection items.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';

void main() {
  final phraseTexts = (jsonDecode(
    File('assets/property_inspection/phrase_texts.json').readAsStringSync(),
  ) as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, v?.toString() ?? ''));
  final engine = InspectionPhraseEngine(phraseTexts);
  final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
  final nodes = {for (final s in tree.sections) for (final n in s.nodes) n.id: n};

  Map<String, String> ticks(List<String> ids, [Map<String, String> extra = const {}]) =>
      {for (final i in ids) i: 'true', ...extra};
  List<String> phrases(String screen, Map<String, String> answers) => engine.buildPhrases(screen, answers);
  String say(String screen, Map<String, String> answers) => phrases(screen, answers).join(' ');
  List<String> labels(String screen) => nodes[screen]!.fields.map((f) => f.label).toList();
  List<String> ids(String screen) => nodes[screen]!.fields.map((f) => f.id).toList();

  group('4 Repair window: "have other defects" captures text', () {
    const s = 'activity_outside_property_windows_repairs_repair_window';
    test('the screen has an Other text box that shows only with the tick', () {
      final f = {for (final x in nodes[s]!.fields) x.id: x};
      expect(f['e5rd_other_defects_text']!.type, InspectionFieldType.text);
      expect(f['e5rd_other_defects_text']!.conditionalOn, 'e5rd_have_other_defects');
      expect(ids(s).indexOf('e5rd_other_defects_text'), ids(s).indexOf('e5rd_have_other_defects') + 1);
    });
    test('typed text is printed in the sentence', () {
      final out = say(s, ticks(['e5rl_lounge', 'e5rd_are_rotten', 'e5rd_have_other_defects'], {'e5rd_other_defects_text': 'peeling paint'}));
      expect(out, contains('are rotten and peeling paint'));
      expect(out, isNot(contains('have other defects')));
    });
    test('answers saved before the text box existed still print "have other defects"', () {
      final out = say(s, ticks(['e5rl_lounge', 'e5rd_are_rotten', 'e5rd_have_other_defects']));
      expect(out, contains('are rotten and have other defects'));
    });
    test('nothing ticked prints nothing for it', () {
      expect(say(s, ticks(['e5rl_lounge', 'e5rd_are_rotten'])), isNot(contains('other')));
    });
  });
}
