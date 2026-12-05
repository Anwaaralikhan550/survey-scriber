// Client edit list, 29 Nov 2026 (Survey Scriber Edit Nov 29 2026.docx), Inspection items.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/legacy_answer_migration.dart';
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
  group('5 Conservatory and Porch roof: single glazed and double glazed options', () {
    const roofs = {
      'activity_outside_property_conservatory_porch_roof': 'e7cr',
      'activity_outside_property_conservatory_porch_roof__roof': 'e7pr',
    };
    roofs.forEach((screen, pre) {
      test('$screen has the two new ticks and prints them', () {
        expect(labels(screen), containsAllInOrder(['single glazed', 'double glazed', 'glass']));
        expect(say(screen, ticks(['${pre}_single_glazed'])), 'Roof: The roof is formed in single glazed materials.');
        expect(say(screen, ticks(['${pre}_single_glazed', '${pre}_double_glazed', '${pre}_glass'])),
            'Roof: The roof is formed in single glazed, double glazed and glass materials.');
        expect(say(screen, ticks(['${pre}_roofing_tiles'])), 'Roof: The roof is formed in roofing tiles materials.');
      });
    });
  });

  group('6 Conservatory and Porch walls, doors and windows: no "and" between glazing and frame', () {
    const loc = 'activity_outside_property_conservatory_porch_location_construction';
    const locP = 'activity_outside_property_conservatory_porch_location_construction__location_and_construction';
    const doors = 'activity_outside_property_conservatory_porch_doors';
    const doorsP = 'activity_outside_property_conservatory_porch_doors__doors';
    test('walls: glazing then frame, one run of words', () {
      expect(say(loc, ticks(['e7cl_front', 'e7cw_double_glazed', 'e7cw_pvc_framed'])), contains('The walls comprise double-glazed uPVC framed wall sections.'));
      expect(say(locP, ticks(['e7pl_front', 'e7pw_double_glazed', 'e7pw_pvc_framed'])), contains('The walls comprise double-glazed uPVC framed wall sections.'));
      expect(say(loc, ticks(['e7cl_front', 'e7cw_single_glazed', 'e7cw_double_glazed', 'e7cw_timber_framed', 'e7cw_aluminium_framed'])),
          contains('The walls comprise single-glazed and double-glazed timber framed and aluminium framed wall sections.'));
      expect(say(loc, ticks(['e7cl_front', 'e7cw_double_glazed'])), contains('The walls comprise double-glazed wall sections.'));
      expect(say(loc, ticks(['e7cl_front', 'e7cw_pvc_framed'])), contains('The walls comprise uPVC framed wall sections.'));
      expect(say(loc, ticks(['e7cl_front', 'e7cw_double_glazed', 'e7cw_other'], {'e7cw_other_text': 'brick'})), contains('double-glazed brick wall sections'));
    });
    test('doors and windows: glazing then frame', () {
      expect(say(doors, ticks(['e7cd_double_glazed', 'e7cd_pvc'])), 'Doors and Windows: The conservatory comprises double-glazed uPVC door(s), and window(s).');
      expect(say(doorsP, ticks(['e7pd_double_glazed', 'e7pd_pvc'])), 'Doors and Windows: The porch comprises double-glazed uPVC door(s), and window(s).');
      expect(say(doors, ticks(['e7cd_single_glazed', 'e7cd_double_glazed', 'e7cd_timber', 'e7cd_aluminium'])),
          'Doors and Windows: The conservatory comprises single-glazed and double-glazed timber and aluminium door(s), and window(s).');
      expect(say(doors, ticks(['e7cd_triple_glazed'])), 'Doors and Windows: The conservatory comprises triple-glazed door(s), and window(s).');
    });
  });
  group('7 Repair conservatory and Repair porch are separate sections', () {
    const c = 'activity_outside_property_conservatory_porch_repairs';
    const p = 'activity_outside_property_conservatory_porch_repairs__porch';
    test('two screens, no Conservatory/Porch toggle, each with only its own ticks', () {
      expect(nodes[c]!.title, 'Repair conservatory');
      expect(nodes[p]!.title, 'Repair porch');
      expect(nodes[c]!.parentId, nodes[p]!.parentId);
      for (final s in [c, p]) {
        expect(ids(s), isNot(contains('actv_cp')), reason: s);
        expect(nodes[s]!.fields.where((f) => f.conditionalOn != null && f.conditionalOn!.contains('actv_cp')), isEmpty, reason: s);
      }
      expect(ids(c).where((i) => i.startsWith('e7pre_') || i.startsWith('e7prd_')), isEmpty);
      expect(ids(p).where((i) => i.startsWith('e7cre_') || i.startsWith('e7crd_')), isEmpty);
      // 4 Dec 2026: the client dropped "(s)" from door, window and wall in the admin (client_label_edits_2026-12-04.json).
      expect(labels(c), containsAll(['door', 'window', 'glazing', 'cracked', 'are misted']));
      expect(labels(p), containsAll(['door', 'window', 'glazing', 'cracked', 'are misted over']));
    });
    test('each prints standalone', () {
      expect(say(c, ticks(['e7cre_roof', 'e7crd_leaking'])), startsWith('Repair conservatory: The conservatory roof are leaking.'));
      expect(say(p, ticks(['e7pre_door', 'e7prd_rotten'])), startsWith('Repair porch: The porch door are rotten.'));
      expect(say(c, ticks(['e7pre_door', 'e7prd_rotten'])), isEmpty);
      expect(say(p, ticks(['e7cre_roof', 'e7crd_leaking'])), isEmpty);
    });
    test('Other text capture still works on both', () {
      expect(say(c, ticks(['e7cre_other', 'e7crd_other'], {'e7cre_other_text': 'gable', 'e7crd_other_text': 'stained'})), contains('The conservatory gable are stained.'));
      expect(say(p, ticks(['e7pre_other', 'e7prd_other'], {'e7pre_other_text': 'gable', 'e7prd_other_text': 'stained'})), contains('The porch gable are stained.'));
    });
    test('a survey saved with the old toggle on Conservatory keeps its answers on the conservatory screen only', () {
      final old = {'actv_cp': 'Conservatory', 'e7cre_roof': 'true', 'e7crd_leaking': 'true', 'e7pre_door': 'true', 'e7prd_rotten': 'true'};
      final onC = migrateLegacyAnswers(c, old);
      expect(onC.containsKey('actv_cp'), isFalse);
      expect(say(c, onC), startsWith('Repair conservatory: The conservatory roof are leaking.'));
      expect(mergeMovedAnswers(p, const {}, old), isEmpty);
    });
    test('a survey saved with the old toggle on Porch shows its answers on the porch screen only', () {
      final old = {'actv_cp': 'Porch', 'e7pre_door': 'true', 'e7prd_rotten': 'true', 'e7cre_roof': 'true', 'e7crd_leaking': 'true'};
      expect(say(c, migrateLegacyAnswers(c, old)), isEmpty);
      final onP = migrateLegacyAnswers(p, mergeMovedAnswers(p, const {}, old));
      expect(say(p, onP), startsWith('Repair porch: The porch door are rotten.'));
    });
  });
  group('8 Other Joinery and Finishes: Decorations comes after Condition', () {
    const s = 'activity_outside_property_other_joinery_and_finishes_main_screen';
    test('on the form', () {
      expect(ids(s).indexOf('actv_decorations'), ids(s).indexOf('actv_joinery_condition') + 1);
    });
    test('in the report', () {
      final out = phrases(s, ticks(['e8m_timber'], {'actv_joinery_condition': 'Fair', 'actv_decorations': 'Weathered'}));
      final c = out.indexWhere((x) => x.startsWith('Condition:'));
      final d = out.indexWhere((x) => x.startsWith('Decorations:'));
      expect(c, greaterThanOrEqualTo(0));
      expect(d, c + 1);
    });
  });

  group('9 Defective Joinery: minor impact damage is no longer an option', () {
    const s = 'activity_outside_property_other_joinery_and_finishes_defective_joinery';
    test('removed from the form, the other options print', () {
      expect(ids(s), isNot(contains('e8dj_minor_impact_damage')));
      expect(say(s, ticks(['e8dj_loose_fascias', 'e8dj_open_joints'])), contains('loose fascias and open joints'));
    });
    test('a survey saved with it ticked still prints it', () {
      final out = say(s, ticks(['e8dj_loose_fascias', 'e8dj_minor_impact_damage']));
      expect(out, contains('minor impact damage'));
      expect(out, contains('loose fascias'));
    });
  });
  group('10 Garden Finishes and Structures / Repair / Nearby trees', () {
    const s = 'activity_other_repair_nearby_trees';
    const tail = 'You should contact a qualified person for further investigation and advice.';
    test('effects and defects together (unchanged sentence)', () {
      final out = say(s, ticks(['h2ta_property', 'cb_significant_cracks'], {'actv_condition': 'Defects noted'}));
      expect(out, contains('Detrimental effects on the property were noted, including significant cracks. $tail'));
    });
    test('effects only now print a sentence', () {
      final out = say(s, ticks(['h2ta_property', 'h2ta_fencing'], {'actv_condition': 'Defects noted'}));
      expect(out, contains('Detrimental effects on the property and fencing were noted. $tail'));
    });
    test('defects only now print a sentence', () {
      final out = say(s, ticks(['cb_subsidence_movement'], {'actv_condition': 'Defects noted'}));
      expect(out, contains('Detrimental effects were noted, including subsidence movement. $tail'));
    });
    test('Other has text capture on both lists and the typed words are printed', () {
      expect(ids(s), containsAll(['h2ta_other_text', 'h2td_other', 'h2td_other_text']));
      final out = say(s, ticks(['h2ta_other', 'h2td_other'], {'actv_condition': 'Defects noted', 'h2ta_other_text': 'garage wall', 'h2td_other_text': 'heave'}));
      expect(out, contains('Detrimental effects on the garage wall were noted, including heave. $tail'));
      expect(say(s, ticks(['h2ta_other'], {'actv_condition': 'Defects noted', 'h2ta_other_text': 'garage wall'})), contains('Detrimental effects on the garage wall were noted. $tail'));
    });
    test('nothing ticked prints no effects sentence; No defects unchanged', () {
      expect(say(s, {'actv_condition': 'Defects noted'}), isNot(contains('Detrimental effects')));
      expect(say(s, {'actv_condition': 'No defects'}), contains('No defects: No significant detrimental effects'));
    });
  });
  group('11 Knotweed: Found shows the four management options', () {
    const s = 'activity_grounds_other_area_knotweed';
    test('the four options are asked only when Found is chosen', () {
      final f = nodes[s]!.fields.firstWhere((x) => x.id == 'actv_h3_management');
      expect(f.options, ['Management A', 'Management B', 'Management C', 'Management D']);
      expect(f.conditionalOn, 'actv_status');
      expect(f.conditionalValue, 'Found');
    });
    test('each option prints its sentence after Found', () {
      for (final m in ['A', 'B', 'C', 'D']) {
        final out = phrases(s, {'actv_status': 'Found', 'actv_h3_management': 'Management $m'});
        expect(out.first, startsWith('Found: Japanese knotweed was identified'), reason: m);
        expect(out.last, startsWith('Management $m: '), reason: m);
      }
    });
  });
  group('12 Inside Property / Limitations: Moisture readings removed', () {
    const s = 'activity_inside_property_limitation';
    test('no longer on the form, the other limitations still print', () {
      expect(ids(s), isNot(contains('cb_f0_moisture')));
      expect(say(s, ticks(['cb_f0_concealed'])), isNotEmpty);
    });
    test('a survey saved with it ticked still prints it', () {
      expect(say(s, ticks(['cb_f0_moisture'])), isNotEmpty);
    });
  });
  group('13 Roof / Heavy roof says "too heavy"', () {
    const s = 'activity_inside_property_repair_heavy_roof';
    test('tick label and sentence', () {
      expect(labels(s), ['Too heavy', 'Recommended Action / Priority']); // the priority dropdown (client, 4 Dec 2026) is last on every repair screen
      expect(say(s, ticks(['cb_not_inspected'])), startsWith('Too heavy: The roof covering is too heavy and has caused the roof structure'));
    });
  });

  group('14 Roof timber structure: notching removed', () {
    const s = 'activity_inside_property_repair_timber_structure';
    test('not on the form, others print', () {
      expect(ids(s), isNot(contains('f1td_notching')));
      expect(labels(s), containsAll(['distortion', 'splitting', 'cracking', 'alterations']));
      expect(say(s, ticks(['f1td_distortion', 'f1td_cracking'])), contains('distortion and cracking'));
    });
    test('a survey saved with notching ticked still prints it', () {
      expect(say(s, ticks(['f1td_distortion', 'f1td_notching'])), contains('notching'));
    });
  });
  group('15 Walls and Partitions / Dampness: separate options, penetrating and rising can both be chosen', () {
    const s = 'activity_in_side_property_wap_dampness';
    test('three ticks instead of the list', () {
      expect(ids(s).take(5), ['cb_damp_none', 'cb_damp_penetrating', 'cb_damp_rising', 'et_location', 'et_location_rising']);
      expect(labels(s).take(3), ['No damp', 'Penetrating damp', 'Suspected rising damp']);
      expect(ids(s), isNot(contains('damp_status')));
    });
    test('each prints its sentence', () {
      expect(say(s, ticks(['cb_damp_none'])), startsWith('No Damp:'));
      expect(say(s, ticks(['cb_damp_penetrating'], {'et_location': 'kitchen'})), startsWith('Penetrating damp noted: Elevated moisture readings were recorded to sections of the wall surfaces including the kitchen.'));
      expect(say(s, ticks(['cb_damp_rising'], {'et_location_rising': 'hall'})), startsWith('Suspected rising damp: Elevated moisture readings were recorded at the base of the wall(s), consistent with possible rising damp, including the hall.'));
    });
    test('penetrating and rising together print both, each with its own location', () {
      final out = phrases(s, ticks(['cb_damp_penetrating', 'cb_damp_rising'], {'et_location': 'kitchen', 'et_location_rising': 'hall'}));
      expect(out.where((x) => x.startsWith('Penetrating damp noted:')).single, contains('the kitchen.'));
      expect(out.where((x) => x.startsWith('Suspected rising damp:')).single, contains('the hall.'));
    });
    test('source known with causes still follows penetrating damp', () {
      final out = say(s, ticks(['cb_damp_penetrating', 'f3dc_leaking_pipework'], {'et_location': 'kitchen', 'actv_status_91': 'Damp source known'}));
      expect(out, contains('likely to result from leaking pipework'));
    });
    test('a survey saved with the old list keeps what the surveyor chose', () {
      final pen = migrateLegacyAnswers(s, {'damp_status': 'Penetrating damp noted', 'et_location': 'kitchen'});
      expect(pen['cb_damp_penetrating'], 'true');
      expect(say(s, pen), contains('including the kitchen.'));
      final rise = migrateLegacyAnswers(s, {'damp_status': 'Suspected rising damp', 'et_location': 'hall'});
      expect(rise['cb_damp_rising'], 'true');
      expect(say(s, rise), contains('including the hall.'));
      expect(say(s, rise), isNot(contains('Penetrating')));
      expect(say(s, migrateLegacyAnswers(s, {'damp_status': 'No damp'})), startsWith('No Damp:'));
    });
  });
  group('16 "has been formed" is no longer an option', () {
    const s = 'activity_in_side_property_wap_removed_wall';
    test('Internal Alterations', () {
      expect(labels(s), isNot(contains('has been formed')));
      expect(say(s, ticks(['f3ia_removed', 'f3ia_altered'])), contains('has been removed and altered.'));
    });
    test('no screen anywhere offers it', () {
      for (final n in nodes.values) {
        expect(n.fields.where((f) => f.label.toLowerCase() == 'has been formed'), isEmpty, reason: n.id);
      }
    });
    test('a survey saved with it ticked still prints it', () {
      expect(say(s, ticks(['f3ia_removed', 'f3ia_has_been_formed'])), contains('has been formed'));
    });
  });
  group('17 Walls and Partitions: Repairs section', () {
    const s = 'activity_inside_property_wap_repairs_walls';
    test('a Repairs group with a Repair Walls screen sits in Walls and Partitions after the other screens', () {
      expect(nodes[s]!.title, 'Repair Walls');
      expect(nodes[s]!.parentId, 'group_repairs_wap');
      final g = tree.sections.expand((x) => x.nodes).firstWhere((n) => n.id == 'group_repairs_wap');
      expect(g.title, 'Repairs');
      expect(g.parentId, 'group_f3_walls_and_partitions_63');
      final walls = tree.sections.expand((x) => x.nodes).firstWhere((n) => n.id == 'group_walls_and_partitions_64');
      expect(g.order!, greaterThan(walls.order!));
    });
    test('Repair soon prints the sentence with the chosen rooms and defects', () {
      expect(say(s, ticks(['f3r_soon_lounge', 'f3r_soon_kitchen', 'f3r_soon_cracked', 'f3r_soon_damp'], {'actv_status': 'Repair soon'})),
          'The walls of the lounge and kitchen are cracked and damp. This should be repaired soon.');
    });
    test('Repair now prints the sentence with the risk reference', () {
      expect(say(s, ticks(['f3r_now_property', 'f3r_now_hollow'], {'actv_status': 'Repair now'})),
          'The walls of the property are hollow over large areas (See Section J1 - Risks). This should be repaired now.');
    });
    test('Other has text capture, the other status stays silent', () {
      expect(say(s, ticks(['f3r_soon_room_other', 'f3r_soon_defect_other'], {'actv_status': 'Repair soon', 'f3r_soon_room_other_text': 'hall', 'f3r_soon_defect_other_text': 'bulging'})),
          'The walls of the hall are bulging. This should be repaired soon.');
      expect(say(s, ticks(['f3r_now_lounge', 'f3r_now_hollow'], {'actv_status': 'Repair soon'})), isEmpty);
      expect(say(s, {}), isEmpty);
    });
  });
  group('18 Issues for Legal Advice / Guarantees: Others has text capture', () {
    const s = 'activity_issues_glazed_sections';
    const base = 'Others: Any other significant repair, improvement, or structural work where guarantees, warranties or certification are available';
    test('text box shows with the tick, typed words follow the sentence', () {
      final f = nodes[s]!.fields.firstWhere((x) => x.id == 'et_i2_others');
      expect(f.type, InspectionFieldType.text);
      expect(f.conditionalOn, 'cb_i2_others');
      expect(say(s, ticks(['cb_i2_others'], {'et_i2_others': 'loft insulation'})), '$base, including loft insulation.');
    });
    test('without text the sentence is as before', () {
      expect(say(s, ticks(['cb_i2_others'])), '$base.');
      expect(say(s, ticks(['cb_i2_others'], {'et_i2_others': '   '})), '$base.');
      expect(say(s, {}), isEmpty);
    });
  });
}
