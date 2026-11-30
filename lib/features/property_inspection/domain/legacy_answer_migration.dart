/// Answers saved before a single-choice dropdown became multiple selection
/// (client edit list, 2 Nov 2026). The old value becomes its tick when the answers
/// are read, so surveys already in progress keep what the surveyor chose.
library;

const _dropdownToTicks = <String, Map<String, Map<String, String>>>{
  'activity_outside_property_main_walls_movements': {
    'actv_movement_status': {
      'Minor subsidence': 'mv_minor_subsidence',
      'Significant subsidence': 'mv_significant_subsidence',
      'No structural movement': 'mv_no_structural_movement',
      'Normal defects': 'mv_normal_defects',
      'Recent defects': 'mv_recent_defects',
      'Recurring defects': 'mv_recurring_defects',
      'Differential thermal movement': 'mv_differential_thermal_movement',
      'Restraint steel rods': 'mv_restraint_steel_rods',
    },
  },
  // Movement Cracks: the three choices became separate ticks (client file 6, 13 Nov 2026).
  'activity_in_side_property_wap_movement_cracks': {
    'android_material_design_spinner3': {
      'Minor cracking': 'cb_f3_minor',
      'Significant cracking': 'cb_f3_significant',
      'Structural Movement': 'cb_f3_structural',
    },
  },
  // Other Communal Areas: the dropdown became separate ticks (client file 6, 13 Nov 2026).
  'activity_in_side_property_other_communal_area': {
    'actv_status': {
      'Not inspected': 'cb_f9_not_inspected',
      'No defects noted': 'cb_f9_no_defects',
      'Wear and tear noted': 'cb_f9_wear',
      'Poor condition': 'cb_f9_poor',
    },
  },
  // Dampness: No damp / Penetrating damp / Suspected rising damp became separate ticks, so both damp types can be
  // chosen (client, 29 Nov 2026). The old single "Wall location" text belongs to whichever type was chosen.
  'activity_in_side_property_wap_dampness': {
    'damp_status': {
      'No damp': 'cb_damp_none',
      'Penetrating damp noted': 'cb_damp_penetrating',
      'Suspected rising damp': 'cb_damp_rising',
    },
  },
  'activity_services_heating_main_screen': {
    'actv_location': {
      'Kitchen': 'g4b_kitchen',
      'Utility': 'g4b_utility',
      'Bedroom': 'g4b_bedroom',
      'Garage': 'g4b_garage',
      'Lounge': 'g4b_lounge',
      'Chimney breast': 'g4b_chimney_breast',
      'Other': 'g4b_other',
    },
    'actv_connected_heat': {
      'Radiators': 'g4he_radiators',
      'Underfloor pipes': 'g4he_underfloor_pipes',
      'Other': 'g4he_other',
    },
  },
};

/// Valuation Weather now has the Inspection list (client, 23 Nov 2026); the old "Snow" is "Snowing" there.
Map<String, String> _migrateValuationWeather(Map<String, String> answers) {
  if ((answers['actv_weather'] ?? '').trim() != 'Snow') return answers;
  return Map<String, String>.from(answers)..['actv_weather'] = 'Snowing';
}

/// Valuation General Details: Property Type, Sub Type, Flat Type and Build Type became one
/// Property Type list (client, 13 Nov 2026). What maps cleanly moves to the new option;
/// the rest (for example a plain "House") keeps its old answers and old wording.
Map<String, String> _migrateValuationPropertyType(Map<String, String> answers) {
  final type = (answers['actv_type'] ?? '').trim();
  String? next;
  if (type == 'House') {
    next = switch ((answers['actv_sub_type'] ?? '').trim()) {
      'Detached' => 'Detached house',
      'Semi' => 'Semi-detached house',
      'End' => 'End-of-terrace house',
      'Mid' => 'Mid-terrace house',
      _ => null,
    };
  } else if (type == 'Flat') {
    if ((answers['actv_flat_type'] ?? '').trim() == 'Maisonette') {
      next = 'Maisonette';
    } else {
      next = switch ((answers['actv_build_type'] ?? '').trim()) {
        'Purpose built' => 'Purpose-built flat',
        'Conversion' => 'Converted flat',
        _ => null,
      };
    }
  }
  if (next == null) return answers;
  return Map<String, String>.from(answers)
    ..['actv_type'] = next
    ..remove('actv_sub_type')
    ..remove('actv_sub_type_other_text')
    ..remove('actv_flat_type')
    ..remove('actv_build_type');
}

Map<String, String> migrateLegacyAnswers(
  String screenId,
  Map<String, String> answers,
) {
  if (screenId == 'general_details') {
    return _migrateValuationPropertyType(_migrateValuationWeather(answers));
  }
  if (screenId == _cpRepairScreen) return _migrateConservatoryRepair(answers);
  if (screenId == _dampScreen) answers = _migrateDampLocation(answers);
  final current =
      screenId.startsWith(_aboutWallPrefix) ? _migrateRenderedWall(answers) : answers;
  final fields = _dropdownToTicks[screenId];
  if (fields == null) return current;

  final out = Map<String, String>.from(current);
  fields.forEach((dropdownId, ticks) {
    final old = out.remove(dropdownId)?.trim();
    // Once any tick is saved the surveyor has moved on from the old value.
    if (ticks.values.any(out.containsKey)) return;
    final tick = ticks[old];
    if (tick != null) out[tick] = 'true';
  });
  return out;
}

const _aboutWallPrefix = 'activity_outside_property_main_walls_about_wall';

const _outbuildingScreen = 'activity_grounds_other_large_outbuildings';

const _dampScreen = 'activity_in_side_property_wap_dampness';

