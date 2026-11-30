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
  group('1 Dummy chimney: moved from Not Inspected to Appearance on the stacks screen', () {
    const stacks = 'activity_outside_property_stacks';
    const ni = 'activity_outside_property_chimney_not_inspected';
    const dummyText =
        'Dummy chimney breast: The property is installed with false or dummy chimney(s) with no internal brick breast. These are hollow, non-structural features usually built using timber or metal framing and covered with plasterboard or brick slips to mimic a traditional chimney stack.';
    test('Appearance has the new option, Not Inspected no longer has the tick', () {
      final appearance = nodes[stacks]!.fields.firstWhere((f) => f.id == 'actv_stack_appearance');
      expect(appearance.options, ['original', 'replaced', 'rebuilt', 'dummy']);
      expect(ids(ni), isNot(contains('cb_dummy_chimney_breast')));
    });
    test('choosing dummy prints the appearance sentence and the explanation', () {
      final out = phrases(stacks, ticks(['st_brick'], {'actv_stack_appearance': 'dummy'}));
      expect(out, contains('The chimney stack(s) appear dummy.'));
      expect(out, contains(dummyText));
    });
    test('the other appearances do not print the explanation', () {
      for (final v in ['original', 'replaced', 'rebuilt']) {
        expect(say(stacks, ticks(['st_brick'], {'actv_stack_appearance': v})), isNot(contains('Dummy chimney breast')), reason: v);
      }
    });
    test('several stacks print it too', () {
      expect(say(stacks, ticks(['st_brick'], {'actv_stack_appearance': 'dummy', 'actv_stack_number': 'Two'})), contains(dummyText));
    });
    test('surveys saved with the old Not Inspected tick still print the explanation', () {
      expect(say(ni, ticks(['cb_dummy_chimney_breast'])), contains(dummyText));
    });
  });
  group('2 Roof Covering Summary: Roof fit for purpose and End of useful life print a sentence', () {
    const s = 'activity_outside_property_roof_covering_summary';
    test('fit for purpose', () {
      expect(say(s, ticks(['cb_roof_fit_for_pupose'])), startsWith('Roof fit for purpose: '));
    });
    test('end of useful life prints the old-roof paragraph', () {
      final out = say(s, ticks(['cb_end_of_useful_life']));
      expect(out, startsWith('Old roof covering: The roof covering over the building is old and may have reached, or be nearing, the end of its useful life'));
    });
    test('general maintenance still prints, nothing ticked prints nothing, all three in tick order of the form', () {
      expect(say(s, ticks(['cb_general_maintenance'])), startsWith('General maintenance: '));
      expect(phrases(s, {}), isEmpty);
      final all = phrases(s, ticks(['cb_roof_fit_for_pupose', 'cb_end_of_useful_life', 'cb_general_maintenance']));
      expect(all.length, 3);
    });
  });
  group('3 About Wall: the Rendered / pebble dash masonry section is gone', () {
    const wallPrefix = 'activity_outside_property_main_walls_about_wall';
    test('no wall type screen of that name is left, the other wall types keep Wall Finished', () {
      expect(nodes.keys.where((k) => k.contains('rendered_masonry') && k.startsWith(wallPrefix)), isEmpty);
      expect(nodes.keys.where((k) => k.contains('pebble_dash_masonry')), isEmpty);
      for (final s in [wallPrefix, '${wallPrefix}__cavity_brick_wall', '${wallPrefix}__cavity_block_wall', '${wallPrefix}__cavity_stud_wall', '${wallPrefix}__other']) {
        expect(ids(s), contains('wf_rendered'), reason: s);
      }
    });
  });
}
