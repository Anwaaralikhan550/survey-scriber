// The full sample valuation of 13 Nov 2026 (tmp/client-edits-2026-11-13/answers_cur.json), brought up to the Valuation
// tree of 30 Nov 2026: the screens the Inspection copies replaced get their answers on the imported screens, and a few
// screens that kept their own condition list get a rating, so the report has every section and many condition paragraphs.
import 'dart:convert';
import 'dart:io';

import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';

Map<String, Map<String, String>> valuationSampleAnswers() {
  final old = (jsonDecode(File('tmp/client-edits-2026-11-13/answers_cur.json').readAsStringSync()) as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, (v as Map<String, dynamic>).map((a, b) => MapEntry(a, '$b'))));
  final all = <String, Map<String, String>>{
    ...old,
    'accommodation_summary': {'cb_single': 'true', 'cb_ob_office': 'true', 'cb_external_garden': 'true', 'cb_gd_rear': 'true'},
    // Outside Property
    'activity_outside_property_stacks': {'st_brick': 'true', 'st_stone': 'true'},
    'outside_property_about_roof_layout': {
      'cb_main_building': 'true',
      'rc_mat_original_clay': 'true',
      'actv_condition': 'Good',
    },
    'activity_outside_property_rwg_about': {'rwg_pvc': 'true', 'cb_cast_iron': 'true', 'actv_condition': 'Good'},
    'activity_outside_property_main_walls_about_wall': {'actv_condition': 'Reasonable'},
    'activity_outside_property_windows_aboutwindow': {'e5g_double_glazing': 'true', 'actv_condition': 'Good'},
    'val_flashings': {'actv_condition_flashings': 'Good'},
    'val_dpc': {'actv_condition_dpc': 'Good'},
    'val_sub_floor_vents': {'actv_condition_sub_floor': 'Reasonable'},
    'val_site': {'actv_condition_site': 'Good'},
    // Inside Property
    'activity_inside_property_about_roof_structure': {
      'f1d_traditional_cut_timber': 'true',
      'actv_roof_structure_condition': 'Good',
    },
    'inside_property_ceilings_about_ceilings': {'f2m_plaster': 'true', 'f2f_painted': 'true', 'actv_condition': 'Good'},
    'activity_inside_property_wap_walls': {'f3m_solid_masonry': 'true', 'actv_condition': 'Good'},
    'activity_in_side_property_floors_about_floor': {'f4c_solid_concrete': 'true', 'actv_condition': 'Reasonable'},
    'val_chimney_breasts': {'actv_condition_chimney_br': 'Good'},
    'val_decorations_int': {'actv_condition_dec_int': 'Good'},
    'val_timber_defects': {'actv_condition_timber': 'Reasonable'},
    // Services
    'activity_service_about_electricity': {'g1m_under_the_stairs': 'true', 'g1c_in_the_kitchen': 'true'},
    'activity_services_main_gas': {'actv_condition': 'Metre', 'g2m_in_the_kitchen': 'true'},
    'activity_services_water_main_water': {'actv_g3_stopcock': 'Stopcock found', 'g3s_under_the_stairs': 'true'},
    'activity_services_heating_about_heating': {
      'cb_boiler_present': 'true',
      'g4b_combination_boiler': 'true',
      'g4l_kitchen': 'true',
    },
  };
  // A survey is read with the answers of the screens a merged screen holds (3 Dec 2026), as the repository does.
  final folded = {...all};
  for (final screen in kValuationMergedScreens.keys) {
    final merged = mergeValuationAnswers(screen, all[screen] ?? const {}, all);
    if (merged.isNotEmpty) folded[screen] = merged;
  }
  return folded;
}
