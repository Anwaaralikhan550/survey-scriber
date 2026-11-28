// Valuation sentences must not change by accident while the engine moves to bank-driven templates.
// tmp/valuation-bank-migration/baseline.json.gz holds, for every valuation screen, a fixed list of answer sets
// (every option alone, every tick pair, option x tick, seeded random mixes, old-answer values) and the exact
// sentences the engine printed for each. This test replays them and fails on any difference.
//
//   flutter test test/phrase_audit/valuation_golden_test.dart                    compare
//   GOLDEN_DIFF_OUT=<file> writes every differing case as JSON (for review)
//   GOLDEN_UPDATE=1 flutter test test/phrase_audit/valuation_golden_test.dart    rewrite the baseline (only for a
//                                                                                deliberate wording change, reviewed)
import 'dart:convert';
import 'dart:io';
import 'dart:math';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

import 'phrase_permutation_audit_test.dart' show buildPermutations;

const _baselinePath = 'tmp/valuation-bank-migration/baseline.json.gz';
const _enginePath = 'lib/features/property_valuation/domain/valuation_phrase_engine.dart';

/// Differences from the pre-migration baseline that were reviewed and accepted. Anything else fails.
///  - 28 Nov 2026 (finding F1): the old engine swapped a sentence for a bank entry that matched ignoring capitals, so it
///    printed "Help to buy"; the client's own option name is "Help to Buy" and the bank no longer rewrites wording.
const _acceptedRewrites = <String, String>{
  'The purpose of this valuation is for Help to buy.': 'The purpose of this valuation is for Help to Buy.',
};

ValuationPhraseEngine _engine() => ValuationPhraseEngine.catalog(
      ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync()),
    );

InspectionTreePayload _tree() =>
    InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());

String _key(Map<String, String> a) => jsonEncode(Map.fromEntries(a.entries.toList()..sort((x, y) => x.key.compareTo(y.key))));

/// Answer sets for one screen. Deterministic: same tree and same engine source always give the same list.
List<Map<String, String>> _cases(InspectionNodeDefinition node, Set<String> legacyIds, Set<String> legacyValues) {
  final seen = <String>{};
  final out = <Map<String, String>>[];
  void add(Map<String, String> a) {
    if (seen.add(_key(a))) out.add(Map.of(a));
  }

  final data = node.fields.where((f) => f.type != InspectionFieldType.label).toList();
  for (final p in buildPermutations(node.fields)) {
    add(p);
  }
  final ticks = data.where((f) => f.type == InspectionFieldType.checkbox).map((f) => f.id).toList();
  final drops = data.where((f) => f.type == InspectionFieldType.dropdown).toList();
  final texts = data.where((f) => f.type == InspectionFieldType.text || f.type == InspectionFieldType.number).toList();

  // every tick pair
  for (var i = 0; i < ticks.length; i++) {
    for (var j = i + 1; j < ticks.length; j++) {
      add({ticks[i]: 'true', ticks[j]: 'true'});
    }
  }
  // every tick triple of the first 12 ticks (joins of three: "a, b and c")
  final head = ticks.take(12).toList();
  for (var i = 0; i < head.length; i++) {
    for (var j = i + 1; j < head.length; j++) {
      for (var k = j + 1; k < head.length; k++) {
        add({head[i]: 'true', head[j]: 'true', head[k]: 'true'});
      }
    }
  }
  // every dropdown option with each tick, and with each text field
  for (final d in drops) {
    for (final o in d.options ?? const <String>[]) {
      for (final t in ticks) {
        add({d.id: o, t: 'true'});
      }
      for (final t in texts) {
        add({d.id: o, t.id: t.id == 'et_thickness' ? '5' : 'sample detail'});
      }
    }
  }
  // every text field with each tick
  for (final t in texts) {
    for (final k in ticks) {
      add({t.id: t.id == 'et_thickness' ? '5' : 'sample detail', k: 'true'});
    }
  }
  // two dropdowns together (first option of one with every option of another)
  for (final a in drops) {
    for (final b in drops) {
      if (a.id == b.id) continue;
      final ao = a.options ?? const <String>[];
      final bo = b.options ?? const <String>[];
      if (ao.isEmpty) continue;
      for (final o in bo) {
        add({a.id: ao.first, b.id: o});
      }
    }
  }
  // seeded random mixes
  final rnd = Random(node.id.hashCode ^ 0x5EED);
  for (var n = 0; n < 250 && data.isNotEmpty; n++) {
    final a = <String, String>{};
    for (final f in data) {
      if (rnd.nextInt(3) != 0) continue;
      switch (f.type) {
        case InspectionFieldType.checkbox:
          a[f.id] = 'true';
        case InspectionFieldType.dropdown:
          final o = f.options ?? const <String>[];
          if (o.isNotEmpty) a[f.id] = o[rnd.nextInt(o.length)];
        case InspectionFieldType.text:
          a[f.id] = f.id == 'et_thickness' ? '5' : 'sample detail';
        case InspectionFieldType.number:
          a[f.id] = '5';
        case InspectionFieldType.label:
          break;
      }
    }
    add(a);
  }
  // answers saved by older builds: tick ids and option values the tree no longer has
  for (final id in legacyIds) {
    add({id: 'true'});
    for (final t in ticks.take(3)) {
      add({id: 'true', t: 'true'});
    }
    for (final d in drops) {
      final o = d.options ?? const <String>[];
      if (o.isNotEmpty) add({id: 'true', d.id: o.first});
    }
  }
  for (final d in drops) {
    for (final v in legacyValues) {
      add({d.id: v});
      for (final t in ticks.take(2)) {
        add({d.id: v, t: 'true'});
      }
      for (final t in texts.take(2)) {
        add({d.id: v, t.id: 'sample detail'});
      }
    }
  }
  return out;
}

