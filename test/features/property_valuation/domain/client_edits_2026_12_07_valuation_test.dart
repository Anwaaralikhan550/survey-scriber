// Client message of 7 Dec 2026 (the long Valuation list). docs/CLIENT-EDITS-DEC07-PLAN.md.
// "no sentence for X ... see phrase from inspection": the Valuation prints what the Inspection prints for the same ticks.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/data/valuation_repository.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final engine = ValuationPhraseEngine();
  final inspection = InspectionPhraseEngine(
    (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v.toString())),
  );
  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final nodes = {for (final sec in tree.sections) for (final n in sec.nodes) n.id: n};
  Set<String> ids(String screen) => {for (final f in nodes[screen]!.fields) f.id};
  InspectionFieldDefinition field(String screen, String id) => nodes[screen]!.fields.firstWhere((f) => f.id == id);

  List<String> v(String screen, Map<String, String> a) => engine.buildPhrases(screen, a);

  // ---- the form
  group('the form of the Valuation (tree)', () {
    test('bundled version 14', () => expect(ValuationRepository.bundledVersion, 14));

    test('Windows: one condition, the glazing seals condition is gone', () {
      const s = 'activity_outside_property_windows_aboutwindow';
      expect(ids(s), isNot(contains('actv_seals')));
      expect(ids(s), contains('actv_condition'));
    });

    test('Floor (outside): no condition for the damp proof course and the sub floor vents', () {
      const s = 'val_floor_ext';
      expect(ids(s).intersection({'actv_condition_dpc', 'et_notes_dpc', 'actv_condition_sub_floor', 'et_notes_sub_floor'}), isEmpty);
      // what stays: the floor itself, the types of damp proof course, the vents
      expect(ids(s), containsAll(['actv_condition_floor_ext', 'cb_eng_brick', 'actv_sub_floor_vents']));
    });

    test('Walls and Partitions: no condition for dampness, Inspection Limitations is not offered any more', () {
      const s = 'activity_inside_property_wap_walls';
      expect(ids(s).intersection({'actv_condition_damp', 'et_notes_damp'}), isEmpty);
      final meter = field(s, 'actv_damp_meter');
      expect(meter.offeredOptions(''), ['Damp Found', 'Damp Not Found']);
      // a survey that chose it still shows it
      expect(meter.offeredOptions('Inspection Limitations'), contains('Inspection Limitations'));
    });

    test('Floor Covering: only the finishes', () {
      const s = 'activity_in_side_property_floors_about_floor';
      expect(nodes[s]!.title, 'Floor Covering');
      expect(ids(s).where((i) => i.startsWith('f4c_')), isEmpty);
      expect(ids(s), isNot(contains('label_floor_construction')));
      expect(ids(s).where((i) => i.startsWith('f4f_')), isNotEmpty);
    });

    test('Built In Fittings ends with the condition: nothing from sink to the end', () {
      const s = 'activity_in_side_property_built_in_fittings';
      final all = nodes[s]!.fields.map((f) => f.id).toList();
      expect(all.where((i) => i != 'et_screen_notes').last, 'android_material_design_spinner3');
      expect(all.where((i) => i.startsWith('f6s') || i.startsWith('f6ap_') || i == 'actv_extractor' || i == 'actv_sink_condition'), isEmpty);
      expect(ids(s), isNot(contains('cb_general_maintenance')));
    });

    test('Electricity: no "consumer unit incorporates"; dated or old stays', () {
      const s = 'activity_service_about_electricity';
      expect(ids(s).where((i) => i.startsWith('g1r_')), isEmpty);
      expect(ids(s), containsAll(['cb_dated_electrical_system', 'cb_electricity_not_inspected', 'cb_fuse_not_inspected']));
    });

    test('Heating: no boiler location', () {
      const s = 'activity_services_heating_about_heating';
      expect(ids(s).where((i) => i.startsWith('g4l_')), isEmpty);
      expect(ids(s), isNot(contains('label_heat_boiler_location')));
      expect(ids(s), containsAll(['g4b_combination_boiler', 'cb_old_boiler', 'cb_room_heaters']));
    });

    test('Drainage ends with the chamber finding', () {
      const s = 'activity_services_drainage';
      final all = nodes[s]!.fields.map((f) => f.id).toList();
      expect(all.where((i) => i != 'et_screen_notes').last, 'g6cf_other_text');
      expect(ids(s).intersection({'cb_shared', 'cb_dr_svp', 'cb_dr_svp_visible', 'cb_dr_not_inspected'}), isEmpty);
      expect(ids(s), containsAll(['cb_dr_chamber', 'g6cf_blockage', 'g6cf_recent_blockage', 'g6cf_significant_defect']));
    });

    test('Roof Covering: Original / Replacement is a choice, clay tiles is one cover type', () {
      const s = 'outside_property_roof_covering';
      final age = field(s, 'actv_roof_age');
      expect(age.type, InspectionFieldType.dropdown);
      expect(age.options, ['Original', 'Replacement']);
      expect(ids(s), contains('rc_mat_clay'));
      expect(ids(s).intersection({'rc_mat_original_clay', 'rc_mat_replacement_clay'}), isEmpty);
      expect(field(s, 'rc_mat_clay').label, 'clay tiles');
      // Original / Replacement sits right under "Material", before the cover types
      final all = nodes[s]!.fields.map((f) => f.id).toList();
      expect(all.indexOf('actv_roof_age'), all.indexOf('label_rc_material') + 1);
      expect(all.indexOf('rc_mat_clay'), all.indexOf('actv_roof_age') + 1);
    });
  });

  // ---- "see phrase from inspection"
  group('the Valuation prints the Inspection sentence for the same ticks', () {
    final cases = <String, List<Map<String, String>>>{
      'activity_outside_property_stacks': [
        {'pot_clay': 'true'},
        {'pot_clay': 'true', 'pot_cowls': 'true'},
        {'actv_stack_number': 'One'},
        {'actv_stack_number': 'Two'},
        {'actv_stack_number': 'Three'},
        {'actv_stack_number': 'Multiple'},
      ],
      'activity_inside_property_limitation': [
        {'cb_f0_concealed': 'true'},
        {'cb_f0_roofspace': 'true'},
        {'cb_f0_visual': 'true'},
        {'cb_f0_roofavail': 'true'},
        {'cb_f0_rnfi': 'true', 'f0r_floor_was_boarded': 'true', 'f0r_insulation': 'true'},
        {'cb_f0_unsafe': 'true'},
      ],
      'activity_service_about_electricity': [
        {'cb_fuse_not_inspected': 'true'},
        {'cb_dated_electrical_system': 'true'},
      ],
      'activity_services_main_gas': [
        {'cb_gas_smell_noted': 'true'},
        {'cb_gas_supply_is_capped_off': 'true'},
        {'cb_dated_gas': 'true'},
      ],
      'activity_services_water_main_water': [
        {'actv_g3_stopcock': 'Not found'},
        {'cb_lead_rising': 'true'},
      ],
      'activity_services_heating_about_heating': [
        {'cb_no_heating': 'true'},
        {'cb_heating_not_found': 'true'},
        {'cb_communal_heating': 'true'},
        {'cb_room_heaters': 'true', 'g4r_oil_filled': 'true'},
        {'cb_room_heaters': 'true', 'g4r_electric_storage': 'true', 'g4r_individual_room_electric': 'true'},
        {'cb_old_boiler': 'true'},
      ],
      'activity_services_water_heating_gas_heating': [
        {'cb_wh_not_found': 'true'},
        {'cb_wh_communal': 'true'},
        {'cb_poor_cylinder_condition': 'true'},
      ],
      'activity_services_drainage': [
        {'cb_dr_chamber': 'true', 'g6cf_blockage': 'true'},
        {'cb_dr_chamber': 'true', 'g6cf_recent_blockage': 'true'},
        {'cb_dr_chamber': 'true', 'g6cf_significant_defect': 'true'},
      ],
    };
    for (final e in cases.entries) {
      for (final a in e.value) {
        test('${e.key} $a', () {
          final fromValuation = v(e.key, a);
          expect(fromValuation, isNotEmpty);
          expect(fromValuation, inspection.buildPhrases(e.key, a));
        });
      }
    }

    test('Meter not found (electricity, gas): the Inspection sentence in the client\'s spelling of the Valuation form', () {
      expect(v('activity_service_about_electricity', {'cb_electricity_not_inspected': 'true'}), [
        'Meter not found: I did not find the electric meter. Please ask the vendor about the location of the mains electricity meter, as you must know where it is located.',
      ]);
      expect(v('activity_services_main_gas', {'actv_condition': 'Metre not found'}), [
        'Meter not found: I did not find the gas meter. Please ask the vendor about the location of the gas meter, as you must know where it is located.',
      ]);
      // the Inspection says the same with Metre
      expect(inspection.buildPhrases('activity_services_main_gas', {'actv_condition': 'Metre not found'}).single.replaceFirst('Metre not found', 'Meter not found'),
          v('activity_services_main_gas', {'actv_condition': 'Metre not found'}).single);
    });

    test('the chimney sentences read as the Inspection says them', () {
      expect(v('activity_outside_property_stacks', {'pot_clay': 'true'}), ['Pots: The chimney stack(s) are fitted with clay pots.']);
      expect(v('activity_outside_property_stacks', {'actv_stack_number': 'Two'}), ['Number: The property has two stacks.']);
    });
  });

  // ---- Main Walls
  group('Main Walls: the wall thickness and the finish are in the sentence', () {
    const s = 'activity_outside_property_main_walls';
    test('the typed thickness is millimetres', () {
      expect(v(s, {'actv_wall_type': 'Solid brick', 'et_thickness': '280'}).first,
          'Description: The external walls of the building are constructed of 280 mm solid brick walls.');
      expect(v(s, {'actv_wall_type': 'Cavity brick', 'et_thickness': '300'}).first,
          'Description: The external walls of the building are constructed of 300 mm cavity brick walls.');
      expect(v(s, {'actv_wall_type': 'Precast concrete panels', 'et_thickness': '150'}).first,
          'Description: The external walls of the building are constructed of 150 mm precast concrete panels.');
    });
    test('words typed with their own unit stay as typed', () {
      expect(v(s, {'actv_wall_type': 'Solid brick', 'et_thickness': '9 inch'}).first,
          'Description: The external walls of the building are constructed of 9 inch solid brick walls.');
      expect(v(s, {'actv_wall_type': 'Solid brick', 'et_thickness': '280mm'}).first,
          'Description: The external walls of the building are constructed of 280mm solid brick walls.');
    });
    test('no thickness typed: the sentence is as it was, never a gap or "mm"', () {
      expect(v(s, {'actv_wall_type': 'Solid brick'}).first, 'Description: The external walls of the building are constructed of solid brick walls.');
      expect(v(s, {'actv_wall_type': 'Timber frame', 'et_thickness': '   '}).first,
          'Description: The external walls of the building are constructed of timber frame walls.');
    });
    test('Other: the typed type and the thickness', () {
      expect(v(s, {'actv_wall_type': 'Other', 'actv_wall_type_other_text': 'glass curtain', 'et_thickness': '120'}).first,
          'Description: The external walls of the building are constructed of 120 mm glass curtain walls.');
    });
    test('the finish has its sentence (the Inspection one)', () {
      expect(v(s, {'actv_wall_type': 'Solid brick', 'wf_rendered': 'true'}),
          ['Description: The external walls of the building are constructed of solid brick walls.', 'Wall Finished: The outer face of the external walls is rendered.']);
      expect(v(s, {'actv_wall_type': 'Solid brick', 'wf_rendered': 'true', 'wf_pebble_dash': 'true'}).last,
          'Wall Finished: The outer face of the external walls is rendered and coated with pebble dash.');
      expect(v(s, {'actv_wall_type': 'Cavity brick', 'et_thickness': '300', 'wf_rendered_painted': 'true'}),
          ['Description: The external walls of the building are constructed of 300 mm cavity brick walls.', 'Wall Finished: The outer face of the external walls is rendered with painted.']);
    });
    test('a finish with no wall type still prints', () {
      expect(v(s, {'wf_rendered': 'true'}), contains('Wall Finished: The outer face of the external walls is rendered.'));
    });
  });

  // ---- Roof Covering
  group('Roof Covering: Original / Replacement completes the cover types', () {
    const s = 'outside_property_roof_covering';
    Map<String, String> pitched(Map<String, String> more) => {'actv_roof_type': 'Pitched', 'cb_main_building': 'true', ...more};

    test('original followed by a cover type', () {
      expect(v(s, pitched({'actv_roof_age': 'Original', 'cb_natural': 'true'})).first,
          'Description: The pitched roof covering to the main building is covered with original natural slate.');
      expect(v(s, pitched({'actv_roof_age': 'Replacement', 'cb_concrete': 'true'})).first,
          'Description: The pitched roof covering to the main building is covered with replacement concrete tiles.');
    });
    test('clay tiles: one cover type, with or without Original / Replacement', () {
      expect(v(s, pitched({'rc_mat_clay': 'true'})).first, 'Description: The pitched roof covering to the main building is covered with clay tiles.');
      expect(v(s, pitched({'actv_roof_age': 'Original', 'rc_mat_clay': 'true'})).first,
          'Description: The pitched roof covering to the main building is covered with original clay tiles.');
      expect(v(s, pitched({'actv_roof_age': 'Replacement', 'rc_mat_clay': 'true'})).first,
          'Description: The pitched roof covering to the main building is covered with replacement clay tiles.');
    });
    test('several cover types: the word leads the list once', () {
      expect(v(s, pitched({'actv_roof_age': 'Original', 'rc_mat_clay': 'true', 'cb_natural': 'true'})).first,
          'Description: The pitched roof covering to the main building is covered with original clay tiles and natural slate.');
    });
    test('Other cover type typed: it takes the word when it is the only one', () {
      expect(v(s, pitched({'actv_roof_age': 'Original', 'cb_other_78': 'true', 'etRoofMaterialOther': 'stone slabs'})).first,
          'Description: The pitched roof covering to the main building is covered with original stone slabs.');
    });
    test('nothing chosen for Original / Replacement: the cover types as they are', () {
      expect(v(s, pitched({'cb_natural': 'true', 'cb_concrete': 'true'})).first,
          'Description: The pitched roof covering to the main building is covered with concrete tiles and natural slate.');
    });
    test('Mansard and Other roof types take it the same way', () {
      expect(v(s, {'actv_roof_type': 'Mansard', 'cb_main_building': 'true', 'actv_roof_age': 'Replacement', 'cb_natural': 'true'}).first,
          'Description: The mansard roof covering to the main building is covered with replacement natural slate.');
      expect(v(s, {'actv_roof_type': 'Other', 'actv_roof_type_other_text': 'dutch gable', 'cb_main_building': 'true', 'actv_roof_age': 'Original', 'cb_natural': 'true'}).first,
          'Description: The dutch gable roof covering to the main building is covered with original natural slate.');
    });
    test('a survey saved with the earlier clay ticks keeps its words', () {
      expect(v(s, pitched({'rc_mat_original_clay': 'true'})).first,
          'Description: The pitched roof covering to the main building is covered with original clay tiles.');
      expect(v(s, pitched({'rc_mat_replacement_clay': 'true', 'cb_natural': 'true'})).first,
          'Description: The pitched roof covering to the main building is covered with replacement clay tiles and natural slate.');
    });
    test('the flat roof sentence is not touched', () {
      expect(v(s, {'cb_mineral_felt': 'true', 'actv_roof_age': 'Original'}), ['Flat roof coverings: The flat roof covering over the building is formed in mineral felt.']);
    });
  });

  // ---- Floor Covering
  group('Floor Covering: floor finishes only', () {
    const s = 'activity_in_side_property_floors_about_floor';
    test('a sentence for the floor finishes', () {
      expect(v(s, {'f4f_carpet': 'true'}), ['Description: The floor finishes comprise carpet finishes.']);
      expect(v(s, {'f4f_floorboards': 'true', 'f4f_tiles': 'true'}), ['Description: The floor finishes comprise floorboards and tiles finishes.']);
    });
    test('the Other finish typed', () {
      expect(v(s, {'f4f_carpet': 'true', 'cb_other_837': 'true', 'et_other_882': 'cork'}),
          ['Description: The floor finishes comprise carpet and cork finishes.']);
    });
    test('the condition is as it was', () {
      expect(v(s, {'actv_condition': 'Good'}), ['Condition: Where visible, the floors appear in good condition, consistent with their age and construction.']);
    });
    test('a survey that ticked how the floor is formed prints no sentence for it any more', () {
      expect(v(s, {'f4c_solid_concrete': 'true'}), isEmpty);
    });
  });

  // ---- Walls and Partitions
  group('Walls and Partitions', () {
    const s = 'activity_inside_property_wap_walls';
    test('damp not found: the Inspection sentence', () {
      expect(v(s, {'actv_damp_meter': 'Damp Not Found'}), [
        'No Damp: Random moisture readings were taken to accessible wall surfaces using a hand-held electronic moisture meter. No elevated moisture readings were recorded at the time of inspection.',
      ]);
    });
    test('damp found is as it was', () {
      expect(v(s, {'actv_damp_meter': 'Damp Found', 'cb_dw_lounge': 'true'}), ['Elevated moisture readings were recorded to sections of the wall surfaces in lounge.']);
    });
    test('a survey that chose Inspection Limitations still prints its sentence', () {
      expect(v(s, {'actv_damp_meter': 'Inspection Limitations'}), ['Damp meter readings indicated: inspection limitations.']);
    });
    test('a survey saved with a dampness condition still prints it (the form no longer asks)', () {
      expect(v(s, {'actv_damp_meter': 'Damp Found', 'actv_condition_damp': 'Good'}).length, greaterThan(1));
    });
    test('internal decorations: the surveyor\'s notes and remarks end with a full stop', () {
      expect(v(s, {'cb_paint_di': 'true', 'actv_condition_dec_int': 'Fair', 'et_notes_dec_int': 'peeling in places'}).last, 'Peeling in places.');
      expect(v(s, {'cb_paint_di': 'true', 'et_general_remarks_dec_int': 'some staining to the hall'}).last, 'Some staining to the hall.');
      // words that end with a mark already are not doubled
      expect(v(s, {'cb_paint_di': 'true', 'et_general_remarks_dec_int': 'Some staining.'}).last, 'Some staining.');
      expect(v(s, {'cb_paint_di': 'true', 'et_general_remarks_dec_int': 'Is it damp?'}).last, 'Is it damp?');
    });
    test('the other notes and remarks of the Valuation are not touched', () {
      expect(v('val_floor_ext', {'cb_f_concrete': 'true', 'et_general_remarks_floor_ext': 'sample remark'}).last, 'Sample remark');
    });
  });

  // ---- Heating
  group('Heating: one boiler sentence, no place', () {
    const s = 'activity_services_heating_about_heating';
    test('one boiler type', () {
      expect(v(s, {'g4b_combination_boiler': 'true'}), ['Boiler: The property is heated by a combination boiler.']);
      expect(v(s, {'g4b_oil_fired_boiler': 'true'}), ['Boiler: The property is heated by an oil-fired boiler.']);
    });
    test('all the boiler types in one sentence', () {
      expect(v(s, {'g4b_combination_boiler': 'true', 'g4b_conventional_boiler': 'true', 'g4b_oil_fired_boiler': 'true'}),
          ['Boiler: The property is heated by a combination boiler, conventional boiler and oil-fired boiler.']);
    });
    test('Other boiler type typed', () {
      expect(v(s, {'g4b_other': 'true', 'g4b_other_text': 'wood pellet boiler'}), ['Boiler: The property is heated by a wood pellet boiler.']);
    });
    test('a survey saved with a place prints the sentence without it', () {
      expect(v(s, {'g4b_combination_boiler': 'true', 'g4l_kitchen': 'true'}), ['Boiler: The property is heated by a combination boiler.']);
    });
    test('the room heaters and the old boiler print their sentences next to it', () {
      final out = v(s, {'g4b_combination_boiler': 'true', 'cb_old_boiler': 'true', 'cb_room_heaters': 'true', 'g4r_oil_filled': 'true'});
      expect(out.first, 'Boiler: The property is heated by a combination boiler.');
      expect(out.length, 3);
    });
  });
}
