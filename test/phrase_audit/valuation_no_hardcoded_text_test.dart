// Gate for the Valuation bank migration: with an EMPTY bank the engine must not print any sentence of its own.
// Every word of a valuation sentence lives in the bank (so the portal can edit or switch it off); the engine only
// fills in what the surveyor ticked or typed. The only things that may still appear without a bank are the
// surveyor's own typed words, echoed back (the audit harness types "sample detail" and "5").
//
// Also: every `VB.` key the engine asks for exists in the bundled bank, and every `VB.` key of the bank is used.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart' show kVerbatimRules;
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_inspection_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

import 'phrase_permutation_audit_test.dart' show buildPermutations;

bool _typedEcho(String phrase) {
  final p = phrase.trim().toLowerCase().replaceAll(RegExp(r'[.\s]+$'), '');
  return p == 'sample detail' || p == '5';
}

void main() {
  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());

  test('an empty bank prints no sentence of its own, on any screen, for any answers', () {
    final engine = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromLegacyMap(const {}));
    final leaks = <String>[];
    for (final section in tree.sections) {
      for (final node in section.nodes) {
        if (node.type != InspectionNodeType.screen) continue;
        for (final answers in buildPermutations(node.fields)) {
          List<String> phrases;
          try {
            phrases = engine.buildPhrases(node.id, answers);
          } on Object catch (e) {
            leaks.add('${node.id}: ENGINE_ERROR $e');
            continue;
          }
          for (final p in phrases) {
            if (p.trim().isEmpty || _typedEcho(p)) continue;
            leaks.add('${node.id}: $p');
          }
        }
      }
    }
    final unique = leaks.toSet().toList()..sort();
    expect(unique, isEmpty, reason: '${unique.length} distinct sentences still come from code, e.g.\n${unique.take(25).join('\n')}');
  }, timeout: const Timeout(Duration(minutes: 10)));

  test('every VB key the engine uses is in the bundled bank, and every VB key in the bank is used', () {
    final src = [
      File('lib/features/property_valuation/domain/valuation_phrase_engine.dart').readAsStringSync(),
      File('lib/features/property_valuation/domain/valuation_verbatim_spec.dart').readAsStringSync(),
    ].join('\n');
    final catalog = ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync());
    final inBank = catalog.templates.keys.where((k) => k.startsWith('VB.')).toSet();

    // `_k('VB.screen.SUB', ...)` in the engine; a rule `ValuationRule('id', 'screen', 'SUB', ...)` in the spec.
    final used = <String>{
      for (final m in RegExp(r"_k\(\s*'(VB\.[A-Za-z0-9_.]+)'").allMatches(src)) m.group(1)!,
      for (final m in RegExp(r"ValuationRule\(\s*'[a-z0-9_]+',\s*'([a-z0-9_]+)',\s*'([A-Z0-9_]+)'").allMatches(src)) 'VB.${m.group(1)}.${m.group(2)}',
      // The Inspection rules of the imported screens: one key per rule, built by valuationRuleKey.
      for (final r in kVerbatimRules)
        if (kValuationInspectionScreens.contains(r.screen)) valuationRuleKey(r.screen, r.id),
    };
    // A key built from a variable, `_k('VB.$screenId.CONCERNS', ...)`, is used for every bank key that ends in that
    // SUB; its bank keys must all exist (checked below against the screens that use it).
    final dynamicSubs = <String>{
      for (final m in RegExp(r"'VB\.\$[A-Za-z0-9_]+\.([A-Z0-9_]+)'").allMatches(src)) m.group(1)!,
    };
    final dynamicUse = <String>{
      for (final m in RegExp(r"'(VB\.[A-Za-z0-9_.]+)'").allMatches(src)) m.group(1)!,
      for (final k in inBank)
        if (dynamicSubs.contains(k.split('.').last)) k,
    };
    final missing = used.where((k) => !inBank.contains(k)).toList()..sort();
    expect(missing, isEmpty, reason: 'the engine asks for keys the bank does not have');
    // Retired keys are kept, with their old text, for phones that still run an earlier engine; this engine does not ask for them.
    final unused = inBank.where((k) => !used.contains(k) && !dynamicUse.contains(k) && !catalog.templates[k]!.retired).toList()..sort();
    expect(unused, isEmpty, reason: 'bank keys nothing uses (dead wording the portal would show)');
  });
}