void main() {
  test('valuation engine output is identical to the baseline', () {
    final engine = _engine();
    final file = File(_baselinePath);
    final update = Platform.environment['GOLDEN_UPDATE'] == '1';

    if (update) {
      final tree = _tree();
      final treeIds = {for (final s in tree.sections) for (final n in s.nodes) for (final f in n.fields) f.id};
      final src = File(_enginePath).readAsStringSync();
      final legacyIds = {
        for (final m in RegExp(r"'((?:cb|et|actv)_[a-z0-9_]+)'").allMatches(src)) m.group(1)!,
      }..removeWhere(treeIds.contains);
      final legacyValues = {
        for (final m in RegExp(r"(?:==|!=|case) '([^'\n]{1,40})'").allMatches(src)) m.group(1)!,
        for (final m in RegExp(r"\{'([^'\n]{1,40})'(?:, '([^'\n]{1,40})')*\}").allMatches(src))
          for (final g in m.groups([1, 2])) if (g != null) g,
      }..removeWhere((v) => v.startsWith('cb_') || v.startsWith('et_') || v.startsWith('actv_') || v == 'true');
      final all = <String, dynamic>{};
      var total = 0;
      for (final s in tree.sections) {
        for (final n in s.nodes) {
          if (n.type != InspectionNodeType.screen) continue;
          final rows = <dynamic>[];
          for (final a in _cases(n, legacyIds, legacyValues)) {
            List<String> phrases;
            try {
              phrases = engine.buildPhrases(n.id, a);
            } catch (e) {
              phrases = ['ENGINE_ERROR: $e'];
            }
            rows.add([a, phrases]);
          }
          total += rows.length;
          all[n.id] = rows;
        }
      }
      file.parent.createSync(recursive: true);
      file.writeAsBytesSync(gzip.encode(utf8.encode(jsonEncode(all))));
      // ignore: avoid_print
      print('baseline written: ${all.length} screens, $total cases, ${file.lengthSync()} bytes');
      return;
    }

    expect(file.existsSync(), isTrue, reason: 'baseline missing: run with GOLDEN_UPDATE=1 once on the old engine');
    final baseline = jsonDecode(utf8.decode(gzip.decode(file.readAsBytesSync()))) as Map<String, dynamic>;
    final diffs = <String>[];
    final changes = <Map<String, dynamic>>[];
    var checked = 0;
    for (final entry in baseline.entries) {
      for (final row in entry.value as List) {
        final answers = (row[0] as Map).map((k, v) => MapEntry('$k', '$v'));
        final expected = (row[1] as List).map((e) => _acceptedRewrites['$e'] ?? '$e').toList();
        List<String> got;
        try {
          got = engine.buildPhrases(entry.key, answers);
        } catch (e) {
          got = ['ENGINE_ERROR: $e'];
        }
        checked++;
        if (jsonEncode(got) != jsonEncode(expected)) {
          diffs.add('${entry.key} ${_key(answers)}\n  was: ${jsonEncode(expected)}\n  now: ${jsonEncode(got)}');
          changes.add({'screen': entry.key, 'answers': answers, 'was': expected, 'now': got});
        }
      }
    }
    final diffOut = Platform.environment['GOLDEN_DIFF_OUT'];
    if (diffOut != null) File(diffOut).writeAsStringSync(jsonEncode(changes));
    // ignore: avoid_print
    print('golden: $checked cases checked, ${diffs.length} differ');
    expect(diffs, isEmpty, reason: '${diffs.length} of $checked cases changed; first ones:\n${diffs.take(12).join('\n')}');
  }, timeout: const Timeout(Duration(minutes: 15)));
}
