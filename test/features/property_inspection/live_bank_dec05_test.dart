// The Inspection bank the live server serves after the 5 Dec 2026 publish (v348, tmp/client-edits-2026-12-05/live_insp_bank_v348.json,
// the client's own edits kept, the six priority lines added) drives the engine exactly as the bundled bank does for the priority
// line of every value on repair screens of the form. Skipped when the dump is not there.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';

const _field = 'actv_recommended_priority';
const _values = ['Immediate', 'Urgent', 'Short-term', 'Planned', 'Monitor', 'Investigate'];

Map<String, String> _bankOf(String raw) =>
    (jsonDecode(raw) as Map<String, dynamic>).map((k, v) => MapEntry(k, v.toString()));

void main() {
  final live = File('tmp/client-edits-2026-12-05/live_insp_bank_v348.json');
  if (!live.existsSync()) {
    test('live bank dump missing', () {}, skip: 'no dump');
    return;
  }
  final liveBank = _bankOf(live.readAsStringSync());
  final liveEngine = InspectionPhraseEngine(liveBank);
  final bundled = InspectionPhraseEngine(_bankOf(File('assets/property_inspection/phrase_texts.json').readAsStringSync()));

  const screens = [
    'activity_outside_property_repair_flashing',
    'activity_outside_property_roof_repair_tiles',
    'activity_outside_property_roof_repair_ridge_tiles',
    'activity_outside_property_chimney_repair_flaunching',
  ];

  test('the live bank has the six priority lines, each the word, a colon and the client meaning', () {
    for (final v in _values) {
      final key = '{RECOMMENDED_ACTION_PRIORITY}::{${v.toUpperCase().replaceAll('-', '_')}}';
      expect(liveBank[key], startsWith('$v: '), reason: key);
    }
  });

  test('the live bank prints the priority line of every value like the bundled bank', () {
    for (final s in screens) {
      for (final v in _values) {
        final fromLive = liveEngine.buildPhrases(s, {_field: v});
        expect(fromLive, bundled.buildPhrases(s, {_field: v}), reason: '$s $v');
        expect(fromLive.length, 1, reason: '$s $v');
        expect(fromLive.single, startsWith('$v: '), reason: '$s $v');
      }
    }
  });
}
