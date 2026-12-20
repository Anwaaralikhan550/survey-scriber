/// Screens of the Valuation form that are Inspection screens (client file "Inspection for Valuation", 29 Nov 2026):
/// same ids, same fields. The Valuation report runs the Inspection rules of these screens (same ticks, same gates) and
/// words each with its own Valuation bank sentence, key `VB.<screen>.<RULE_ID>` (see [valuationRuleKey]).
///
/// Kept in step with tool/valuation_tree/import_inspection.py (a test compares them with the Valuation tree).
const Set<String> kValuationInspectionScreens = {
  'activity_outside_property_limitation',
  'activity_outside_property_stacks',
  'activity_outside_property_chimney_removed_pots',
  'activity_outside_property_condition',
  'outside_property_about_roof_layout',
  'outside_property_about_roof_layout__mansard',
  'outside_property_about_roof_layout__other',
  'outside_property_about_roof_layout__flat',
  'activity_outside_property_rwg_about',
  'activity_outside_property_main_walls_about_wall',
  'activity_outside_property_main_walls_about_wall__cavity_brick_wall',
  'activity_outside_property_main_walls_about_wall__cavity_block_wall',
  'activity_outside_property_main_walls_about_wall__cavity_stud_wall',
  'activity_outside_property_main_walls_about_wall__other',
  'activity_outside_property_main_walls_cladding',
  'activity_outside_property_main_walls_ews1',
  'activity_outside_property_main_walls_damp',
  'activity_outside_property_main_walls_movements',
  'activity_outside_property_main_wall_repairs_near_by_tress',
  'activity_outside_property_windows_aboutwindow',
  'activity_inside_property_limitation',
  'activity_inside_property_loft_converted',
  'activity_inside_property_about_roof_structure',
  'activity_inside_property_repair_insect_infestation',
  'activity_inside_property_repair_timber_rot',
  'inside_property_ceilings_about_ceilings',
  'activity_inside_property_wap_walls',
  'activity_in_side_property_floors_about_floor',
  'activity_in_side_property_built_in_fittings',
  'activity_service_about_electricity',
  'activity_services_main_gas',
  'activity_services_oil',
  'activity_services_water_main_water',
  'activity_services_heating_about_heating',
  'activity_services_water_heating_gas_heating',
  'activity_services_drainage',
};

/// Valuation bank key of the sentence of Inspection rule [ruleId] on [screenId].
String valuationRuleKey(String screenId, String ruleId) => 'VB.$screenId.${ruleId.toUpperCase()}';

/// Sentences the client's Valuation report always prints ("two fixed sentences" of the outside Limitations): their ticks
/// count as ticked whatever the surveyor did. The portal switches a sentence off by clearing its text.
const Map<String, Map<String, String>> kValuationAlwaysTicked = {
  'activity_outside_property_limitation': {'cb_e0_ground': 'true', 'cb_e0_vantage': 'true'},
};

/// Inspection rules the Valuation report no longer asks for: the client's Boiler sentence (see the heating screen in the
/// engine) replaced them. Their bank keys stay, retired, for phones that still run the earlier engine.
const Set<String> kValuationRetiredRules = {'g4_boiler', 'g4_ashp', 'g4_gshp', 'g4_forced_air'};
