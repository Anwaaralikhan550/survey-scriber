// Probe for the client's list of 7 Dec 2026 (not a pinned test): for each Valuation screen she named, every field and the
// sentence(s) it prints when it is the only answer. Writes tmp/client-edits-2026-12-07/probe_dec7.md.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  test('probe', () {
    final engine = ValuationPhraseEngine();
    final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
    final nodes = {for (final sec in tree.sections) for (final n in sec.nodes) n.id: n};
    final screens = const [
      'activity_outside_property_stacks',
      'outside_property_roof_covering',
      'activity_outside_property_main_walls',
      'activity_outside_property_windows_aboutwindow',
      'val_floor_ext',
      'activity_inside_property_limitation',
      'activity_inside_property_wap_walls',
      'activity_in_side_property_floors_about_floor',
      'activity_in_side_property_built_in_fittings',
      'activity_service_about_electricity',
      'activity_services_main_gas',
      'activity_services_water_main_water',
      'activity_services_heating_about_heating',
      'activity_services_water_heating_gas_heating',
      'activity_services_drainage',
    ];
    final out = StringBuffer();
    String clip(String s, int n) => s.length <= n ? s : '${s.substring(0, n)}...';
    for (final id in screens) {
      final n = nodes[id];
      if (n == null) {
        out.writeln('## $id  MISSING\n');
        continue;
      }
      out.writeln('## $id  "${n.title}"  (${n.fields.length} fields)\n');
      for (final f in n.fields) {
        final type = f.type.name;
        final cond = f.conditionalOn == null ? '' : ' | if ${f.conditionalOn}${f.conditionalMode == 'hide' ? '!=' : '='}${f.conditionalValue ?? ''}';
        if (type == 'label') {
          out.writeln('- **${f.id}** (label) "${f.label}"');
          continue;
        }
        if (type == 'dropdown' || type == 'segmentedButton' || (f.options != null && f.options!.isNotEmpty)) {
          out.writeln('- **${f.id}** ($type) "${f.label}"$cond');
          for (final o in f.options ?? const <String>[]) {
            final p = engine.buildPhrases(id, {f.id: o});
            out.writeln('    - [$o] -> ${p.isEmpty ? '(nothing)' : p.map((x) => clip(x, 170)).join(' // ')}');
          }
        } else {
          final v = type == 'checkbox' ? 'true' : 'sample';
          final p = engine.buildPhrases(id, {f.id: v});
          out.writeln('- **${f.id}** ($type) "${f.label}"$cond -> ${p.isEmpty ? '(nothing)' : p.map((x) => clip(x, 170)).join(' // ')}');
        }
      }
      out.writeln();
    }
    File('tmp/client-edits-2026-12-07/probe_dec7.md').writeAsStringSync(out.toString());
  });
}
