// Client file "Valuation Edit Dec3 (1).docx" (4 Dec 2026): "(s)" becomes the singular or the plural where the answers say how many.
// Where the number is not known the sentence stays as it is today.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/number_agreement.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_inspection_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, v.toString()));
  final engine = InspectionPhraseEngine(bank);
  final valuationRaw = File('assets/property_valuation/phrase_texts.json').readAsStringSync();
  final valuation = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromRawJson(valuationRaw));
  final valuationTexts = ((jsonDecode(valuationRaw) as Map<String, dynamic>)['templates'] as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, (v as Map<String, dynamic>)['text'] as String? ?? ''));

  VerbatimRule rule(String id) => kVerbatimRules.firstWhere((r) => r.id == id);
  VerbatimToken token(String ruleId, String placeholder) => rule(ruleId).tokens.firstWhere((t) => t.token == placeholder);
  String say(String screen, Map<String, String> a) => engine.buildPhrases(screen, a).join(' ');

  // the answers that fire a rule: its gate, and the first choice of every token (like the generated rule tests)
  Map<String, String> base(String ruleId) {
    final r = rule(ruleId);
    final a = <String, String>{};
    if (r.whenField != null) a[r.whenField!] = r.whenValue!;
    for (final t in r.tokens) {
      if (t.constant != null) continue;
      if (t.dropdown != null) {
        a[t.dropdown!] = t.dropdownOptions.first;
      } else if (t.text != null) {
        a[t.text!] = 'sample';
      } else {
        a[t.options.keys.first] = 'true';
      }
    }
    return a;
  }

  // [n] choices of the token that lists the things (the first n of its options)
  Map<String, String> withChoices(String ruleId, String placeholder, int n) {
    final t = token(ruleId, placeholder);
    final a = base(ruleId)..removeWhere((k, _) => t.options.containsKey(k));
    for (final id in t.options.keys.take(n)) {
      a[id] = 'true';
    }
    return a;
  }

  String labels(String ruleId, String placeholder, int n) {
    final l = token(ruleId, placeholder).options.values.take(n).toList();
    return n == 1 ? l.first : '${l.sublist(0, n - 1).join(', ')} and ${l.last}';
  }

  group('the table', () {
    test('every fragment of every fix is in the bank text of its rule', () {
      final missing = <String>[];
      for (final e in kNumberAgreement.entries) {
        final rules = kVerbatimRules.where((r) => r.id == e.key).toList();
        expect(rules, isNotEmpty, reason: e.key);
        final texts = <String>[];
        for (final r in rules) {
          final masters = r.master == '@chimney' ? ['{E_CHIMNEY_SINGLE_STACK}', '{E_CHIMNEY_MULTI_STACK}'] : [r.master];
          for (final m in masters) {
            final t = bank['$m::${r.sub}'];
            if (t != null) texts.add(t);
          }
          final v = valuationTexts[valuationRuleKey(r.screen, r.id)];
          if (v != null) texts.add(v);
        }
        for (final fix in e.value.fixes) {
          if (!texts.any((t) => t.contains(fix.from))) missing.add('${e.key}: ${fix.from}');
        }
      }
      expect(missing, isEmpty);
    });

    test('a fix always takes the "(s)" out of what it covers', () {
      for (final e in kNumberAgreement.entries) {
        for (final fix in e.value.fixes) {
          if (!fix.from.contains('(s)')) continue;
          expect(fix.singular, isNot(contains('(s)')), reason: '${e.key} ${fix.from}');
          expect(fix.plural, isNot(contains('(s)')), reason: '${e.key} ${fix.from}');
        }
      }
    });

    test('the number of a "Number of stacks" dropdown', () {
      expect(NumberAgreement.ofNumberDropdown('One'), isFalse);
      for (final v in ['Two', 'Three', 'Multiple', ' two ']) {
        expect(NumberAgreement.ofNumberDropdown(v), isTrue, reason: v);
      }
      for (final v in [null, '', 'Several']) {
        expect(NumberAgreement.ofNumberDropdown(v), isNull, reason: '$v');
      }
    });
  });

  group('Chimney stacks (Number of stacks)', () {
    const s = 'activity_outside_property_stacks';
    test('Number: one stack and two stacks', () {
      expect(say(s, {'actv_stack_number': 'One'}), contains('The property has one stack.'));
      expect(say(s, {'actv_stack_number': 'Two'}), contains('The property has two stacks.'));
      expect(say(s, {'actv_stack_number': 'Multiple'}), contains('The property has multiple stacks.'));
    });
    test('Description, appearance and pots agree with the number', () {
      final a = {'actv_stack_number': 'One', 'st_brick': 'true', 'actv_stack_appearance': 'original', 'st_pot_clay': 'true'};
      final one = say(s, a);
      expect(one, contains('The chimney stack is constructed of'));
      expect(one, isNot(contains('(s)')));
      final two = say(s, {...a, 'actv_stack_number': 'Two'});
      expect(two, contains('The chimney stacks are constructed of'));
      expect(two, isNot(contains('(s)')));
    });
    test('no number chosen: the sentences stay as they are, "(s)" included', () {
      final out = say(s, {'st_brick': 'true'});
      expect(out, contains('The chimney stack(s) are constructed of'));
    });
  });

  group('Where the ticked choices are the things counted', () {
    test('Consumer unit: one and two places', () {
      const s = 'activity_service_about_electricity';
      final one = say(s, withChoices('g1_cu', '{ELE_CU_LOCATION}', 1));
      expect(one, contains('There is a consumer unit installed ${labels('g1_cu', '{ELE_CU_LOCATION}', 1)}.'));
      final two = say(s, withChoices('g1_cu', '{ELE_CU_LOCATION}', 2));
      expect(two, contains('There are consumer units installed ${labels('g1_cu', '{ELE_CU_LOCATION}', 2)}.'));
      expect(one + two, isNot(contains('unit(s)')));
    });
    test('Blocked fireplaces: is vented / are vented, has been sealed / have been sealed', () {
      const s = 'activity_in_side_property_fire_places_repair_blocked_fireplace';
      final v1 = say(s, withChoices('f5_vented', '{BLOCKED_LOCATIONS}', 1));
      expect(v1, contains('The fireplace in the ${labels('f5_vented', '{BLOCKED_LOCATIONS}', 1)} is vented.'));
      final v2 = say(s, withChoices('f5_vented', '{BLOCKED_LOCATIONS}', 2));
      expect(v2, contains('The fireplaces in the ${labels('f5_vented', '{BLOCKED_LOCATIONS}', 2)} are vented.'));
      final u1 = say(s, withChoices('f5_unvented', '{BLOCKED_LOCATIONS}', 1));
      expect(u1, contains('has been sealed'));
      final u2 = say(s, withChoices('f5_unvented', '{BLOCKED_LOCATIONS}', 2));
      expect(u2, contains('have been sealed'));
      expect(v1 + v2 + u1 + u2, isNot(contains('fireplace(s)')));
    });
    test('Recurring defects: the outside wall has been repaired / the outside walls have been repaired', () {
      const s = 'activity_outside_property_main_wall_repairs_movements';
      final r = rule('e4_mv_recurring');
      final a1 = withChoices('e4_mv_recurring', '{MOVE_LOCATIONS_RECURRING}', 1);
      final one = say(r.screen, a1);
      expect(one, contains('The outside wall to the ${labels('e4_mv_recurring', '{MOVE_LOCATIONS_RECURRING}', 1)} has been repaired'));
      final two = say(r.screen, withChoices('e4_mv_recurring', '{MOVE_LOCATIONS_RECURRING}', 2));
      expect(two, contains('The outside walls to the ${labels('e4_mv_recurring', '{MOVE_LOCATIONS_RECURRING}', 2)} have been repaired'));
      expect(s, isNotEmpty);
    });
    test('Kitchen sink: the sentences after it agree too', () {
      final r = rule('f6_sink');
      final one = say(r.screen, withChoices('f6_sink', '{SINK_ROOMS}', 1));
      expect(one, contains('sink is formed in'));
      expect(one, contains('it appears in'));
      expect(one, contains('The sink was inspected visually only and was not assessed'));
      final two = say(r.screen, withChoices('f6_sink', '{SINK_ROOMS}', 2));
      expect(two, contains('sinks are formed in'));
      expect(two, contains('they appear in'));
      expect(two, contains('The sinks were inspected visually only and were not assessed'));
      expect(one + two, isNot(contains('sink(s)')));
    });
    test('Fire trap risk: window / windows and has / have', () {
      final r = rule('e5_fire_trap');
      final one = say(r.screen, withChoices('e5_fire_trap', '{FIRE_LOCATIONS}', 1));
      expect(one, contains('The design of the window does not provide'));
      expect(one, contains('The affected window in the'));
      final two = say(r.screen, withChoices('e5_fire_trap', '{FIRE_LOCATIONS}', 2));
      expect(two, contains('The design of the windows does not provide'));
      expect(two, contains('The affected windows in the'));
      expect(one + two, isNot(contains('window(s)')));
    });
    test('Conservatory: a conservatory is located / conservatories are located, covering / coverings', () {
      final loc = rule('e7c_loc');
      expect(say(loc.screen, withChoices('e7c_loc', '{CP_LOCATIONS}', 1)), contains('The conservatory is located to the'));
      expect(say(loc.screen, withChoices('e7c_loc', '{CP_LOCATIONS}', 2)), contains('The conservatories are located to the'));
      final fl = rule('e7c_floor');
      expect(say(fl.screen, withChoices('e7c_floor', '{CP_FLOOR_COVERING}', 1)), isNot(contains('covering(s)')));
      expect(say(fl.screen, withChoices('e7c_floor', '{CP_FLOOR_COVERING}', 2)), contains(' coverings.'));
      expect(say(fl.screen, withChoices('e7c_floor', '{CP_FLOOR_COVERING}', 1)), isNot(contains(' coverings.')));
    });
    test('Local environment: feature / features', () {
      final r = rule('a4_lenv');
      expect(say(r.screen, withChoices('a4_lenv', '{A4_FEATURES}', 1)), contains('the following environmental feature that may influence'));
      expect(say(r.screen, withChoices('a4_lenv', '{A4_FEATURES}', 2)), contains('the following environmental features that may influence'));
    });
    test('Repair timber floor: the defect is considered / the defects are considered', () {
      final r = rule('f4_repair');
      expect(say(r.screen, withChoices('f4_repair', '{FLOOR_DEFECTS}', 1)), contains('the defect is considered'));
      expect(say(r.screen, withChoices('f4_repair', '{FLOOR_DEFECTS}', 2)), contains('the defects are considered'));
    });
    test('Poor chimney condition and Removed chimney', () {
      final p = rule('e1l_poor');
      expect(say(p.screen, withChoices('e1l_poor', '{CS_POOR_LOCATIONS}', 1)), contains('The chimney stack on the'));
      expect(say(p.screen, withChoices('e1l_poor', '{CS_POOR_LOCATIONS}', 1)), contains('of the building is in poor condition'));
      expect(say(p.screen, withChoices('e1l_poor', '{CS_POOR_LOCATIONS}', 2)), contains('The chimney stacks on the'));
      expect(say(p.screen, withChoices('e1l_poor', '{CS_POOR_LOCATIONS}', 2)), contains('of the building are in poor condition'));
      final r = rule('e1l_removed');
      expect(say(r.screen, withChoices('e1l_removed', '{CS_REMOVED_LOCATIONS}', 1)), contains('the removed chimney stack received'));
      expect(say(r.screen, withChoices('e1l_removed', '{CS_REMOVED_LOCATIONS}', 2)), contains('the removed chimney stacks received'));
    });
  });

  group('Where the number is not known the sentence stays as it is', () {
    test('words typed under Other that name several things: "(s)" stays', () {
      final r = rule('g1_cu');
      final t = token('g1_cu', '{ELE_CU_LOCATION}');
      final a = base('g1_cu')..removeWhere((k, _) => t.options.containsKey(k));
      a[t.otherCheckbox!] = 'true';
      a[t.otherText!] = 'kitchen and garage';
      expect(say(r.screen, a), contains('consumer unit(s) installed kitchen and garage'));
      a[t.otherText!] = 'garage';
      expect(say(r.screen, a), contains('There is a consumer unit installed garage.'));
    });
    test('a rule that is not in the table is untouched', () {
      final r = rule('g1_cu_nf');
      expect(say(r.screen, {...base('g1_cu_nf')}), contains('consumer unit(s)'));
    });
  });

  group('Valuation', () {
    test('the consumer unit follows the number of places', () {
      const s = 'activity_service_about_electricity';
      final t = token('g1_cu', '{ELE_CU_LOCATION}');
      final ids = t.options.keys.toList();
      expect(valuation.buildPhrases(s, {ids[0]: 'true'}).join(' '), contains('There is a consumer unit installed'));
      expect(valuation.buildPhrases(s, {ids[0]: 'true', ids[1]: 'true'}).join(' '), contains('There are consumer units installed'));
    });
    test('the chimney sentences keep "(s)": the sentence is joined to the next one by its wording', () {
      const s = 'activity_outside_property_stacks';
      final a = {'st_brick': 'true', 'actv_stack_appearance': 'original', 'android_material_design_spinner3': 'Good'};
      for (final n in ['One', 'Two']) {
        final out = valuation.buildPhrases(s, {...a, 'actv_stack_number': n}).join(' ');
        expect(out, contains('The chimney stack(s) are constructed of brick and some or all the stacks are original.'), reason: n);
        expect(out, contains('the chimney stack(s) appear in good condition'), reason: n);
      }
    });
  });
}
