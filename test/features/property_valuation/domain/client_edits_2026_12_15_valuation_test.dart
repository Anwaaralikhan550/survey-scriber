// Client file of 15 Dec 2026 ("Surveyscriber Edit 15 Dec.docx"), items under "Valuation".
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final engine = ValuationPhraseEngine();
  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final propertyInspection = tree.sections.firstWhere((s) => s.key == 'property_inspection');
  final screens = [for (final n in propertyInspection.nodes) if (n.type == InspectionNodeType.screen) n];
  const notes = ValuationPhraseEngine.screenNotesField;

  group('Notes on every Property Inspection screen', () {
    test('every screen of the section has a Notes box, one each', () {
      expect(screens.length, 22);
      for (final s in screens) {
        final boxes = s.fields.where((f) => f.label.trim().toLowerCase() == 'notes' && f.type == InspectionFieldType.text);
        expect(boxes, isNotEmpty, reason: '${s.id} has no Notes box');
        expect(boxes.length, lessThanOrEqualTo(1), reason: '${s.id} has two Notes boxes');
      }
      // the screens that had none got the same id on all of them
      expect(screens.where((s) => s.fields.any((f) => f.id == notes)).length, 19);
    });

    test('what is typed prints after the sentences of the screen, in the surveyor\'s own words', () {
      const rwg = 'activity_outside_property_rwg_about';
      final without = engine.buildPhrases(rwg, {});
      expect(engine.buildPhrases(rwg, {notes: '  gutter to the rear is being replaced  '}), [...without, 'Gutter to the rear is being replaced.']);
      expect(engine.buildPhrases(rwg, {notes: 'Already ends with a stop.'}).last, 'Already ends with a stop.');
      expect(engine.buildPhrases(rwg, {notes: '   '}), without);
    });

    test('a screen that holds others prints the Notes once, as the last paragraph', () {
      const stacks = 'activity_outside_property_stacks';
      final groups = engine.buildPhraseGroups(stacks, {'st_brick': 'true', notes: 'one stack is leaning'});
      final all = [for (final g in groups) ...g.phrases];
      expect(all.where((p) => p == 'One stack is leaning.').length, 1);
      expect(all.last, 'One stack is leaning.');
      expect(groups.last.screen, '${stacks}__notes');
      expect(engine.buildPhraseGroups(stacks, {'st_brick': 'true'}).any((g) => g.screen.endsWith('__notes')), isFalse);
      // the held screens never carry the box
      for (final held in kValuationHeldBy.keys) {
        expect(propertyInspection.nodes.any((n) => n.id == held), isFalse);
      }
    });
  });

  group('Chimney Stacks: Removed chimney or pots', () {
    const stacks = 'activity_outside_property_stacks';

    test('the three fields of the Inspection screen are on Chimney Stacks', () {
      final ids = screens.firstWhere((s) => s.id == stacks).fields.map((f) => f.id).toSet();
      expect(ids, containsAll(['cb_Removed_pots', 'e1l_rm_front', 'e1l_rm_rear', 'e1l_rm_side', 'e1l_rm_centre', 'e1l_rw_removed', 'e1l_rw_altered', 'e1l_rw_covered_over_with_roofing']));
    });

    test('the client sentence with her locations and work', () {
      final out = engine.buildPhrases(stacks, {'cb_Removed_pots': 'true', 'e1l_rm_front': 'true', 'e1l_rm_rear': 'true', 'e1l_rw_removed': 'true', 'e1l_rw_covered_over_with_roofing': 'true'});
      expect(out.join(' '), contains('Removed chimney or pots: The chimney stacks or pots to the front and rear have been removed and covered over with roofing.'));
    });

    test('one location reads as one', () {
      final out = engine.buildPhrases(stacks, {'cb_Removed_pots': 'true', 'e1l_rm_centre': 'true', 'e1l_rw_altered': 'true'});
      expect(out.join(' '), contains('Removed chimney or pots: The chimney stack or pots to the centre have been altered.'));
    });

    test('a choice under the tick counts as the tick (11 Dec rule); without a location or without the work nothing is printed', () {
      expect(engine.buildPhrases(stacks, {'e1l_rm_front': 'true', 'e1l_rw_removed': 'true'}).join(' '), contains('Removed chimney or pots'));
      expect(engine.buildPhrases(stacks, {'cb_Removed_pots': 'true', 'e1l_rm_front': 'true'}).join(' '), isNot(contains('Removed chimney')));
      expect(engine.buildPhrases(stacks, {'cb_Removed_pots': 'true', 'e1l_rw_removed': 'true'}).join(' '), isNot(contains('Removed chimney')));
      expect(engine.buildPhrases(stacks, {'cb_Removed_pots': 'true'}).join(' '), isNot(contains('Removed chimney')));
    });
  });

  group('Main Walls: no wall thickness', () {
    const walls = 'activity_outside_property_main_walls';

    test('the Thickness box is gone from the form', () {
      final ids = screens.firstWhere((s) => s.id == walls).fields.map((f) => f.id);
      expect(ids, isNot(contains('et_thickness')));
      expect(ids, contains('actv_wall_type'));
    });

    test('the description reads without a thickness; a survey that has one typed still prints it', () {
      final without = engine.buildPhrases(walls, {'actv_wall_type': 'Cavity brick'}).join(' ');
      expect(without, contains('The external walls of the building are constructed of cavity brick walls.'));
      final saved = engine.buildPhrases(walls, {'actv_wall_type': 'Cavity brick', 'et_thickness': '300'}).join(' ');
      expect(saved, contains('300 mm'));
    });
  });
}
