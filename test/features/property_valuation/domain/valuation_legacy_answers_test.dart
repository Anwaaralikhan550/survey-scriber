// Surveys saved before the 13/17/23 Nov wording changes hold old tick ids and old option values (an old pitched-roof
// tile tick, "Satisfactory", an old Flat/House type...). They must keep printing the words they always printed, now that
// every sentence comes from the bank.
//
// The fixture is taken from the baseline of the engine as it was BEFORE the bank migration
// (tmp/valuation-bank-migration/baseline.json.gz, made on 28 Nov 2026): for every screen, answer sets that contain an
// id or a dropdown value the current tree no longer has, with the exact sentences that engine printed.
// 30 Nov 2026: the general_details and accommodation_summary cases now expect the client's new wording ("Status: ...",
// "Garage: The property comes with ...", the purpose sentence); the other screens are unchanged.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final cases = (jsonDecode(File('test/fixtures/valuation_legacy_answers.json').readAsStringSync()) as List)
      .cast<Map<String, dynamic>>();
  final bank = File('assets/property_valuation/phrase_texts.json').readAsStringSync();

  test('the fixture covers the screens that keep legacy wording', () {
    expect(cases.length, greaterThan(200));
    final screens = {for (final c in cases) c['screen'] as String};
    expect(screens.length, greaterThanOrEqualTo(40));
    for (final must in [
      'general_details', 'val_pitched_roof', 'val_flat_roof', 'val_other_roof', 'val_walls_type', 'val_floor_ext',
      'val_gas', 'val_water', 'val_damp_meter', 'val_electric_material', 'val_hot_water_central_heating', 'overall_condition',
    ]) {
      expect(screens, contains(must));
    }
  });

  test('every old answer set prints exactly the old sentences', () {
    final engine = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromRawJson(bank));
    final wrong = <String>[];
    for (final c in cases) {
      final answers = (c['answers'] as Map).map((k, v) => MapEntry('$k', '$v'));
      final expected = (c['expected'] as List).map((e) => '$e').toList();
      final got = engine.buildPhrases(c['screen'] as String, answers);
      if (jsonEncode(got) != jsonEncode(expected)) {
        wrong.add('${c['screen']} ${jsonEncode(answers)}\n  was: ${jsonEncode(expected)}\n  now: ${jsonEncode(got)}');
      }
    }
    expect(wrong, isEmpty, reason: '${wrong.length} of ${cases.length} legacy cases changed:\n${wrong.take(8).join('\n')}');
  });

  test('a legacy sentence is bank wording too: switching its key off removes it, nothing else changes', () {
    final raw = jsonDecode(bank) as Map<String, dynamic>;
    final templates = raw['templates'] as Map<String, dynamic>;
    const key = 'VB.val_pitched_roof.LEGACY_COVERING';
    expect(templates.containsKey(key), isTrue);
    ValuationPhraseEngine engineWith(Map<String, dynamic> r) => ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromJson(r));
    final before = engineWith(raw);
    final original = Map<String, dynamic>.from(templates[key] as Map);
    templates[key] = {...original, 'text': ''};
    final off = engineWith(raw);
    var changed = 0;
    for (final c in cases.where((c) => c['screen'] == 'val_pitched_roof')) {
      final a = (c['answers'] as Map).map((k, v) => MapEntry('$k', '$v'));
      final withText = before.buildPhrases('val_pitched_roof', a);
      final without = off.buildPhrases('val_pitched_roof', a);
      if (jsonEncode(withText) == jsonEncode(without)) continue;
      changed++;
      expect(without.join(' ').length, lessThan(withText.join(' ').length), reason: jsonEncode(a));
      expect(withText.join(' ').contains(original['text'].toString().split('{').first.trim()), isTrue, reason: jsonEncode(a));
    }
    expect(changed, greaterThan(0), reason: 'at least one saved pitched-roof case uses the legacy covering sentence');
  });
}
