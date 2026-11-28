// Every "Other" box of the Valuation screens must reach the report: tick Other (or choose Other in a list), type words,
// and those words are printed in the sentence. Generated from the real tree, so a new Other box that the wording forgets
// fails here. Also: no sentence of the whole tree leaks a {TOKEN}.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

import '../../../phrase_audit/phrase_permutation_audit_test.dart' show buildPermutations;

const _typed = 'zzTypedWordszz';

void main() {
  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final engine = ValuationPhraseEngine.catalog(
    ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync()),
  );

  // Text boxes that are surveyor notes, shown/printed by the notes path rather than inside a sentence.
  const printedElsewhere = <String>{};

  // The sentence of some Other boxes only prints together with its main answer (a location needs the supply, the
  // worktops, the fuel...). These are the answers that go with them.
  const needs = <String, Map<String, String>>{
    'et_k_loc_other_text': {'cb_k_granite': 'true'},
    'et_dw_other_text': {'actv_damp_meter': 'Damp Found'},
    'et_ds_other_text': {'actv_damp_meter': 'Damp Found', 'cb_dw_other': 'true', 'et_dw_other_text': 'hall'},
    'et_gm_other_text': {'actv_gas_supply': 'Mains'},
    'et_ot_other_text': {'cb_ol_oil': 'true'},
    'et_ol_other_text': {'cb_ol_oil': 'true'},
    'et_sc_other_text': {'actv_water_supply': 'Mains'},
  };

  test('typing in an Other box prints those words, on every screen that has one', () {
    var checked = 0;
    final missing = <String>[];
    for (final s in tree.sections) {
      for (final node in s.nodes) {
        if (node.type != InspectionNodeType.screen) continue;
        for (final f in node.fields) {
          if (f.type != InspectionFieldType.text) continue;
          final on = f.conditionalOn ?? '';
          if (on.isEmpty) continue;
          final eq = on.split('|').first.split('=');
          final Map<String, String> answers;
          if (eq.length == 2 && eq[1] == 'Other') {
            answers = {eq[0]: 'Other', f.id: _typed};
          } else if (eq.length == 1 && f.id.contains('other')) {
            answers = {eq[0]: 'true', f.id: _typed};
          } else {
            continue;
          }
          if (printedElsewhere.contains(f.id)) continue;
          answers.addAll(needs[f.id] ?? const {});
          answers[f.id] = _typed;
          checked++;
          final out = engine.buildPhrases(node.id, answers).join(' ').toLowerCase();
          if (!out.contains(_typed.toLowerCase())) missing.add('${node.id} / ${f.id} (${on.split('|').first})');
        }
      }
    }
    expect(checked, greaterThan(40));
    expect(missing, isEmpty, reason: 'typed Other words that never reach the report:\n${missing.join('\n')}');
  });

  test('no sentence of any screen leaks a {TOKEN}, for the audit answer sets', () {
    final leaks = <String>[];
    for (final s in tree.sections) {
      for (final node in s.nodes) {
        if (node.type != InspectionNodeType.screen) continue;
        for (final a in buildPermutations(node.fields)) {
          for (final p in engine.buildPhrases(node.id, a)) {
            if (RegExp(r'\{[A-Za-z0-9_]+\}').hasMatch(p)) leaks.add('${node.id}: $p');
          }
        }
      }
    }
    expect(leaks.toSet(), isEmpty);
  });
}
