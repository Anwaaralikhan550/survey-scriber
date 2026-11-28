// Valuation bank-driven sentences (28 Nov 2026): one bank sentence with the ticked options filled in.
// A missing, empty or whitespace-only bank text switches a sentence off, and a switched-off sentence never leaves a
// double space, a stray mark or a blank line in the report.
import 'dart:convert';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/option_labels.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_verbatim.dart';

const _roof = ValuationRule('roof', 'val_x', 'COVER', [
  ValuationToken(
    '{LIST}',
    options: {'cb_clay': 'clay tiles', 'cb_slate': 'natural slate', 'cb_felt': 'mineral felt'},
    otherCheckbox: 'cb_other',
    otherText: 'et_other',
  ),
]);

String? _render(
  ValuationRule rule,
  Map<String, String?> bank,
  Map<String, String> answers, {
  Map<String, String> values = const {},
}) =>
    renderValuationRule(
      rule: rule,
      bankText: (k) => bank[k],
      answers: answers,
      say: OptionLabels.say,
      values: values,
    );

void main() {
  fillTemplateTests();
  group('tokens', () {
    test('ticks are joined "a, b and c" in the order of the rule, not the order ticked', () {
      const bank = {'VB.val_x.COVER': 'The roof covering is formed in {LIST}.'};
      expect(_render(_roof, bank, {'cb_felt': 'true', 'cb_clay': 'true', 'cb_slate': 'true'}),
          'The roof covering is formed in clay tiles, natural slate and mineral felt.');
      expect(_render(_roof, bank, {'cb_slate': 'true'}), 'The roof covering is formed in natural slate.');
    });

    test('Other prints the typed words in lower case, and nothing when nothing is typed', () {
      const bank = {'VB.val_x.COVER': 'The roof covering is formed in {LIST}.'};
      expect(_render(_roof, bank, {'cb_clay': 'true', 'cb_other': 'true', 'et_other': 'Copper Sheet'}),
          'The roof covering is formed in clay tiles and copper sheet.');
      expect(_render(_roof, bank, {'cb_other': 'true'}), isNull);
    });

    test('nothing answered: the sentence is not printed', () {
      const bank = {'VB.val_x.COVER': 'The roof covering is formed in {LIST}.'};
      expect(_render(_roof, bank, {}), isNull);
      expect(_render(_roof, bank, {'cb_clay': 'false'}), isNull);
    });

    test('a dropdown prints what the surveyor sees; Other prints the typed words', () {
      const rule = ValuationRule('w', 'val_x', 'WEATHER', [ValuationToken('{W}', dropdown: 'actv_w', lower: true)]);
      const bank = {'VB.val_x.WEATHER': 'The weather was {W}.'};
      expect(_render(rule, bank, {'actv_w': 'Dry'}), 'The weather was dry.');
      expect(_render(rule, bank, {'actv_w': 'Other', 'actv_w_other_text': 'Foggy'}), 'The weather was foggy.');
      expect(_render(rule, bank, {'actv_w': 'Other'}), isNull);
      expect(_render(rule, bank, {}), isNull);
    });

    test('typed text, fallback, capital letter, fixed word and engine value', () {
      const rule = ValuationRule('t', 'val_x', 'MIX', [
        ValuationToken('{TXT}', text: 'et_t', fallback: 'not stated'),
        ValuationToken('{FIXED}', constant: 'flat roof', cap: true),
        ValuationToken('{PRICE}', computed: true),
      ]);
      const bank = {'VB.val_x.MIX': '{FIXED}: {TXT} - {PRICE}.'};
      expect(_render(rule, bank, {'et_t': ' slate '}, values: {'{PRICE}': '£100'}), 'Flat roof: slate - £100.');
      expect(_render(rule, bank, {}, values: {'{PRICE}': '£100'}), 'Flat roof: not stated - £100.');
      expect(_render(rule, bank, {'et_t': 'slate'}), isNull, reason: 'a computed value that is missing');
    });

    test('an optional token is removed without leaving a gap or a stray mark', () {
      const rule = ValuationRule('o', 'val_x', 'OPT', [
        ValuationToken('{LIST}', options: {'cb_clay': 'clay tiles'}),
        ValuationToken('{PLACE}', text: 'et_place', optional: true),
      ]);
      const bank = {'VB.val_x.OPT': 'It is formed in {LIST} {PLACE}.'};
      expect(_render(rule, bank, {'cb_clay': 'true'}), 'It is formed in clay tiles.');
      expect(_render(rule, bank, {'cb_clay': 'true', 'et_place': 'at the rear'}), 'It is formed in clay tiles at the rear.');
    });

    test('{IS_ARE} follows the number of ticks', () {
      const rule = ValuationRule('i', 'val_x', 'ISARE', [
        ValuationToken('{LIST}', options: {'cb_clay': 'clay tiles', 'cb_slate': 'natural slate'}),
      ], isAre: true);
      const bank = {'VB.val_x.ISARE': 'The {LIST} {IS_ARE} sound.'};
      expect(_render(rule, bank, {'cb_clay': 'true'}), 'The clay tiles is sound.');
      expect(_render(rule, bank, {'cb_clay': 'true', 'cb_slate': 'true'}), 'The clay tiles and natural slate are sound.');
    });
  });

  group('switched off', () {
    const answers = {'cb_clay': 'true'};
    test('missing key, empty text and whitespace-only text print nothing', () {
      expect(_render(_roof, {}, answers), isNull);
      expect(_render(_roof, {'VB.val_x.COVER': ''}, answers), isNull);
      expect(_render(_roof, {'VB.val_x.COVER': '   '}, answers), isNull);
      expect(_render(_roof, {'VB.val_x.COVER': ' \n\t  '}, answers), isNull);
    });

    test('a token the code does not know (a slip in the portal) never reaches the report', () {
      expect(_render(_roof, {'VB.val_x.COVER': 'Formed in {LISTT}.'}, answers), isNull);
      expect(_render(_roof, {'VB.val_x.COVER': 'Formed in {LIST} {EXTRA}.'}, answers), isNull);
    });

    test('a three-sentence block with the middle sentence cleared joins with single spaces and no gap', () {
      final s1 = joinSentences(['The roof is good.', 'No repair is needed.', 'Maintain it.']);
      expect(s1, 'The roof is good. No repair is needed. Maintain it.');
      for (final cleared in [null, '', '   ', '\n', ' ']) {
        final s = joinSentences(['The roof is good.', cleared, 'Maintain it.']);
        expect(s, 'The roof is good. Maintain it.');
        expect(s.contains('  '), isFalse);
        expect(s.contains('\n'), isFalse);
      }
      expect(joinSentences([null, '', '  ']), '');
      expect(joinSentences(['  The roof is good.  ', ' ', ' Maintain it. ']), 'The roof is good. Maintain it.');
    });

    test('text with spaces before a mark, tabs, line breaks and <br> is tidied', () {
      const bank = {'VB.val_x.COVER': 'Formed in\n {LIST} .  Next\tsentence ,<br>here.  '};
      expect(_render(_roof, bank, {'cb_clay': 'true'}), 'Formed in clay tiles. Next sentence, here.');
    });
  });

  group('bank file shape (older phones read the same JSON)', () {
    test('retired and empty entries parse; the text reaches the engine as empty and retired as a flag', () {
      final catalog = ValuationPhraseCatalog.fromRawJson(jsonEncode({
        'meta': {'schemaVersion': 1, 'bankVersion': 'x', 'reviewStatus': 'approved'},
        'templates': {
          'VB.val_x.COVER': {'screenId': 'val_x', 'text': 'Formed in {LIST}.', 'allowedTokens': ['{LIST}']},
          'VB.val_x.OFF': {'screenId': 'val_x', 'text': ''},
          'VAL_DRAFT_0001': {'screenId': '*', 'text': 'An old whole sentence.', 'retired': true},
        },
      }));
      expect(catalog.textOf('VB.val_x.COVER'), 'Formed in {LIST}.');
      expect(catalog.textOf('VB.val_x.OFF'), '');
      expect(catalog.textOf('VB.val_x.MISSING'), isNull);
      expect(catalog.templates['VAL_DRAFT_0001']!.retired, isTrue);
      expect(catalog.templates['VB.val_x.COVER']!.retired, isFalse);
    });
  });
}

void fillTemplateTests() {
  group('fillValuationTemplate', () {
    test('fills tokens, tidies, and drops the sentence when a value is empty', () {
      expect(fillValuationTemplate('The roof is formed in {LIST}.', {'{LIST}': 'clay tiles'}), 'The roof is formed in clay tiles.');
      expect(fillValuationTemplate('The roof is formed in {LIST}.', {'{LIST}': ''}), isNull);
      expect(fillValuationTemplate('The roof is formed in {LIST}.', {'{LIST}': '  '}), isNull);
    });
    test('optional token removed without a gap; missing, blank and unknown-token text print nothing', () {
      expect(fillValuationTemplate('The {WHERE} worktops comprise {WHAT}.', {'{WHERE}': '', '{WHAT}': 'granite'}, optional: {'{WHERE}'}),
          'The worktops comprise granite.');
      expect(fillValuationTemplate(null, {}), isNull);
      expect(fillValuationTemplate('  ', {}), isNull);
      expect(fillValuationTemplate('Fixed sentence.', {}), 'Fixed sentence.');
      expect(fillValuationTemplate('Fixed {NOPE}.', {}), isNull);
    });
  });
}