/// A survey saved with "Suspected rising damp" keeps its wall location, now typed under that type.
Map<String, String> _migrateDampLocation(Map<String, String> answers) {
  if ((answers['damp_status'] ?? '').trim() != 'Suspected rising damp') return answers;
  final where = (answers['et_location'] ?? '').trim();
  if (where.isEmpty || (answers['et_location_rising'] ?? '').trim().isNotEmpty) return answers;
  return Map<String, String>.from(answers)
    ..remove('et_location')
    ..['et_location_rising'] = where;
}

const _cpRepairScreen = 'activity_outside_property_conservatory_porch_repairs';
const _cpRepairPorchScreen = '${_cpRepairScreen}__porch';

/// Repair conservatory or porch was one screen with a "Repair of" toggle; Conservatory and Porch are now separate
/// screens (client, 29 Nov 2026). The old screen keeps only the conservatory answers (and none at all when the
/// toggle said Porch, whose answers show on the new porch screen).
Map<String, String> _migrateConservatoryRepair(Map<String, String> answers) {
  final porch = (answers['actv_cp'] ?? '').trim() == 'Porch';
  return {
    for (final e in answers.entries)
      if (e.key != 'actv_cp' && !e.key.startsWith('e7pre_') && !e.key.startsWith('e7prd_') &&
          !(porch && (e.key.startsWith('e7cre_') || e.key.startsWith('e7crd_'))))
        e.key: e.value,
  };
}

/// Large Outbuilding screen of each type -> the type tick of the old single screen.
const _outbuildingTypeTicks = <String, String>{
  '${_outbuildingScreen}__large_shed': 'h2_ob_0_large_shed',
  '${_outbuildingScreen}__workshop': 'h2_ob_0_workshop',
  '${_outbuildingScreen}__annex': 'h2_ob_0_annex',
  '${_outbuildingScreen}__summer_house': 'h2_ob_0_summer_house',
  '${_outbuildingScreen}__office': 'h2_ob_0_office',
  '${_outbuildingScreen}__studio': 'h2_ob_0_studio',
  '${_outbuildingScreen}__other': 'h2_ob_0_other',
};

/// Main Walls: the "rendered wall" tick became the first choice of Wall Finished (client, 23 Nov 2026).
Map<String, String> _migrateRenderedWall(Map<String, String> answers) {
  if (answers['cb_rendered_wall'] != 'true') return answers;
  return Map<String, String>.from(answers)
    ..remove('cb_rendered_wall')
    ..putIfAbsent('wf_rendered', () => 'true');
}

/// Fields that moved to a new screen: new screen -> old screen, field id prefix.
const movedAnswers = <String, ({String fromScreen, String fieldPrefix})>{
  // Repair conservatory or porch became two screens (client, 29 Nov 2026).
  _cpRepairPorchScreen: (fromScreen: _cpRepairScreen, fieldPrefix: 'e7pr'),
  // Large Outbuilding: one screen per type, each with the full set of options (client, 23 Nov 2026).
  '${_outbuildingScreen}__large_shed': (fromScreen: _outbuildingScreen, fieldPrefix: ''),
  '${_outbuildingScreen}__workshop': (fromScreen: _outbuildingScreen, fieldPrefix: ''),
  '${_outbuildingScreen}__annex': (fromScreen: _outbuildingScreen, fieldPrefix: ''),
  '${_outbuildingScreen}__summer_house': (fromScreen: _outbuildingScreen, fieldPrefix: ''),
  '${_outbuildingScreen}__office': (fromScreen: _outbuildingScreen, fieldPrefix: ''),
  '${_outbuildingScreen}__studio': (fromScreen: _outbuildingScreen, fieldPrefix: ''),
  '${_outbuildingScreen}__other': (fromScreen: _outbuildingScreen, fieldPrefix: ''),
  'activity_outside_property_windows_sill_defect': (
    fromScreen: 'activity_outside_property_windows_sill_projection',
    fieldPrefix: 'e5sd_',
  ),
  'activity_inside_property_other_celler_walls': (
    fromScreen: 'activity_inside_property_other_celler_inspected',
    fieldPrefix: 'f9cw_',
  ),
  'activity_inside_property_other_celler_floor': (
    fromScreen: 'activity_inside_property_other_celler_inspected',
    fieldPrefix: 'f9cf_',
  ),
  'activity_inside_property_other_celler_condition': (
    fromScreen: 'activity_inside_property_other_celler_inspected',
    fieldPrefix: 'actv_condition',
  ),
};

/// Answers saved on the old screen show on the new one until it has its own.
Map<String, String> mergeMovedAnswers(
  String screenId,
  Map<String, String> answers,
  Map<String, String> oldScreenAnswers,
) {
  final moved = movedAnswers[screenId];
  if (moved == null) return answers;
  // Only a survey whose old toggle said Porch has porch repair answers to carry over.
  if (screenId == _cpRepairPorchScreen && (oldScreenAnswers['actv_cp'] ?? '').trim() != 'Porch') return answers;
  final typeTick = _outbuildingTypeTicks[screenId];
  if (typeTick != null) {
    // The old single screen listed the types it covered; every type that was ticked there now has its own screen
    // that starts with the same construction, roof, floor, doors and condition answers.
    if (oldScreenAnswers[typeTick] != 'true') return answers;
    return {
      for (final entry in oldScreenAnswers.entries)
        if (!entry.key.startsWith('h2_ob_0_') || entry.key == 'h2_ob_0_other_text') entry.key: entry.value,
      ...answers,
    };
  }
  final merged = {
    for (final entry in oldScreenAnswers.entries)
      if (entry.key.startsWith(moved.fieldPrefix)) entry.key: entry.value,
    ...answers,
  };
  return merged;
}
