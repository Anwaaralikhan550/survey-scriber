// Client answers of 1 Dec 2026 to the Valuation questions (Survey Scriber Edit Dec 1 2026.docx).
// docs/CLIENT-EDITS-DEC01-PLAN.md: one group per step.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final engine = ValuationPhraseEngine();
  final bankRaw = File('assets/property_valuation/phrase_texts.json').readAsStringSync();
  final templates = (jsonDecode(bankRaw) as Map<String, dynamic>)['templates'] as Map<String, dynamic>;

  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final nodes = {for (final sec in tree.sections) for (final n in sec.nodes) n.id: n};
  Set<String> fieldIds(String screen) => {for (final f in nodes[screen]!.fields) f.id};

  List<String> phrases(String screen, Map<String, String> a) => engine.buildPhrases(screen, a);

  group('S1 chimney stacks: one sentence', () {
    const screen = 'activity_outside_property_stacks';
    test('construction and appearance are one sentence', () {
      expect(
        phrases(screen, {'st_brick': 'true', 'actv_stack_appearance': 'original'}),
        ['Description: The chimney stack(s) are constructed of brick and some or all the stacks are original.'],
      );
      expect(
        phrases(screen, {'st_stone': 'true', 'actv_stack_appearance': 'rebuilt'}),
        ['Description: The chimney stack(s) are constructed of stone and some or all the stacks are rebuilt.'],
      );
      expect(
        phrases(screen, {'st_rendered_masonry': 'true', 'actv_stack_appearance': 'replaced'}),
        ['Description: The chimney stack(s) are constructed of rendered masonry and some or all the stacks are replaced.'],
      );
    });
    test('Other typed text goes in the list of the same sentence', () {
      final out = phrases(screen, {
        'st_brick': 'true',
        'st_other': 'true',
        'et_stack_other': 'slate',
        'actv_stack_appearance': 'original',
      });
      expect(out.first, 'Description: The chimney stack(s) are constructed of brick and slate and some or all the stacks are original.');
    });
    test('only one of the two chosen: its own sentence, as before', () {
      expect(phrases(screen, {'st_brick': 'true'}), ['Description: The chimney stack(s) are constructed of brick.']);
      expect(phrases(screen, {'actv_stack_appearance': 'original'}), ['Some or all the stacks are original.']);
    });
    test('switching the appearance sentence off in the portal leaves the construction sentence alone', () {
      final raw = jsonDecode(bankRaw) as Map<String, dynamic>;
      final t = raw['templates'] as Map<String, dynamic>;
      const key = 'VB.activity_outside_property_stacks.E1_STACK_APPEARANCE';
      t[key] = {...(t[key] as Map<String, dynamic>), 'text': ''};
      final off = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromJson(raw));
      expect(off.buildPhrases(screen, {'st_brick': 'true', 'actv_stack_appearance': 'original'}),
          ['Description: The chimney stack(s) are constructed of brick.']);
    });
  });

  group('S1 typos amended (client: "Amend")', () {
    test('no bank sentence keeps the old slips', () {
      final all = [for (final e in templates.entries) if ((e.value as Map)['retired'] != true) '${(e.value as Map)['text']}'];
      for (final slip in const [
        'roof covering appear in', 'roof appear in', 'non-standards for of', 'some lender may', 'metre readings',
        'Metre:', 'Gas metre:', 'lender or broker is recommended',
      ]) {
        expect(all.where((t) => t.contains(slip)), isEmpty, reason: slip);
      }
    });
    test('the amended sentences', () {
      expect(phrases('outside_property_about_roof_layout', {'actv_condition': 'Good'}),
          ['Condition: Where visible, the roof covering appears in good condition, consistent with its age and construction.']);
      expect(templates['VB.general_details.CONCRETE_ADVISORY']['text'],
          contains('some lenders may regard this as non-standard forms of construction'));
      expect(templates['VB.general_details.CONCRETE_ADVISORY']['text'], contains('lender or broker are recommended'));
    });
  });

  group('S1 Valuation and Completions: labels and order of the client samples', () {
    test('Valuation, Reinstatement cost, Higher Reinstatement cost', () {
      final out = phrases('valuation', {
        'et_purchase_price': '635000',
        'et_reinstatement_value': '635000',
        'cb_higher_reinstatement': 'true',
      });
      expect(out[0], "The valuation of £635,000 (Six Hundred and Thirty-Five Thousand Pounds) represents my professional opinion of the property's Market Value as at the valuation date and is supported by the comparable evidence considered.");
      expect(out[1], startsWith('Reinstatement cost: £635,000 (Six Hundred and Thirty Five Thousand Pounds). The reinstatement cost of your home represents'));
      expect(out[1], endsWith('to reconstruct the building to its current form.'));
      expect(out[2], 'Higher Reinstatement cost: The reinstatement cost exceeds the purchase price; this is not unusual and does not indicate an error.');
    });
  });

  group('S2 Weather: the client list', () {
    test('form list: dry, wet, overcast, cloudy, windy, snowing, other (+ typed text)', () {
      final f = nodes['general_details']!.fields.firstWhere((x) => x.id == 'actv_weather');
      expect(f.options, ['Dry', 'Wet', 'Overcast', 'Cloudy', 'Windy', 'Snowing', 'Other']);
      expect(fieldIds('general_details'), contains('actv_weather_other_text'));
    });
    test('every option prints the client sentence', () {
      for (final w in const ['Dry', 'Wet', 'Overcast', 'Cloudy', 'Windy', 'Snowing']) {
        expect(phrases('general_details', {'actv_weather': w}),
            ['Weather: At the time of my inspection, the weather was ${w.toLowerCase()}.'], reason: w);
      }
    });
    test('Other prints the typed words, and nothing when nothing is typed', () {
      expect(phrases('general_details', {'actv_weather': 'Other', 'actv_weather_other_text': 'foggy'}),
          ['Weather: At the time of my inspection, the weather was foggy.']);
      expect(phrases('general_details', {'actv_weather': 'Other'}), isEmpty);
    });
    test('surveys saved with the earlier list keep printing their word', () {
      expect(phrases('general_details', {'actv_weather': 'Sunny'}),
          ['Weather: At the time of my inspection, the weather was sunny.']);
      expect(phrases('general_details', {'actv_weather': 'Rainy'}),
          ['Weather: At the time of my inspection, the weather was rainy.']);
    });
  });

  group('S3 Main Walls: the nine wall types of the client list', () {
    const solid = 'activity_outside_property_main_walls_about_wall';
    const other = 'activity_outside_property_main_walls_about_wall__other';
    String desc(String type) => 'Description: The external walls of the building are constructed of $type walls.';
    test('the construction screens of the earlier form still print their description (surveys saved on them, the audit)', () {
      expect(phrases(solid, {'actv_condition': 'Good'}), [
        desc('solid brick'),
        'Condition: Where visible, the walls appear in good condition, consistent with their age and construction.',
      ]);
      expect(phrases('activity_outside_property_main_walls_about_wall__cavity_brick_wall', {'et_thickness': '270'}), [desc('cavity brick')]);
      expect(phrases('activity_outside_property_main_walls_about_wall__cavity_stud_wall', {'et_thickness': '120'}), [desc('timber frame')]);
      expect(phrases(solid, {'et_thickness': '230'}), [desc('solid brick')]);
    });
    test('Main Walls (3 Dec 2026: one screen) has the Construction type list with the client types and Other', () {
      expect(nodes.containsKey(solid), isFalse);
      expect(nodes.containsKey(other), isFalse);
      final f = nodes['activity_outside_property_main_walls']!.fields.firstWhere((x) => x.id == 'actv_wall_type');
      expect(f.options, containsAll(['Solid masonry', 'Cavity', 'Steel frame', 'Concrete', 'Precast concrete panels', 'Other']));
    });
    test('each type prints "constructed of <type> walls"', () {
      for (final t in const ['Solid masonry', 'Cavity', 'Steel frame', 'Concrete']) {
        expect(phrases(other, {'actv_wall_type': t}), [desc(t.toLowerCase())], reason: t);
      }
      // the client's list: "... concrete walls / precast concrete panels / other walls"
      expect(phrases(other, {'actv_wall_type': 'Precast concrete panels'}),
          ['Description: The external walls of the building are constructed of precast concrete panels.']);
      expect(phrases(other, {'actv_wall_type': 'Precast concrete panels', 'actv_condition': 'Poor'}).last,
          'Condition: Where visible, the walls appear in poor condition, consistent with their age and construction.');
    });
    test('Other prints the typed words; the condition follows the screen', () {
      expect(phrases(other, {'actv_wall_type': 'Other', 'actv_wall_type_other_text': 'glass curtain'}), [desc('glass curtain')]);
      expect(phrases(other, {'actv_wall_type': 'Other'}), isEmpty);
      expect(phrases(other, {'actv_wall_type': 'Steel frame', 'actv_condition': 'Fair'}), [
        desc('steel frame'),
        'Condition: Where visible, the walls appear in fair condition, consistent with their age and construction.',
      ]);
    });
    test('a survey saved with the typed construction type only keeps printing it', () {
      expect(phrases(other, {'other': 'rammed earth'}), [desc('rammed earth')]);
    });
  });

  group('S4 Heating: one Boiler sentence with the client list', () {
    const heating = 'activity_services_heating_about_heating';
    String boiler(String type, String place) => 'Boiler: The property is heated by $type that is installed in $place.';
    test('form: garden added; the separate heat pump and forced air location groups are gone', () {
      final ids = fieldIds(heating);
      expect(ids, contains('g4l_garden'));
      for (final gone in const ['g4f_loft', 'g4ai_kitchen', 'g4ae_front', 'g4gi_garage', 'label_heat_ashp_internal_loc']) {
        expect(ids, isNot(contains(gone)), reason: gone);
      }
      for (final kept in const ['cb_air_source_heat_pump', 'cb_forced_air', 'cb_ground_source_heat_pump', 'g4b_other_text', 'g4l_other_text']) {
        expect(ids, contains(kept), reason: kept);
      }
    });
    test('each type with each location', () {
      const types = {
        'g4b_combination_boiler': 'a combination boiler',
        'g4b_conventional_boiler': 'a conventional boiler',
        'g4b_oil_fired_boiler': 'an oil-fired boiler',
        'cb_air_source_heat_pump': 'an Air Source Heat Pump',
        'cb_forced_air': 'a Forced Air Heating',
        'cb_ground_source_heat_pump': 'a Ground Source Heat Pump',
      };
      const places = {
        'g4l_kitchen': 'the kitchen',
        'g4l_bedroom': 'the bedroom',
        'g4l_garage': 'the garage',
        'g4l_garden': 'the garden',
      };
      for (final t in types.entries) {
        for (final p in places.entries) {
          expect(phrases(heating, {t.key: 'true', p.key: 'true'}), [boiler(t.value, p.value)], reason: '${t.key} ${p.key}');
        }
      }
    });
    test('several types and places are joined, Other typed words come last', () {
      expect(
        phrases(heating, {
          'g4b_combination_boiler': 'true',
          'cb_air_source_heat_pump': 'true',
          'g4b_other': 'true',
          'g4b_other_text': 'Wood Burner',
          'g4l_kitchen': 'true',
          'g4l_other': 'true',
          'g4l_other_text': 'Annex',
        }),
        [boiler('a combination boiler, Air Source Heat Pump and wood burner', 'the kitchen and annex')],
      );
    });
    test('a type with no place, or a place with no type, prints no Boiler sentence', () {
      expect(phrases(heating, {'g4b_combination_boiler': 'true'}), isEmpty);
      expect(phrases(heating, {'g4l_kitchen': 'true'}), isEmpty);
    });
    test('the earlier boiler and place ticks keep their words', () {
      expect(phrases(heating, {'g4b_sealed_boiler_system': 'true', 'g4l_airing_cupboard': 'true'}),
          [boiler('a sealed boiler system', 'the airing cupboard')]);
      expect(phrases(heating, {'g4b_electrical_boiler': 'true', 'g4l_under_the_stairs': 'true', 'g4l_utility_room': 'true'}),
          [boiler('an electrical boiler', 'the utility room and under the stairs')]);
    });
    test('the old separate heat pump and forced air sentences are retired: kept for older phones, never printed here', () {
      for (final k in const ['G4_ASHP', 'G4_GSHP', 'G4_FORCED_AIR', 'G4_BOILER']) {
        expect(templates['VB.$heating.$k']['retired'], true, reason: k);
        expect(templates['VB.$heating.$k']['text'], isNotEmpty, reason: '$k keeps its text for the phones that still ask for it');
      }
      expect(phrases(heating, {'cb_air_source_heat_pump': 'true', 'g4ai_kitchen': 'true'}), isEmpty);
      expect(
        phrases(heating, {'cb_air_source_heat_pump': 'true', 'g4ai_kitchen': 'true', 'g4ae_front': 'true', 'cb_forced_air': 'true', 'g4f_loft': 'true', 'g4l_kitchen': 'true'}),
        [boiler('an Air Source Heat Pump and Forced Air Heating', 'the kitchen')],
      );
    });
    test('the sentence is bank wording: clearing it in the portal removes it', () {
      final raw = jsonDecode(bankRaw) as Map<String, dynamic>;
      final t = raw['templates'] as Map<String, dynamic>;
      const key = 'VB.$heating.BOILER_CLIENT';
      t[key] = {...(t[key] as Map<String, dynamic>), 'text': ''};
      final off = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromJson(raw));
      expect(off.buildPhrases(heating, {'g4b_combination_boiler': 'true', 'g4l_kitchen': 'true'}), isEmpty);
    });
  });

  group('S5 answers that need no change are pinned', () {
    test('Rainwater goods: the client list keeps concrete (uPVC/cast-iron/aluminium/steel/concrete/asbestos cement/other)', () {
      const screen = 'activity_outside_property_rwg_about';
      final ids = fieldIds(screen);
      for (final id in const ['rwg_pvc', 'cb_cast_iron', 'rwg_aluminium', 'rwg_steel', 'cb_concrete', 'cb_asbestos_cement', 'cb_other_697']) {
        expect(ids, contains(id), reason: id);
      }
      expect(phrases(screen, {'cb_concrete': 'true'}),
          ['Description: The rainwater goods comprise concrete gutters, downpipes, and associated fittings.']);
      expect(
        phrases(screen, {
          'rwg_pvc': 'true',
          'cb_cast_iron': 'true',
          'rwg_aluminium': 'true',
          'rwg_steel': 'true',
          'cb_concrete': 'true',
          'cb_asbestos_cement': 'true',
          'cb_other_697': 'true',
          'et_other_427': 'lead',
        }),
        ['Description: The rainwater goods comprise uPVC, cast iron, aluminium, steel, concrete, asbestos cement and lead gutters, downpipes, and associated fittings.'],
      );
    });
    test('Status is occupancy only; Finishes is its own sentence (floors included)', () {
      expect(phrases('general_details', {'actv_status': 'Occupied'}), ['Status: At the time of my inspection, the property was occupied.']);
      expect(phrases('general_details', {'actv_finishes': 'Unfurnished', 'actv_carpeted': 'Uncovered'}),
          ['At the time of the inspection, the property is unfurnished, and the floors are uncovered.']);
      expect(phrases('general_details', {'actv_finishes': 'Fully furnished', 'actv_carpeted': 'Fully'}),
          ['At the time of the inspection, the property is fully furnished, and the floors are fully covered.']);
      expect(phrases('general_details', {'actv_status': 'Vacant', 'actv_finishes': 'Partially furnished', 'actv_carpeted': 'Partially'}), [
        'Status: At the time of my inspection, the property was vacant.',
        'At the time of the inspection, the property is partly furnished, and the floors are partially covered.',
      ]);
    });
  });
}
