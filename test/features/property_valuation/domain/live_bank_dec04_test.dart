// The valuation bank the live server serves after the 7 Dec 2026 publish (v34, tmp/client-edits-2026-12-07/live_bank_v34.json: saved when it is published)
// drives the engine for the merged screens exactly as the bundled bank does, and a portal edit of one of its sentences
// reaches the merged screen. Skipped when the dump is not there.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final live = File('tmp/client-edits-2026-12-07/live_bank_v34.json');
  if (!live.existsSync()) {
    test('live bank dump missing', () {}, skip: 'no dump');
    return;
  }
  final liveRaw = live.readAsStringSync();
  final bundledRaw = File('assets/property_valuation/phrase_texts.json').readAsStringSync();
  final liveEngine = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromRawJson(liveRaw));
  final bundled = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromRawJson(bundledRaw));

  final cases = <String, List<Map<String, String>>>{
    kValuationWallsScreen: [
      {'actv_wall_type': 'Solid brick', 'actv_condition': 'Good'},
      {'actv_wall_type': 'Cavity brick', 'e4c_timber_cladding': 'true', 'cb_wall_tie_corrosion': 'true'},
      {'actv_wall_type': 'Timber frame'},
      {'actv_wall_type': 'Precast concrete panels', 'actv_condition': 'Fair'},
      {'actv_wall_type': 'Other', 'actv_wall_type_other_text': 'Glass curtain'},
      {'actv_wall_type': 'Cavity blockwork'},
      {'actv_status': 'Damp found', 'e4d_cause_roof_leak': 'true', 'mv_normal_defects': 'true'},
    ],
    kValuationRoofScreen: [
      {'actv_roof_type': 'Pitched', 'cb_main_building': 'true', 'cb_natural': 'true', 'actv_condition': 'Good'},
      {'actv_roof_type': 'Mansard', 'cb_main_building': 'true', 'cb_concrete': 'true'},
      {'actv_roof_type': 'Other', 'actv_roof_type_other_text': 'Dutch gable', 'cb_main_building': 'true', 'cb_natural': 'true', 'actv_condition': 'Fair'},
      {'cb_mineral_felt': 'true', 'actv_condition_flat': 'Poor', 'cb_old_roof_covering_flat': 'true'},
      {'cb_lead_fl': 'true', 'actv_condition_flashings': 'Good'},
    ],
    'val_floor_ext': [
      {'cb_f_concrete': 'true', 'actv_condition_floor_ext': 'Fair', 'cb_felt_dpc': 'true', 'actv_sub_floor_vents': 'Adequate'},
    ],
    'activity_outside_property_stacks': [
      {'st_brick': 'true', 'actv_stack_appearance': 'original', 'android_material_design_spinner3': 'Good'},
    ],
    'activity_inside_property_about_roof_structure': [
      {'f1d_traditional_cut_timber': 'true', 'f1r_wet_rot': 'true'},
    ],
    'activity_inside_property_wap_walls': [
      {'f3m_solid_masonry': 'true', 'cb_paint_di': 'true', 'actv_condition_dec_int': 'Good', 'actv_damp_meter': 'Damp Not Found'},
    ],
    'valuation': [
      // the price sentence of 5 Dec 2026 (client, answer 6) is on the live bank
      {'et_purchase_price': '635000', 'et_reinstatement_value': '517000'},
    ],
    // surveys saved on the screens the form no longer has still print from the live bank
    'val_garage': [
      {'cb_g_attached': 'true'},
    ],
    'val_bathroom': [
      {'cb_b_family': 'true'},
    ],
  };

  test('the live bank prints what the bundled bank prints for the changed screens, and something', () {
    var checked = 0;
    for (final e in cases.entries) {
      for (final a in e.value) {
        final fromLive = liveEngine.buildPhrases(e.key, a);
        expect(fromLive, bundled.buildPhrases(e.key, a), reason: '${e.key} $a');
        expect(fromLive, isNotEmpty, reason: '${e.key} $a');
        checked++;
      }
    }
    // ignore: avoid_print
    print('live bank v34: $checked cases print the same as the bundled bank');
  });

  test('the live bank has the Other roof sentences and keeps the screens the form dropped, retired', () {
    final templates = (jsonDecode(liveRaw) as Map<String, dynamic>)['templates'] as Map<String, dynamic>;
    for (final k in ['E2_DESC_OTHER', 'E2_COND_OTHER', 'E2_OLD_OTHER']) {
      final t = templates['VB.outside_property_about_roof_layout__other.$k'] as Map<String, dynamic>;
      expect((t['text'] as String).isNotEmpty, isTrue, reason: k);
      expect(t['retired'], isNot(true));
    }
    for (final screen in ['val_garage', 'val_outbuildings', 'val_site', 'val_chimney_breasts', 'val_bathroom', 'val_timber_defects', 'val_smoke_detectors']) {
      final keys = templates.entries.where((e) => (e.value as Map)['screenId'] == screen);
      expect(keys, isNotEmpty, reason: screen);
      for (final k in keys) {
        expect((k.value as Map)['retired'], true, reason: k.key);
      }
    }
  });

  test('a portal edit of a wall sentence on the live bank reaches Main Walls', () {
    final raw = jsonDecode(liveRaw) as Map<String, dynamic>;
    final t = raw['templates'] as Map<String, dynamic>;
    const key = 'VB.activity_outside_property_main_walls_cladding.E4_CLADDING';
    t[key] = {...(t[key] as Map<String, dynamic>), 'text': 'Cladding (edited in the portal): {WALL_CLADDING}.'};
    final edited = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromJson(raw));
    expect(edited.buildPhrases(kValuationWallsScreen, {'e4c_timber_cladding': 'true'}), ['Cladding (edited in the portal): timber cladding.']);
  });
}
