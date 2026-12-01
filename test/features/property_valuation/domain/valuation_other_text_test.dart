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

  // 30 Nov 2026: Other boxes of the screens imported from Inspection whose rule the client's file has no sentence for
  // (pots, wall/floor finishes, movement places, heat emitters, drains, sink rooms...). Those rules print nothing by
  // design, so their typed words do not reach the report.
  const clientFileSilent = <String>{
    'et_pot_other', 'et_other_133', 'wf_other_text', 'e4m_l_other_text', 'e4m_c_other_text', 'e4m_r_other_text',
    'f0r_other_text', 'et_other_427', 'et_other_882', 'f6sr_other_text', 'f6sm_other_text', 'f6ap_other_text',
    'g4e_other_text', 'g4r_other_text', 'g6cf_other_text', 'g6sl_other_text', 'g6sm_other_text', 'g6sv_other_text',
  };

  // The sentence of some Other boxes only prints together with its main answer (a location needs the supply, the
  // worktops, the fuel...). These are the answers that go with them.
  const needs = <String, Map<String, String>>{
    'et_dw_other_text': {'actv_damp_meter': 'Damp Found'},
    'et_ds_other_text': {'actv_damp_meter': 'Damp Found', 'cb_dw_other': 'true', 'et_dw_other_text': 'hall'},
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
          if (printedElsewhere.contains(f.id) || clientFileSilent.contains(f.id)) continue;
          answers.addAll(needs[f.id] ?? const {});
          answers[f.id] = _typed;
          checked++;
          String printed(Map<String, String> a) => engine.buildPhrases(node.id, a).join(' ').toLowerCase();
          var out = printed(answers);
          // Some sentences only print together with their main tick (the boiler type needs the Boiler tick): try again
          // with every tick of the screen on.
          if (!out.contains(_typed.toLowerCase())) {
            out = printed({
              for (final g in node.fields)
                if (g.type == InspectionFieldType.checkbox) g.id: 'true',
              ...answers,
            });
          }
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
