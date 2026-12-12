// Client file of 11 Dec 2026 ("Surveyscriber Edit 11 Dec.docx"): Inspection engine behaviour (sentences from ticks).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';

Map<String, String> _bank() => (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
    .map((k, v) => MapEntry(k, v.toString()));

void main() {
  final engine = InspectionPhraseEngine(_bank());

  group('wording defects of ticked labels inside a bank sentence ("a few sentences do not generate correctly")', () {
    test('tidyWording', () {
      expect(InspectionPhraseEngine.tidyWording('The boundaries are formed by concrete sections sections.'), 'The boundaries are formed by concrete sections.');
      expect(InspectionPhraseEngine.tidyWording('The other garden garden is landscaped.'), 'The other garden is landscaped.');
      expect(InspectionPhraseEngine.tidyWording('The property benefits from a shared shared driveway.'), 'The property benefits from a shared driveway.');
      expect(InspectionPhraseEngine.tidyWording('located on a adopted public road'), 'located on an adopted public road');
      expect(InspectionPhraseEngine.tidyWording('located on a unmade road'), 'located on an unmade road');
      expect(InspectionPhraseEngine.tidyWording('incorporates a an attached.'), 'incorporates an attached.');
      expect(InspectionPhraseEngine.tidyWording('over a entrance lobby'), 'over an entrance lobby');
      expect(InspectionPhraseEngine.tidyWording('electrician or heating engineer..'), 'electrician or heating engineer.');
      expect(InspectionPhraseEngine.tidyWording('in the the lounge'), 'in the lounge');
    });

    test('words that must stay as they are', () {
      for (final s in [
        'a one-storey building',
        'a unique design',
        'a utility room',
        'a user guide',
        'a European standard',
        'that that is so',
        'it had had its day',
        'Wait... and see',
        'a unit of 5',
      ]) {
        expect(InspectionPhraseEngine.tidyWording(s), s);
      }
    });

    test('the ticks that printed the defects now print clean sentences', () {
      final concrete = engine.buildPhrases('activity_communal_garden', {'cb_communal_fence': 'true', 'communal_fence_0_concrete_sections': 'true'});
      expect(concrete.join(' '), allOf(contains('concrete sections'), isNot(contains('sections sections'))));
      final other = engine.buildPhrases('activity_other_garden', {'cb_other_garden_type': 'true', 'og_location': 'side', 'og_type_0_lawn': 'true'});
      expect(other.join(' '), allOf(contains('side'), isNot(contains('garden garden'))));
      final road = engine.buildPhrases('activity_property_private_road', {'cb_a4_road': 'true', 'a4_road_0_adopted_public_road': 'true'}).join(' ');
      expect(road, allOf(contains('adopted public road'), isNot(contains('a adopted'))));
      final row = engine.buildPhrases('activity_grounds_other_area_right_of_way', {'cb_h3_row': 'true', 'h3r_entrance_lobby': 'true'}).join(' ');
      expect(row, allOf(contains('entrance lobby'), isNot(contains('a entrance'))));
    });
  });

  group('Parking, Flat information, Removed Wall: a sentence even when something is left unanswered', () {
    const park = 'activity_parking__parking';
    test('Parking: a kind ticked is enough, the label is "Parking:"', () {
      expect(engine.buildPhrases(park, {'a4_pp_k_private': 'true', 'a4_pp_k_off_street': 'true'}),
          ['Parking: The property comes with private and off-street parking.']);
      expect(engine.buildPhrases(park, {'android_material_design_spinner': 'Available', 'a4_pp_k_private': 'true'}),
          ['Parking: The property comes with private parking.']);
    });

    test('Parking: "No Parking" prints its sentence only, even with a kind left ticked', () {
      expect(engine.buildPhrases(park, {'android_material_design_spinner': 'No Parking', 'a4_pp_k_private': 'true'}),
          ['No Parking: The property does not come with parking.']);
    });

    test('Parking: paid parking still prints on its own', () {
      expect(engine.buildPhrases(park, {'cb_a4_pp_paid': 'true'}), ['Paid parking: Pay and display parking operates in the immediate area.']);
    });

    const flat = 'activity_property_flate';
    test('Flat information: all four answers, with or without the Flat information tick', () {
      const four = {'actv_a2_floor': 'First floor', 'actv_a2_storeys': 'Three', 'actv_a2_access': 'Communal door', 'actv_a2_elevation': 'Front'};
      const expected = [
        'Flat information: The property is located on the first floor of a three storey building. The property is accessed via a communal door to the front elevation of the property.',
      ];
      expect(engine.buildPhrases(flat, {'cb_a2_flat': 'true', ...four}), expected);
      expect(engine.buildPhrases(flat, four), expected);
    });

    test('Flat information: what was answered is printed, what was not is left out', () {
      expect(engine.buildPhrases(flat, {'actv_a2_floor': 'First floor', 'actv_a2_storeys': 'Three'}),
          ['Flat information: The property is located on the first floor of a three storey building.']);
      expect(engine.buildPhrases(flat, {'actv_a2_access': 'Private door', 'actv_a2_elevation': 'Rear'}),
          ['The property is accessed via a private door to the rear elevation of the property.']);
      expect(engine.buildPhrases(flat, {'actv_a2_floor': 'First floor'}), isEmpty);
      expect(engine.buildPhrases(flat, {'cb_a2_flat': 'true'}), isEmpty);
    });

    const wall = 'activity_in_side_property_wap_removed_wall';
    test('Removed wall: the defect sentence does not wait for a typed location', () {
      final noLocation = engine.buildPhrases(wall, {'f3ia_removed': 'true', 'actv_ia_outcome': 'Defects noted', 'f3iad_cracking': 'true'});
      expect(noLocation.length, 2);
      expect(noLocation.last, startsWith('Cracking issues were noted around the altered area.'));
      final withLocation = engine.buildPhrases(wall, {'f3ia_removed': 'true', 'actv_ia_outcome': 'Defects noted', 'et_ia_location': 'the lounge', 'f3iad_cracking': 'true'});
      expect(withLocation.last, contains('to form an opening at the lounge.'));
      expect(withLocation.last, isNot(contains('the the')));
    });
  });

  group('new ticks of the 11 Dec 2026 list print the client sentences', () {
    test('Environment: No adverse features found', () {
      expect(engine.buildPhrases('activity_property_local_environment', {'a4_lenv_0_none': 'true'}), [
        'There are no known or apparent adverse features of the location, and I am not aware of any adverse features that will materially affect the subject property.',
      ]);
    });

    test('Other services: No connected services', () {
      expect(engine.buildPhrases('activity_other_service', {'a3_os_none': 'true'}), [
        'There are no other services or energy sources connected to the property at the time of my inspection.',
      ]);
    });

    const wall = 'activity_in_side_property_wap_removed_wall';
    test('Removed wall: Alteration location and Defect location', () {
      expect(engine.buildPhrases(wall, {'f3ia_removed': 'true', 'f3ia_loc_lounge': 'true', 'f3ia_loc_kitchen': 'true'}).last,
          'The altered wall is in the lounge and kitchen.');
      expect(engine.buildPhrases(wall, {'f3ia_loc_other': 'true', 'f3ia_loc_other_text': 'hall'}), ['The altered wall is in the hall.']);
      final defects = engine.buildPhrases(wall, {
        'actv_ia_outcome': 'Defects noted',
        'f3iad_cracking': 'true',
        'f3iad_loc_bedroom': 'true',
        'f3iad_loc_dining_room': 'true',
        'f3iad_loc_other': 'true',
        'f3iad_loc_other_text': 'hall',
      });
      expect(defects, contains('The defect location is in the dining room, bedroom and hall.'));
    });

    test('Removed wall: the defect location is only for "Defects noted"', () {
      expect(engine.buildPhrases(wall, {'actv_ia_outcome': 'No defects noted', 'f3iad_loc_lounge': 'true'}).join(' '), isNot(contains('defect location')));
    });

    const wh = 'activity_services_water_heating_gas_heating';
    test('Water heating: hot water availability', () {
      expect(engine.buildPhrases(wh, {'actv_g5_availability': 'Available'}),
          ['Hot water availability: Hot water was running and available during my inspection.']);
      expect(engine.buildPhrases(wh, {'actv_g5_availability': 'Not available', 'actv_g5_unavailable_reason': 'the boiler was switched off'}),
          ['Hot water availability: Hot water was not running or available during my inspection because the boiler was switched off.']);
      expect(
          engine.buildPhrases(wh, {
            'actv_g5_availability': 'Not available',
            'actv_g5_unavailable_reason': 'Other',
            'actv_g5_unavailable_reason_other_text': 'the stopcock was closed',
          }),
          ['Hot water availability: Hot water was not running or available during my inspection because the stopcock was closed.']);
      expect(engine.buildPhrases(wh, {'actv_g5_availability': 'Not available'}), isEmpty);
    });

    test('Water heating: service reports not inspected', () {
      final p = engine.buildPhrases(wh, {'cb_wh_service_reports': 'true'});
      expect(p.single, startsWith('Service reports not inspected: No current service history was available for review.'));
    });

    test('Inside Property / Other: Property is a flat', () {
      final p = engine.buildPhrases('activity_inside_property_other_main_screen', {'cb_property_is_flat': 'true'});
      expect(p.single, startsWith('You should ask the management company whether any repairs to the communal or shared areas'));
    });
  });

  group('Risks: the client wording of 11 Dec 2026, paragraph by paragraph', () {
    final wording = (jsonDecode(File('tool/inspection_tree/client_risks_2026-12-11.json').readAsStringSync()) as List).cast<String>();
    const j1 = 'activity_risks_risk_to_building_';
    const j2 = 'activity_risks_risk_to_grounds_';
    const j3 = 'activity_risks_risk_to_people_';
    const j4 = 'activity_risks_other_';

    final statements = <String, (String screen, String tick, int index)>{
      'No movement': (j1, 'cb_j1_no_movement', 1),
      'Acceptable movement': (j1, 'cb_j1_acceptable_movement', 2),
      'Significant movement': (j1, 'cb_j1_significant_movement', 3),
      'No subsidence': (j1, 'cb_j1_no_subsidence', 4),
      'Subsidence repair': (j1, 'cb_j1_subsidence_repair', 5),
      'Subsidence investigate': (j1, 'cb_j1_subsidence_investigate', 6),
      'No dampness': (j1, 'cb_j1_no_dampness', 7),
      'Dampness repair': (j1, 'cb_j1_damp_repair', 8),
      'Dampness investigate': (j1, 'cb_j1_damp_investigate', 9),
      'No timber decay': (j1, 'cb_j1_no_timber_decay', 10),
      'Trees close': (j1, 'cb_j1_trees_close', 13),
      'Contamination radon': (j2, 'cb_j2_contamination_radon', 16),
      'Contamination landfill': (j2, 'cb_j2_contamination_landfill', 17),
      'Flooding': (j2, 'cb_j2_flooding', 18),
      'Cladding': (j3, 'cb_j3_cladding', 27),
    };
    statements.forEach((name, spec) {
      test('$name prints her sentence', () {
        expect(engine.buildPhrases(spec.$1, {spec.$2: 'true'}), [wording[spec.$3]]);
      });
    });

    test('Timber decay (investigate) and Infestation list the places she wrote', () {
      expect(
        engine.buildPhrases(j1, {'cb_j1_decay_investigate': 'true', 'j1_decay_staircase': 'true', 'j1_decay_basement': 'true'}).single,
        wording[11].replaceFirst('staircase timber/roof timber/garage/floor joists in the basement/other', 'staircase timber and floor joists in the basement'),
      );
      expect(
        engine.buildPhrases(j1, {'cb_j1_infestation': 'true', 'j1_woodworm_flooring': 'true', 'j1_woodworm_other': 'true', 'j1_woodworm_other_text': 'the shed'}).single,
        wording[12].replaceFirst('staircase timber/roof timber/flooring/garage/floor joists in the basement/other', 'flooring and the shed'),
      );
      expect(engine.buildPhrases(j1, {'cb_j1_decay_investigate': 'true'}), isEmpty);
    });

    test('J3 sentences she revised', () {
      expect(engine.buildPhrases(j3, {'cb_j3_stairs': 'true'}).join(' '), wording[23]);
      expect(engine.buildPhrases(j3, {'cb_j3_electrical': 'true'}).join(' '), wording[24]);
      expect(engine.buildPhrases(j3, {'cb_j3_gas': 'true'}).join(' '), wording[25]);
      expect(engine.buildPhrases(j3, {'cb_j3_mould': 'true'}).join(' '), wording[26]);
      expect(engine.buildPhrases(j3, {'cb_j3_asbestos': 'true'}), wording.sublist(28, 33));
      expect(engine.buildPhrases(j3, {'cb_j3_general': 'true'}), wording.sublist(33, 35));
      expect(engine.buildPhrases(j3, {'cb_j3_trip': 'true', 'j3t_uneven_paving': 'true', 'j3t_damaged_steps': 'true'}).single,
          wording[22].replaceFirst('uneven paving, damaged steps, raised thresholds, uneven floor surfaces, loose floor coverings, damaged decking, other', 'uneven paving and damaged steps'));
    });

    test('J4 sentences she revised', () {
      expect(engine.buildPhrases(j4, {'cb_x_j4_none': 'true'}), [wording[36]]);
      expect(engine.buildPhrases(j4, {'cb_airport': 'true'}), [wording[37]]);
      expect(engine.buildPhrases(j4, {'cb_train_station': 'true'}).single, wording[38].replaceFirst('a train station/train line/motorway/other', 'a train station'));
      expect(engine.buildPhrases(j4, {'cb_motorway': 'true'}).single, wording[38].replaceFirst('a train station/train line/motorway/other', 'a motorway'));
      expect(engine.buildPhrases(j4, {'cb_j4_noisy_other': 'true', 'cb_j4_noisy_other_text': 'a quarry'}).single,
          wording[38].replaceFirst('a train station/train line/motorway/other', 'a quarry'));
      expect(engine.buildPhrases('activity_risks_repair_or_improve', {'cb_repair_or_improve': 'true'}), wording.sublist(39, 41));
    });
  });

  group('About Property, second file of 12 Dec 2026 ("Surveyscriber Edit 11 Dec (1).docx")', () {
    final tree = jsonDecode(File('assets/property_inspection/inspection_tree.json').readAsStringSync()) as Map<String, dynamic>;
    final about = ((tree['sections'] as List).firstWhere((s) => (s as Map)['title'] == 'About Property') as Map)['nodes'] as List;
    List<String> fieldIds(String screen) =>
        [for (final f in ((about.firstWhere((n) => (n as Map)['id'] == screen) as Map)['fields'] as List)) (f as Map)['id'] as String];

    test('Facilities and Local Environment close About Property, after Road and Noisy Area, in the list and by order number', () {
      final last = about.sublist(about.length - 4).cast<Map>();
      expect(last.map((n) => n['id']), [
        'activity_property_private_road',
        'activity_property_is_noisy_area',
        'activity_property_facelities',
        'activity_property_local_environment',
      ]);
      final orders = last.map((n) => n['order'] as int).toList();
      expect(orders, [...orders]..sort());
      expect(orders.toSet().length, 4);
      expect(orders.first, greaterThan((about[about.length - 5] as Map)['order'] as int));
    });

    test('Local Environment no longer offers what Noisy Area has; the rest stays', () {
      final env = fieldIds('activity_property_local_environment');
      for (final gone in [
        'a4_lenv_0_railway_line',
        'a4_lenv_0_busy_road',
        'a4_lenv_0_commercial_premises',
        'a4_lenv_0_industrial_premises',
        'a4_lenv_0_public_house',
        'a4_lenv_0_school',
      ]) {
        expect(env, isNot(contains(gone)));
      }
      expect(env, containsAll(['a4_lenv_0_none', 'a4_lenv_0_susceptible_to_flooding', 'a4_lenv_0_electricity_substation', 'a4_lenv_0_overhead_power_lines', 'a4_lenv_0_pylons', 'a4_lenv_0_airport_flight_path', 'a4_lenv_0_other']));
      final noisy = fieldIds('activity_property_is_noisy_area');
      expect(noisy, containsAll(['a4_noise_0_train_lines_or_a_station', 'a4_noise_0_major_roads', 'a4_noise_0_commercial_premises', 'a4_noise_0_industrial_premises', 'a4_noise_0_schools']));
    });

    test('a survey saved with a removed tick still prints its sentence', () {
      final out = engine.buildPhrases('activity_property_local_environment', {'cb_a4_lenv': 'true', 'a4_lenv_0_railway_line': 'true', 'a4_lenv_0_public_house': 'true'}).join(' ').toLowerCase();
      expect(out, allOf(contains('railway line'), contains('public house')));
    });
  });
}
