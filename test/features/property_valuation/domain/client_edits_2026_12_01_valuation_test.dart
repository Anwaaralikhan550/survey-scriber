// Client answers of 1 Dec 2026 to the Valuation questions (Survey Scriber Edit Dec 1 2026.docx).
// docs/CLIENT-EDITS-DEC01-PLAN.md: one group per step.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final engine = ValuationPhraseEngine();
  final bankRaw = File('assets/property_valuation/phrase_texts.json').readAsStringSync();
  final templates = (jsonDecode(bankRaw) as Map<String, dynamic>)['templates'] as Map<String, dynamic>;

  List<String> phrases(String screen, Map<String, String> a) => engine.buildPhrases(screen, a);

  group('S1 chimney stacks: one sentence', () {
    const screen = 'activity_outside_property_stacks';
    test('construction and appearance are one sentence', () {
      expect(
        phrases(screen, {'st_brick': 'true', 'actv_stack_appearance': 'original'}),
        ['Description: The chimney stack(s) are constructed of brick and some or all the stacks are original.'],
      );
      expect(
        phrases(screen, {'st_stone': 'true', 'actv_stack_appearance': 'rebuilt'}),
        ['Description: The chimney stack(s) are constructed of stone and some or all the stacks are rebuilt.'],
      );
      expect(
        phrases(screen, {'st_rendered_masonry': 'true', 'actv_stack_appearance': 'replaced'}),
        ['Description: The chimney stack(s) are constructed of rendered masonry and some or all the stacks are replaced.'],
      );
    });
    test('Other typed text goes in the list of the same sentence', () {
      final out = phrases(screen, {
        'st_brick': 'true',
        'st_other': 'true',
        'et_stack_other': 'slate',
        'actv_stack_appearance': 'original',
      });
      expect(out.first, 'Description: The chimney stack(s) are constructed of brick and slate and some or all the stacks are original.');
    });
    test('only one of the two chosen: its own sentence, as before', () {
      expect(phrases(screen, {'st_brick': 'true'}), ['Description: The chimney stack(s) are constructed of brick.']);
      expect(phrases(screen, {'actv_stack_appearance': 'original'}), ['Some or all the stacks are original.']);
    });
    test('switching the appearance sentence off in the portal leaves the construction sentence alone', () {
      final raw = jsonDecode(bankRaw) as Map<String, dynamic>;
      final t = raw['templates'] as Map<String, dynamic>;
      const key = 'VB.activity_outside_property_stacks.E1_STACK_APPEARANCE';
      t[key] = {...(t[key] as Map<String, dynamic>), 'text': ''};
      final off = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromJson(raw));
      expect(off.buildPhrases(screen, {'st_brick': 'true', 'actv_stack_appearance': 'original'}),
          ['Description: The chimney stack(s) are constructed of brick.']);
    });
  });

  group('S1 typos amended (client: "Amend")', () {
    test('no bank sentence keeps the old slips', () {
      final all = [for (final e in templates.entries) if ((e.value as Map)['retired'] != true) '${(e.value as Map)['text']}'];
      for (final slip in const [
        'roof covering appear in', 'roof appear in', 'non-standards for of', 'some lender may', 'metre readings',
        'Metre:', 'Gas metre:', 'lender or broker is recommended',
      ]) {
        expect(all.where((t) => t.contains(slip)), isEmpty, reason: slip);
      }
    });
    test('the amended sentences', () {
      expect(phrases('outside_property_about_roof_layout', {'actv_condition': 'Good'}),
          ['Condition: Where visible, the roof covering appears in good condition, consistent with its age and construction.']);
      expect(templates['VB.general_details.CONCRETE_ADVISORY']['text'],
          contains('some lenders may regard this as non-standard forms of construction'));
      expect(templates['VB.general_details.CONCRETE_ADVISORY']['text'], contains('lender or broker are recommended'));
    });
  });

  group('S1 Valuation and Completions: labels and order of the client samples', () {
    test('Valuation, Reinstatement cost, Higher Reinstatement cost', () {
      final out = phrases('valuation', {
        'et_purchase_price': '635000',
        'et_reinstatement_value': '635000',
        'cb_higher_reinstatement': 'true',
      });
      expect(out[0], startsWith('Valuation: Based on an analysis of recent comparable sales'));
      expect(out[1], startsWith('Reinstatement cost: £635,000 (Six Hundred and Thirty Five Thousand Pounds). The reinstatement cost of your home represents'));
      expect(out[1], endsWith('to reconstruct the building to its current form.'));
      expect(out[2], 'Higher Reinstatement cost: The reinstatement cost exceeds the purchase price; this is not unusual and does not indicate an error.');
    });
  });
}
