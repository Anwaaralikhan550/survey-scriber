// Client file of 15 Dec 2026 ("Surveyscriber Edit 15 Dec.docx"): Inspection engine behaviour (sentences from ticks).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';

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
}
