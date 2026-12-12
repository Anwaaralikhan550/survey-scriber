// The phrase portal flags the Home Survey sentences the app never prints (client, 11 Dec 2026: "some updates appear to record, and
// the report still generated the old text"; 97 of her 437 edits were on such sentences). It reads
// tool/phrase_portal/public/assets/trees/unused_keys.json, generated here.
// To regenerate: UPDATE_OPTION_RULES=1 flutter test test/tool/unused_bank_keys_test.dart
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';

import '../phrase_audit/phrase_permutation_audit_test.dart' show buildPermutations;

const _file = 'tool/phrase_portal/public/assets/trees/unused_keys.json';

/// Bank keys ("{MASTER}::{SUB}") no screen of the form can make the engine print, and that no code of the app asks for by name.
/// Master templates (keys without "::") only give the paragraph structure and are not listed.
List<String>? _memo;
List<String> _unusedKeys() => _memo ??= _computeUnusedKeys();

List<String> _computeUnusedKeys() {
  final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, v.toString()));
  final keys = bank.keys.toList();
  final marked = {for (var i = 0; i < keys.length; i++) keys[i]: '${bank[keys[i]]} ZQ${i}ZQ'};
  final engine = InspectionPhraseEngine(marked);
  final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
  final marker = RegExp(r'ZQ(\d+)ZQ');
  final reached = <int>{};
  for (final section in tree.sections) {
    for (final node in section.nodes) {
      if (node.type != InspectionNodeType.screen) continue;
      for (final answers in buildPermutations(node.fields)) {
        List<String> phrases;
        try {
          phrases = engine.buildPhrases(node.id, answers);
        } catch (_) {
          continue;
        }
        for (final p in phrases) {
          for (final m in marker.allMatches(p)) {
            reached.add(int.parse(m.group(1)!));
          }
        }
      }
    }
  }
  final source = StringBuffer();
  for (final file in Directory('lib').listSync(recursive: true).whereType<File>()) {
    if (file.path.endsWith('.dart')) source.writeln(file.readAsStringSync());
  }
  final code = source.toString();
  return [
    for (var i = 0; i < keys.length; i++)
      if (keys[i].contains('::') && !reached.contains(i) && !code.contains(keys[i]) && !code.contains(keys[i].split('::').last)) keys[i],
  ]..sort();
}

void main() {
  test('the portal knows which Home Survey sentences the app never prints', () {
    final current = const JsonEncoder.withIndent(' ').convert({'keys': _unusedKeys()});
    final file = File(_file);
    if (Platform.environment['UPDATE_OPTION_RULES'] == '1') file.writeAsStringSync('$current\n');
    expect(file.readAsStringSync().trim().replaceAll('\r\n', '\n'), current);
  });

  test('the sentences of the 11 Dec 2026 list are all reachable', () {
    final unused = _unusedKeys().toSet();
    for (final key in [
      '{D_LOCATION}::{A4_LENV_NONE}',
      '{D_CONSTRUCTION}::{A3_NO_OTHER_SERVICES}',
      '{F_WALLS_AND_PARTITIONS}::{F3_ALTERATION_LOCATION}',
      '{G_WATER_HEATING}::{G5_HOT_WATER_AVAILABLE}',
      '{RISK_TO_BUILDING}::{J1_NO_MOVEMENT}',
      '{RISK_TO_GROUNDS}::{J2_FLOODING}',
      '{RISK_TO_PEOPLE}::{J3_CLADDING}',
    ]) {
      expect(unused, isNot(contains(key)), reason: key);
    }
  });
}
