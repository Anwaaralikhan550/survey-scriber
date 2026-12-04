import 'dart:convert';
import 'dart:io';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';

void main() {
  final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>).map((k, v) => MapEntry(k, v.toString()));
  final engine = InspectionPhraseEngine(bank);
  test('print', () {
    final out = StringBuffer();
    for (final e in kNumberAgreement.entries) {
      final r = kVerbatimRules.firstWhere((x) => x.id == e.key);
      Map<String, String> base() {
        final a = <String, String>{};
        if (r.whenField != null) a[r.whenField!] = r.whenValue!;
        for (final t in r.tokens) {
          if (t.constant != null) continue;
          if (t.dropdown != null) { a[t.dropdown!] = t.dropdownOptions.first; }
          else if (t.text != null) { a[t.text!] = 'sample'; }
          else { a[t.options.keys.first] = 'true'; }
        }
        return a;
      }
      for (final n in [1, 2]) {
        final a = base();
        if (e.value.countField != null) {
          a[e.value.countField!] = n == 1 ? 'One' : 'Two';
        } else {
          final t = r.tokens.firstWhere((x) => x.token == e.value.countToken);
          a.removeWhere((k, _) => t.options.containsKey(k));
          for (final id in t.options.keys.take(n)) { a[id] = 'true'; }
        }
        final txt = engine.buildPhrases(r.screen, a).join(' | ');
        out.writeln('${e.key} [$n]: $txt');
      }
    }
    File('tmp/client-edits-2026-12-04b/plural_print.txt').writeAsStringSync(out.toString());
  });
}
