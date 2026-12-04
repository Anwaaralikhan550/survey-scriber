// The Inspection bank the live server serves after the 4 Dec 2026 publish (v303): the engine on it prints the priority line and
// the singular / plural sentences exactly as it does on the bundled bank.
import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';

void main() {
  final live = ((jsonDecode(File('tmp/client-edits-2026-12-04b/live_insp_v303.json').readAsStringSync()) as Map<String, dynamic>)['bank'] as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, v.toString()));
  final bundled = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>).map((k, v) => MapEntry(k, v.toString()));
  final a = InspectionPhraseEngine(live);
  final b = InspectionPhraseEngine(bundled);
  test('live bank: priority line and plural sentences', () {
    final cases = <String, Map<String, String>>{
      'activity_outside_property_repair_flashing': {'actv_recommended_priority': 'Urgent'},
      'activity_outside_property_stacks': {'actv_stack_number': 'Two', 'st_brick': 'true'},
      'activity_service_about_electricity': {'g1c_under_the_stairs': 'true', 'g1c_in_the_entrance_hall': 'true'},
    };
    for (final e in cases.entries) {
      final out = a.buildPhrases(e.key, e.value);
      expect(out, isNotEmpty, reason: e.key);
      expect(out, b.buildPhrases(e.key, e.value), reason: e.key);
    }
    expect(a.buildPhrases('activity_outside_property_repair_flashing', cases['activity_outside_property_repair_flashing']!), ['Recommended Action / Priority: Urgent']);
    expect(a.buildPhrases('activity_outside_property_stacks', cases['activity_outside_property_stacks']!).join(' '), contains('The chimney stacks are constructed of brick'));
    expect(a.buildPhrases('activity_service_about_electricity', cases['activity_service_about_electricity']!).join(' '), contains('There are consumer units installed under the stairs and in the entrance hall.'));
  });
}
