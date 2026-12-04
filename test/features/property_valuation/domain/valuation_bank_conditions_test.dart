// Valuation condition wording now lives in the bank (VB.condition.*): one key per sentence, so the admin portal can
// edit or switch off any one of them. The words are the ones the engine always printed.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

ValuationPhraseEngine _engine([Map<String, String?> bank = const {}]) {
  final raw = jsonDecode(File('assets/property_valuation/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>;
  final templates = raw['templates'] as Map<String, dynamic>;
  bank.forEach((k, v) {
    if (v == null) {
      templates.remove(k);
    } else {
      templates[k] = {'screenId': 'condition', 'text': v};
    }
  });
  return ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromJson(raw));
}

const _noRepair = 'No immediate repair work is considered necessary at this stage.';
const _maintGood = 'Ongoing routine maintenance should be undertaken to preserve the current condition and prevent deterioration.';
const _maintNormal = 'Ongoing routine maintenance should be carried out in the normal way to preserve the current condition.';

List<String> _kitchen(ValuationPhraseEngine e, String rating) =>
    e.buildPhrases('val_kitchen', {'actv_condition_kitchen': rating});

void main() {
  group('the seven condition wordings, singular and plural', () {
    final e = _engine();
    test('good', () {
      expect(_kitchen(e, 'Good'), [
        'The kitchen is considered good, commensurate with the age and type of construction. $_noRepair $_maintGood',
      ]);
    });
    test('reasonable', () {
      expect(_kitchen(e, 'Reasonable'), [
        'The kitchen is considered reasonable for a property of this age and type of construction. $_noRepair $_maintNormal',
      ]);
    });
    test('poor and unsatisfactory print the same two sentences', () {
      const poor = 'The kitchen is considered unsatisfactory and remedial work is necessary. '
          'It is recommended that a suitably qualified specialist be instructed to carry out a detailed investigation '
          'and to advise on the scope and cost of the necessary remedial works.';
      expect(_kitchen(e, 'Poor').first, poor);
      expect(_kitchen(e, 'Unsatisfactory').first, poor);
    });
    test('fair and very poor are one sentence each', () {
      expect(_kitchen(e, 'Fair').first, 'The kitchen has been assessed as fair.');
      expect(_kitchen(e, 'Very poor').first, 'The kitchen has been assessed as very poor.');
    });
    test('older ratings 1, 2 and 3 and any other word', () {
      expect(_kitchen(e, '1').first, 'The kitchen has been assessed as Condition Rating 1. $_noRepair $_maintGood');
      expect(_kitchen(e, '2').first,
          'The kitchen has been assessed as Condition Rating 2. Defects requiring repair or replacement have been identified, '
          'but these are not considered to be serious or urgent at the present time. '
          'Budget provision should be made for the recommended works.');
      expect(_kitchen(e, '3').first,
          'The kitchen has been assessed as Condition Rating 3. Serious defects have been identified that require urgent attention '
          'and may pose a risk to the safety or structural integrity of the property. '
          'Immediate further investigation by a suitably qualified specialist is strongly recommended.');
      expect(_kitchen(e, 'Satisfactory').first,
          'The kitchen is considered satisfactory, commensurate with the age and type of construction. $_noRepair $_maintGood');
      expect(_kitchen(e, 'Tidy').first, 'The kitchen has been assessed as Tidy.');
    });
    test('a plural part of the house reads "are" and "have"', () {
      final good = e.buildPhrases('val_floor_ext', {'actv_condition_floor_ext': 'Good'});
      expect(good.first, startsWith('The floors are considered good, commensurate'));
      final fair = e.buildPhrases('val_floor_ext', {'actv_condition_floor_ext': 'Fair'});
      expect(fair.first, 'The floors have been assessed as fair.');
    });
    test('the overall condition of the property uses the same sentences', () {
      final out = e.buildPhrases('overall_condition', {'actv_overall_condition': 'Good'});
      expect(out.join(' '), contains('considered good, commensurate with the age and type of construction. $_noRepair'));
    });
  });

  group('every screen with a condition list', () {
    final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
    final e = _engine();
    final withBank = <(String, String)>[
      for (final s in tree.sections)
        for (final n in s.nodes)
          for (final f in n.fields)
            if (f.type == InspectionFieldType.dropdown && f.id.startsWith('actv_condition')) (n.id, f.id),
    ];
    test('there are many (3 Dec 2026: six screens left the form)', () => expect(withBank.length, greaterThanOrEqualTo(10)));
    test('Good prints "considered good" and Poor prints "unsatisfactory and remedial work" on each', () {
      for (final (screen, field) in withBank) {
        // External decorations has its own client sentence ("Where visible, the walls appear in ..."), moved to the bank
        // with the list sentences (M4).
        if (screen == 'val_decorations_ext') continue;
        // 30 Nov 2026: screens imported from Inspection print the client's own "Condition: Where visible, ..." sentence
        // (checked in the generated inspection screens test); the bank list sentences belong to the Valuation screens.
        if (!screen.startsWith('val_')) continue;
        final good = e.buildPhrases(screen, {field: 'Good'}).join(' ');
        expect(good, contains('considered good, commensurate with the age and type of construction. $_noRepair $_maintGood'),
            reason: '$screen / $field');
        final poor = e.buildPhrases(screen, {field: 'Poor'}).join(' ');
        expect(poor, contains('unsatisfactory and remedial work is necessary. It is recommended that a suitably qualified'),
            reason: '$screen / $field');
      }
    });
  });

  group('switching a sentence off in the portal', () {
    test('clearing the middle sentence leaves the first and last, one space apart', () {
      final e = _engine({'VB.condition.GOOD_2': ''});
      final out = _kitchen(e, 'Good');
      expect(out, ['The kitchen is considered good, commensurate with the age and type of construction. $_maintGood']);
      expect(out.single.contains('  '), isFalse);
    });
    test('whitespace-only counts as cleared, in any of the three places', () {
      for (final blank in ['GOOD_1', 'GOOD_2', 'GOOD_3']) {
        final out = _kitchen(_engine({'VB.condition.$blank': ' \n\t '}), 'Good').single;
        expect(out.contains('  '), isFalse, reason: blank);
        expect(out.contains('\n'), isFalse, reason: blank);
        expect(out.trim(), out, reason: blank);
        expect(RegExp(r'\.\.|\. \.').hasMatch(out), isFalse, reason: blank);
      }
    });
    test('clearing all three removes the paragraph, and the notes of the screen still print', () {
      final e = _engine({'VB.condition.GOOD_1': '', 'VB.condition.GOOD_2': '', 'VB.condition.GOOD_3': ''});
      expect(_kitchen(e, 'Good'), isEmpty);
    });
    test('editing one sentence changes only that sentence', () {
      final e = _engine({'VB.condition.REASONABLE_2': 'No repairs are needed now.'});
      expect(_kitchen(e, 'Reasonable').single, contains('construction. No repairs are needed now. Ongoing routine'));
      expect(_kitchen(e, 'Good').single, contains(_noRepair));
    });
    test('a bank without the condition keys prints no condition paragraph (the text is not in the code)', () {
      final keys = [
        for (final r in ['GOOD', 'SATISFACTORY', 'REASONABLE'])
          for (final n in [1, 2, 3]) 'VB.condition.${r}_$n',
      ];
      final e = _engine({for (final k in keys) k: null});
      expect(_kitchen(e, 'Good'), isEmpty);
      expect(_kitchen(e, 'Reasonable'), isEmpty);
    });
    test('an unknown token typed into a sentence drops that sentence, never prints the braces', () {
      final e = _engine({'VB.condition.GOOD_2': 'No work is needed on {THING}.'});
      final out = _kitchen(e, 'Good').single;
      expect(out.contains('{'), isFalse);
      expect(out, 'The kitchen is considered good, commensurate with the age and type of construction. $_maintGood');
    });
  });
}
