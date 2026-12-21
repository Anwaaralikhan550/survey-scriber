// Writes what the app prints for the client's 15 Dec 2026 lines, straight from the engines and the bundled banks, so the
// evidence document quotes the app and not a copy of it. Runs only with DEC15_EVIDENCE_OUT=<file.json>.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final out = Platform.environment['DEC15_EVIDENCE_OUT'];

  test('dump', () {
    final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v.toString()));
    final engine = InspectionPhraseEngine(bank);
    final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
    final withLabels = engine.withLabelsFrom(tree.sections);
    final nodes = {for (final s in tree.sections) for (final n in s.nodes) n.id: n};

    final rows = <Map<String, Object?>>[];
    void add(String id, String screen, Map<String, String> ticks, List<String> printed, {String? note}) =>
        rows.add({'id': id, 'screen': screen, 'ticks': ticks, 'printed': printed, if (note != null) 'note': note});

    const fittings = 'activity_in_side_property_built_in_fittings';
    const bath = 'activity_in_side_property_bathroom_fittings_extractor_fan';
    const wb = 'activity_in_side_property_wood_work_repair_infestation';
    const drainage = 'activity_services_drainage';
    const cond = 'activity_in_side_property_wap_repair_condensation';
    const risers = 'activity_in_side_property_wood_work_open_threads';
    const ceilings = 'inside_property_ceilings_about_ceilings';
    const walls = 'activity_inside_property_wap_walls';

    List<String> p(String s, Map<String, String> t) => engine.buildPhrases(s, t);
    add('kitchen_no_fan', fittings, {'actv_extractor': 'No Fan Installed'}, p(fittings, {'actv_extractor': 'No Fan Installed'}));
    add('kitchen_cond_none', fittings, {'actv_kitchen_condensation': 'No condensation noted'}, p(fittings, {'actv_kitchen_condensation': 'No condensation noted'}));
    add('kitchen_cond_yes', fittings, {'actv_kitchen_condensation': 'Condensation noted'}, p(fittings, {'actv_kitchen_condensation': 'Condensation noted'}));
    add('bath_no_fan', bath, {'actv_status': 'No Fan Installed'}, p(bath, {'actv_status': 'No Fan Installed'}));
    add('bath_cond_none', bath, {'actv_fan_condensation': 'No condensation noted'}, p(bath, {'actv_fan_condensation': 'No condensation noted'}));
    add('bath_cond_yes', bath, {'actv_fan_condensation': 'Condensation noted'}, p(bath, {'actv_fan_condensation': 'Condensation noted'}));
    add('open_risers', risers, {'cb_open_threads': 'true'}, p(risers, {'cb_open_threads': 'true'}),
        note: 'screen title "${nodes[risers]!.title}", field label "${nodes[risers]!.fields.first.label}", parent ${nodes[risers]!.parentId}');
    const wbTicks = {'f7s_minor': 'true', 'f7a_active': 'true', 'f7p_staircase': 'true'};
    add('wood_boring_no_location', wb, wbTicks, p(wb, wbTicks));
    add('wood_boring_with_location', wb, {...wbTicks, 'et_wb_location': 'loft'}, p(wb, {...wbTicks, 'et_wb_location': 'loft'}));
    add('svp_not_inspected', drainage, {'cb_dr_svp_not_inspected': 'true'}, p(drainage, {'cb_dr_svp_not_inspected': 'true'}));
    add('chamber_not_found', drainage, {'cb_dr_chamber_not_found': 'true'}, p(drainage, {'cb_dr_chamber_not_found': 'true'}));
    add('walls_no_condensation', cond, {'cb_f3c_no_condensation': 'true'}, p(cond, {'cb_f3c_no_condensation': 'true'}));

    const ceilTicks = {'f2m_plaster': 'true', 'f2m_plasterboard': 'true', 'f2f_painted': 'true', 'f2f_papered': 'true'};
    const wallTicks = {'f3m_solid_masonry': 'true', 'f3m_timber_stud_partitions': 'true', 'f3f_paint': 'true', 'f3f_plaster': 'true', 'f3f_tiling': 'true'};
    // the sentences as the client wrote them in the portal (live bank of 14 Dec 2026)
    final live = InspectionPhraseEngine({
      '{F_CEILINGS}::{F2_DESCRIPTION}': 'Description: The ceilings are formed of {CEILING_MATERIALS} with {CEILING_FINISHES} finishes.',
      '{F_WALLS_AND_PARTITIONS}::{F3_DESCRIPTION}': 'Description: The walls in the property are constructed of {WALL_CONSTRUCTION} walls with {WALL_FINISH} finishes.',
    });
    final liveLabels = live.withLabelsFrom(tree.sections);
    add('ceilings_before', ceilings, ceilTicks, live.buildPhrases(ceilings, ceilTicks), note: 'before this work (words fixed in the code)');
    add('ceilings_after', ceilings, ceilTicks, liveLabels.buildPhrases(ceilings, ceilTicks), note: 'now (words follow the labels typed in the portal)');
    add('walls_before', walls, wallTicks, live.buildPhrases(walls, wallTicks), note: 'before this work');
    add('walls_after', walls, wallTicks, liveLabels.buildPhrases(walls, wallTicks), note: 'now');
    // unused here but proves the labels engine is the same object type
    expect(withLabels, isNotNull);

    final fire = {
      for (final id in [
        'activity_in_side_property_fire_places_repair_blocked_fireplace',
        'activity_in_side_property_fire_places_repair_removed_cb',
        'activity_in_side_property_fire_places_repair_boiler_flue',
      ])
        id: {'title': nodes[id]!.title, 'parent': nodes[id]!.parentId},
    };

    // Valuation
    final v = ValuationPhraseEngine();
    const stacks = 'activity_outside_property_stacks';
    const vTicks = {'cb_Removed_pots': 'true', 'e1l_rm_front': 'true', 'e1l_rm_rear': 'true', 'e1l_rw_removed': 'true', 'e1l_rw_covered_over_with_roofing': 'true'};
    final valuation = {
      'removed_pots': {'ticks': vTicks, 'printed': v.buildPhrases(stacks, vTicks)},
      'notes': {
        'screen': 'activity_outside_property_rwg_about',
        'typed': 'gutter to the rear is being replaced',
        'printed': v.buildPhrases('activity_outside_property_rwg_about', {ValuationPhraseEngine.screenNotesField: 'gutter to the rear is being replaced'}),
      },
    };

    if (out != null && out.isNotEmpty) {
      File(out)
        ..parent.createSync(recursive: true)
        ..writeAsStringSync(const JsonEncoder.withIndent('  ').convert({'inspection': rows, 'fireplaces': fire, 'valuation': valuation}));
    }
  }, skip: out == null || out.isEmpty ? 'set DEC15_EVIDENCE_OUT to write the evidence file' : false);
}
