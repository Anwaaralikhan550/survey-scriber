// Client file of 15 Dec 2026 ("Surveyscriber Edit 15 Dec.docx"): Inspection engine behaviour (sentences from ticks).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/field_words.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';

Map<String, String> _bank() => (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
    .map((k, v) => MapEntry(k, v.toString()));

void main() {
  final engine = InspectionPhraseEngine(_bank());

  group('C1 Wood boring: "no sentence generated" without a Location', () {
    const screen = 'activity_in_side_property_wood_work_repair_infestation';
    const ticks = {'f7s_minor': 'true', 'f7a_active': 'true', 'f7p_staircase': 'true'};

    test('severity, activity and parts are enough; the location clause is left out', () {
      final text = engine.buildPhrases(screen, ticks).join(' ');
      expect(text, contains('I found minor evidence of active wood-boring insect activity in parts of the staircase. The extent of any concealed damage'));
      expect(text, isNot(contains('{WB_')));
      expect(text, isNot(contains('in the .')));
    });

    test('a typed Location still prints its clause', () {
      final text = engine.buildPhrases(screen, {...ticks, 'et_wb_location': 'loft'}).join(' ');
      expect(text, contains('in parts of the staircase in the loft. The extent of any concealed damage'));
    });

    test('several parts and "Other" read as before', () {
      final text = engine.buildPhrases(screen, {
        'f7s_significant': 'true',
        'f7a_historic': 'true',
        'f7p_floorboards': 'true',
        'f7p_skirting': 'true',
        'f7p_other': 'true',
        'f7p_other_text': 'door frames',
      }).join(' ');
      expect(text, contains('significant evidence of historic wood-boring insect activity in parts of the floorboards, skirting and door frames. The extent'));
    });

    test('nothing ticked, or a blank without a choice, prints nothing', () {
      expect(engine.buildPhrases(screen, const {}), isEmpty);
      expect(engine.buildPhrases(screen, {'f7s_minor': 'true', 'f7a_active': 'true'}).where((p) => p.contains('wood-boring insect activity')), isEmpty);
      expect(engine.buildPhrases(screen, {'et_wb_location': 'loft'}).where((p) => p.contains('wood-boring insect activity')), isEmpty);
    });
  });

  group('C4 ticked-box words follow the label typed in the portal', () {
    // The bank sentences as the client wrote them in the portal (live bank of 14 Dec 2026).
    final live = InspectionPhraseEngine({
      '{F_CEILINGS}::{F2_DESCRIPTION}': 'Description: The ceilings are formed of {CEILING_MATERIALS} with {CEILING_FINISHES} finishes.',
      '{F_WALLS_AND_PARTITIONS}::{F3_DESCRIPTION}':
          'Description: The walls in the property are constructed of {WALL_CONSTRUCTION} walls with {WALL_FINISH} finishes.',
    });
    final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
    final withLabels = live.withLabelsFrom(tree.sections);

    const ceilings = 'inside_property_ceilings_about_ceilings';
    const ceilingTicks = {'f2m_plaster': 'true', 'f2m_plasterboard': 'true', 'f2f_painted': 'true', 'f2f_papered': 'true'};
    const walls = 'activity_inside_property_wap_walls';
    const wallTicks = {
      'f3m_solid_masonry': 'true',
      'f3m_timber_stud_partitions': 'true',
      'f3f_paint': 'true',
      'f3f_plaster': 'true',
      'f3f_tiling': 'true',
    };

    test('Ceilings: "plasterboard" and "lath and plaster" ticked print those words (was "plaster and plasterboard")', () {
      expect(live.buildPhrases(ceilings, ceilingTicks).join(' '), contains('formed of plaster and plasterboard with'));
      expect(withLabels.buildPhrases(ceilings, ceilingTicks).join(' '),
          contains('The ceilings are formed of plasterboard and lath and plaster with painted and papered finishes.'));
    });

    test("F3 Walls: the client's own sentence, \"painted, rendered and tiled\"", () {
      expect(live.buildPhrases(walls, wallTicks).join(' '), contains('with paint, plaster and tiling finishes'));
      expect(withLabels.buildPhrases(walls, wallTicks).join(' '),
          contains('The walls in the property are constructed of solid masonry and stud partition walls with painted, rendered and tiled finishes.'));
    });

    test("a tick whose token is not set to follow the label keeps the rule's word (the label is the form text there)", () {
      final garage = InspectionPhraseEngine({
        '{H_GARAGE}::{H1_WALLS}': 'Walls: The garage is constructed of {H1_WALLS}. Where the garage comprises single-skin brick walls, it should be noted.',
      }).withLabelsFrom(tree.sections);
      final out = garage.buildPhrases('activity_grounds_garage', {'cb_h1_walls': 'true', 'h1w_block': 'true'}).join(' ');
      expect(out, contains('constructed of block.'));
      expect(out, isNot(contains('block walls')));
    });

    test("a label with the same words keeps the rule's own word", () {
      expect(FieldWords.same('family bathroom(s)', 'Family bathroom'), isTrue);
      expect(FieldWords.same('timber-clad', 'timber clad'), isTrue);
      expect(FieldWords.same('plaster', 'plasterboard'), isFalse);
      final words = FieldWords.fromSections(tree.sections);
      expect(words.instead(ceilings, 'f2f_painted', 'painted'), isNull);
      expect(words.instead(ceilings, 'f2m_plaster', 'plaster'), 'plasterboard');
      expect(words.instead(ceilings, 'no_such_field', 'x'), isNull);
      expect(words.instead('no_such_screen', 'f2m_plaster', 'plaster'), isNull);
    });

    test('an edit made in the portal after the app was built is followed at once', () {
      final json = jsonDecode(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
      void setLabel(Object? node) {
        if (node is Map<String, dynamic>) {
          if (node['id'] == walls) {
            for (final f in node['fields'] as List) {
              if (f['id'] == 'f3f_paint') f['label'] = 'decorated';
            }
          }
          node.values.forEach(setLabel);
        } else if (node is List) {
          node.forEach(setLabel);
        }
      }

      setLabel(json);
      final edited = InspectionTreePayload.fromJson(jsonEncode(json));
      final out = live.withLabelsFrom(edited.sections).buildPhrases(walls, wallTicks).join(' ');
      expect(out, contains('with decorated, rendered and tiled finishes.'));
    });
  });
}
