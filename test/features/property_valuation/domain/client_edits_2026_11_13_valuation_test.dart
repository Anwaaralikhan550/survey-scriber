// Client list "Valuation Feed back November 13" + handwritten note (14 Nov 2026): Valuation module.
// One group per locked step (V1..V16); see docs/VALUATION-NOV13-PROGRESS.md.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/legacy_answer_migration.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_answer_validator.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final engine = ValuationPhraseEngine();
  final tree = jsonDecode(File('assets/property_valuation/valuation_tree.json').readAsStringSync())
      as Map<String, dynamic>;
  // screen id -> field id -> field json
  final screens = <String, Map<String, Map<String, dynamic>>>{
    for (final s in tree['sections'] as List)
      for (final n in (s as Map)['nodes'] as List)
        (n as Map)['id'] as String: {
          for (final f in (n['fields'] as List? ?? const [])) (f as Map)['id'] as String: f.cast<String, dynamic>(),
        },
  };
  String say(String screen, Map<String, String> answers) => engine.buildPhrases(screen, answers).join(' ');

  group('V1 Estate type removed', () {
    test('the field is gone from General Details', () {
      expect(screens['general_details']!.keys, isNot(contains('actv_estate_type')));
    });
    test('an old Estate type answer prints nothing', () {
      final out = say('general_details', {'actv_estate_type': 'Ex Commercial', 'actv_type': 'House'});
      expect(out, isNot(contains('estate')));
      expect(out, isNot(contains('situated on')));
    });
  });

  group('V2 Property Type + bedrooms', () {
    const types = {
      'Detached house': 'a detached house',
      'Semi-detached house': 'a semi-detached house',
      'End-of-terrace house': 'an end-of-terrace house',
      'Mid-terrace house': 'a mid-terrace house',
      'Purpose-built flat': 'a purpose-built flat',
      'Converted flat': 'a converted flat',
      'Maisonette': 'a maisonette',
      'Bungalow': 'a bungalow',
      'Cottage': 'a cottage',
    };
    test('the dropdown offers exactly the client list, Other last, with a text box and Bedrooms', () {
      final f = screens['general_details']!;
      expect(f['actv_type']!['options'], [...types.keys, 'Other']);
      expect(f['actv_type_other_text']!['conditionalOn'], 'actv_type=Other');
      expect(f['actv_bedrooms']!['options'], ['One', 'Two', 'Three', 'Four', 'Five', 'Six or more']);
      for (final gone in ['actv_sub_type', 'actv_sub_type_other_text', 'actv_flat_type', 'actv_build_type']) {
        expect(f.keys, isNot(contains(gone)));
      }
    });
    test('every type prints its sentence, with and without bedrooms', () {
      types.forEach((value, words) {
        expect(say('general_details', {'actv_type': value}), 'Property type: The property is $words.', reason: value);
        expect(say('general_details', {'actv_type': value, 'actv_bedrooms': 'Three'}),
            'Property type: The property is $words with three bedrooms.', reason: value);
      });
    });
    test('every bedroom option', () {
      expect(say('general_details', {'actv_type': 'Bungalow', 'actv_bedrooms': 'One'}), 'Property type: The property is a bungalow with one bedroom.');
      expect(say('general_details', {'actv_type': 'Bungalow', 'actv_bedrooms': 'Two'}), 'Property type: The property is a bungalow with two bedrooms.');
      expect(say('general_details', {'actv_type': 'Bungalow', 'actv_bedrooms': 'Four'}), 'Property type: The property is a bungalow with four bedrooms.');
      expect(say('general_details', {'actv_type': 'Bungalow', 'actv_bedrooms': 'Five'}), 'Property type: The property is a bungalow with five bedrooms.');
      expect(say('general_details', {'actv_type': 'Bungalow', 'actv_bedrooms': 'Six or more'}), 'Property type: The property is a bungalow with six or more bedrooms.');
    });
    test('Other prints the typed words, nothing typed prints nothing', () {
      expect(say('general_details', {'actv_type': 'Other', 'actv_type_other_text': 'chalet', 'actv_bedrooms': 'Two'}),
          'Property type: The property is a chalet with two bedrooms.');
      expect(say('general_details', {'actv_type': 'Other', 'actv_bedrooms': 'Two'}), isNot(contains('The property is')));
    });
    test('flat-only fields show for the three flat types only', () {
      const flat = 'actv_type=Purpose-built flat|actv_type=Converted flat|actv_type=Maisonette';
      for (final id in ['et_no_of_floors_in_block', 'et_no_of_units_in_block', 'et_which_floor_is_flat_on', 'cb_mixed_use', 'cb_lift',
        'et_service_charge', 'cb_satisfactory_access', 'et_other_comments', 'cb_management_satisfactory', 'et_ground_rent']) {
        expect(screens['general_details']![id]!['conditionalOn'], flat, reason: id);
      }
    });
    test('older surveys: what maps moves to the new option, the rest keeps the old wording', () {
      Map<String, String> m(Map<String, String> a) => migrateLegacyAnswers('general_details', a);
      expect(m({'actv_type': 'House', 'actv_sub_type': 'Semi'})['actv_type'], 'Semi-detached house');
      expect(m({'actv_type': 'House', 'actv_sub_type': 'Detached'})['actv_type'], 'Detached house');
      expect(m({'actv_type': 'House', 'actv_sub_type': 'End'})['actv_type'], 'End-of-terrace house');
      expect(m({'actv_type': 'House', 'actv_sub_type': 'Mid'})['actv_type'], 'Mid-terrace house');
      expect(m({'actv_type': 'Flat', 'actv_flat_type': 'Maisonette', 'actv_build_type': 'Conversion'})['actv_type'], 'Maisonette');
      expect(m({'actv_type': 'Flat', 'actv_flat_type': 'Flat', 'actv_build_type': 'Purpose built'})['actv_type'], 'Purpose-built flat');
      expect(m({'actv_type': 'Flat', 'actv_build_type': 'Conversion'})['actv_type'], 'Converted flat');
      expect(m({'actv_type': 'House', 'actv_sub_type': 'Semi'}).containsKey('actv_sub_type'), isFalse);
      // not mappable: untouched
      final plain = {'actv_type': 'House', 'actv_sub_type': 'Terrace'};
      expect(m(plain), plain);
      expect(say('general_details', plain), 'The property is a terraced house.');
      expect(say('general_details', {'actv_type': 'Flat'}), 'The property is a flat.');
      expect(say('general_details', {'actv_type': 'Bungalow', 'actv_sub_type': 'Detached'}), 'The property is a detached bungalow.');
    });
  });

  group('V3 Construction', () {
    const ticks = {
      'cb_c_masonry': 'traditional masonry',
      'cb_c_solid': 'solid wall',
      'cb_c_cavity': 'cavity wall',
      'cb_c_timber': 'timber frame',
      'cb_c_steel': 'steel frame',
      'cb_c_concrete': 'concrete wall',
      'cb_c_precast': 'precast concrete panels',
      'cb_c_system': 'system-built',
    };
    test('the screen offers exactly the client list, in his order, with Other + text box', () {
      final f = screens['general_details']!;
      final ids = f.keys.toList();
      final from = ids.indexOf('cb_c_masonry');
      expect(ids.sublist(from, from + 10),
          [...ticks.keys, 'cb_c_other', 'et_c_other_text']);
      expect([for (final k in ticks.keys) f[k]!['label']], ticks.values.toList());
      expect(f['cb_c_other']!['label'], 'other construction');
      for (final old in ['cb_non_traditional_construction', 'cb_LPS', 'cb_concrete', 'cb_steel', 'cb_timber', 'cb_modular', 'et_system_type']) {
        expect(f.keys, isNot(contains(old)));
      }
    });
    test('each tick on its own prints the client sentence', () {
      ticks.forEach((id, words) {
        final out = say('general_details', {id: 'true'});
        final sentence = 'Type: The property is believed to be built using $words construction.';
        // Concrete and precast concrete also print the client's lender advisory after the sentence.
        if (id == 'cb_c_concrete' || id == 'cb_c_precast') {
          expect(out, startsWith('$sentence Concrete/Precast Concrete Walls: '), reason: id);
        } else {
          expect(out, sentence, reason: id);
        }
      });
    });
    test('several ticks are joined in the client order', () {
      expect(say('general_details', {'cb_c_cavity': 'true', 'cb_c_masonry': 'true'}),
          'Type: The property is believed to be built using traditional masonry and cavity wall construction.');
      expect(say('general_details', {for (final k in ticks.keys) k: 'true'}),
          startsWith('Type: The property is believed to be built using traditional masonry, solid wall, cavity wall, timber frame, steel frame, concrete wall, precast concrete panels and system-built construction. Concrete/Precast Concrete Walls: '));
    });
    test('Other prints the typed words, nothing typed prints nothing', () {
      expect(say('general_details', {'cb_c_other': 'true', 'et_c_other_text': 'Stone rubble'}),
          'Type: The property is believed to be built using stone rubble construction.');
      expect(say('general_details', {'cb_c_other': 'true'}), isNot(contains('built using')));
      expect(say('general_details', {'cb_c_solid': 'true', 'cb_c_other': 'true', 'et_c_other_text': 'cob'}),
          'Type: The property is believed to be built using solid wall and cob construction.');
    });
    test('Other without text is refused by the validator', () {
      expect(ValuationAnswerValidator.validateScreen('general_details', {'cb_c_other': 'true'}),
          contains('Provide a description when Other construction is selected.'));
      expect(ValuationAnswerValidator.validateScreen('general_details', {'cb_c_other': 'true', 'et_c_other_text': 'cob'}), isEmpty);
    });
    test('surveys saved with the earlier ticks keep their wording', () {
      expect(say('general_details', {'cb_non_traditional_construction': 'true', 'cb_concrete': 'true'}),
          startsWith('The property incorporates non-traditional construction including pre-cast reinforced concrete (PRC) and concrete.'));
    });
  });

  group('V4 Year Built, V5 Extension, V6 Listed Building', () {
    test('V4 the entered year prints the client sentence', () {
      expect(say('general_details', {'et_age': '1968'}), 'Year built: The property is understood to have been built in 1968.');
    });
    test('V4 every period option, and unknown', () {
      final f = screens['general_details']!['actv_year_band']!;
      expect(f['options'], ['Pre-1900', '1900–1929', '1930–1949', '1950–1969', '1970–1989', '1990–2009', '2010 onwards', 'Exact construction date unknown']);
      for (final b in (f['options'] as List).take(7)) {
        expect(say('general_details', {'actv_year_band': b as String}), 'Year built: The property is understood to have been built in $b.', reason: b);
      }
      expect(say('general_details', {'actv_year_band': 'Exact construction date unknown'}), 'Year built: The exact construction date is unknown.');
    });
    test('V4 a year entered wins over the period', () {
      expect(say('general_details', {'et_age': '1975', 'actv_year_band': 'Pre-1900'}), 'Year built: The property is understood to have been built in 1975.');
    });
    test('V5 Extension ticks in the client order, joined', () {
      const ids = {'cb_ext_side': 'side', 'cb_ext_rear': 'rear', 'cb_ext_front': 'front', 'cb_ext_single': 'single-storey', 'cb_ext_two': 'two-storey', 'cb_ext_roof': 'roof', 'cb_ext_loft': 'loft'};
      final f = screens['general_details']!;
      expect([for (final k in ids.keys) f[k]!['label']], ids.values.toList());
      ids.forEach((id, w) => expect(say('general_details', {id: 'true'}), 'Extended: The property has been extended to provide $w accommodation.', reason: id));
      expect(say('general_details', {'cb_ext_loft': 'true', 'cb_ext_rear': 'true', 'cb_ext_single': 'true'}),
          'Extended: The property has been extended to provide rear, single-storey and loft accommodation.');
    });
    test('V5 the field is labelled Age of Extension (Date of Extension); since 17 Nov it prints inside the Extension sentence', () {
      expect(screens['general_details']!['et_age_extension']!['label'], 'Age of Extension (Date of Extension)');
      expect(say('general_details', {'et_age_extension': '1995'}), 'Extended: The property has been extended in 1995.');
    });
    test('V6 Listed Building prints the client sentence only', () {
      expect(say('general_details', {'cb_is_listed_building': 'true'}), 'Listed building: The property is understood to be a listed building. Where the property is listed, your legal adviser should advise you regarding the implications for future alterations, repairs, and maintenance.');
      expect(say('general_details', {}), isEmpty);
    });
  });

  group('V7 New Build Property removed', () {
    test('the screen is gone from the tree', () {
      expect(screens.keys, isNot(contains('new_build_property')));
    });
    test('answers saved on it do not block the export', () {
      final all = {
        'new_build_property': {'actv_warranty': 'Other'},
        'general_details': {'actv_type': 'Bungalow'},
      };
      final live = screens.keys.toSet();
      expect(ValuationAnswerValidator.validateSurvey(all, liveScreens: live), isEmpty);
    });
    test('the engine prints nothing for the removed screen', () {
      expect(say('new_build_property', {'et_builder_name': 'Acme', 'actv_work_stage': 'Complete'}), isEmpty);
    });
  });

  group('V8 Accommodation like Inspection, Parking Locations removed', () {
    test('seven floor screens whose fields and labels equal the Inspection floor screens', () {
      final insp = jsonDecode(File('assets/property_inspection/inspection_tree.json').readAsStringSync()) as Map<String, dynamic>;
      final inspNodes = {
        for (final sec in insp['sections'] as List)
          for (final n in (sec as Map)['nodes'] as List) (n as Map)['id'] as String: n,
      };
      final nodes = {
        for (final sec in tree['sections'] as List)
          for (final n in (sec as Map)['nodes'] as List) (n as Map)['id'] as String: n,
      };
      final floors = [
        'activity_no_of_rooms', 'activity_no_of_rooms__ground', 'activity_no_of_rooms__first', 'activity_no_of_rooms__second',
        'activity_no_of_rooms__third', 'activity_no_of_rooms__other', 'activity_no_of_rooms__roof_space',
      ];
      for (final id in floors) {
        List<List<Object?>> sig(Map n) => [for (final f in n['fields'] as List) [(f as Map)['label'], f['type']]];
        expect(sig(nodes[id]!), sig(inspNodes[id]!), reason: id);
        expect(nodes[id]!['parentId'], 'activity_no_of_room_on_each_floor', reason: id);
      }
      expect(nodes['activity_no_of_room_on_each_floor']!['title'], 'Accommodation');
      expect(screens.keys, isNot(contains('no_of_rooms')));
    });
    test('Parking Location is gone and prints nothing', () {
      expect(screens['accommodation_summary']!.keys, isNot(contains('actv_parking_location')));
      expect(say('accommodation_summary', {'cb_single': 'true', 'actv_parking_location': 'Onsite'}),
          isNot(contains('parking provision')));
      expect(say('accommodation_summary', {'cb_single': 'true'}), 'Garage: The property comes with a single garage.');
    });
  });

  group('V9 Location & Amenities and Road removed', () {
    test('both screens are gone from the tree', () {
      expect(screens.keys, isNot(contains('location_amenities')));
      expect(screens.keys, isNot(contains('road')));
    });
    test('answers saved on them print nothing and do not block the export', () {
      expect(say('location_amenities', {'actv_location': 'Town', 'cb_local_amenities': 'true'}), isEmpty);
      expect(say('road', {'cb_adopted': 'true', 'cb_made': 'true'}), isEmpty);
      final all = {
        'road': {'cb_made': 'true', 'cb_unmade': 'true'},
        'location_amenities': {'actv_location': 'Other'},
      };
      expect(ValuationAnswerValidator.validateSurvey(all, liveScreens: screens.keys.toSet()), isEmpty);
    });
  });

  group('V10 Standardised Condition: good, reasonable, fair, poor, very poor', () {
    const five = ['Good', 'Reasonable', 'Fair', 'Poor', 'Very poor'];
    final condIds = [
      for (final e in screens.entries)
        for (final f in e.value.entries)
          if (f.value['label'] == 'Condition' && f.value['type'] == 'dropdown') f.key,
    ];
    // The Valuation screens with a condition list of their own name it actv_condition_<screen> (the Flat Roof of Roof Covering
    // carries the Inspection list under the id actv_condition_flat).
    bool ownList(String id) => id.startsWith('actv_condition_') && id != 'actv_condition_flat';
    String screenOf(String field) => screens.entries.firstWhere((e) => e.value.containsKey(field)).key;
    test('all 14 Condition dropdowns carry exactly the client list (Floor one block in V11, Kitchen in V13; 3 Dec: six screens left the form, four wall screens are one Main Walls, Pitched and Mansard one roof; 5 Dec: Flashings left the form; 7 Dec: the conditions of the damp proof course, the sub floor vents and the dampness left)', () {
      expect(condIds, hasLength(14));
      for (final id in condIds) {
        expect(screens[screenOf(id)]![id]!['options'], five, reason: id);
      }
    });
    test('the Notes box of each shows for Fair, Poor and Very poor', () {
      for (final id in condIds) {
        final screen = screenOf(id);
        final notes = screens[screen]!.values.where((f) => (f['conditionalOn'] as String? ?? '').startsWith('$id='));
        // 30 Nov 2026: the screens imported from Inspection follow the client file and have no Notes box. The Valuation
        // screens with a condition list of their own name it actv_condition_<screen>, also when a screen holds them (3 Dec).
        if (ownList(id)) {
          expect(notes, hasLength(1), reason: id);
          expect(notes.single['conditionalOn'], '$id=Fair|$id=Poor|$id=Very poor', reason: id);
        } else {
          expect(notes, isEmpty, reason: id);
        }
      }
    });
    test('every screen prints a sentence for every option', () {
      for (final id in condIds) {
        final screen = screenOf(id);
        if (screen == 'val_decorations_ext') continue; // own client sentence, tested in V11
        if (!ownList(id)) {
          // imported screens: the client sentence names the chosen word
          for (final c in ['Good', 'Reasonable', 'Fair', 'Poor', 'Very poor']) {
            expect(say(screen, {id: c}), contains('appear${screen == 'activity_inside_property_about_roof_structure' || screen == 'outside_property_roof_covering' ? 's' : ''} in ${c.toLowerCase()} condition'),
                reason: '$screen $id $c');
          }
          continue;
        }
        for (final entry in {
          'Good': 'considered good',
          'Reasonable': 'considered reasonable',
          'Poor': 'considered unsatisfactory and remedial work is necessary',
          'Fair': 'assessed as fair',
          'Very poor': 'assessed as very poor',
        }.entries) {
          expect(say(screen, {id: entry.key}), contains(entry.value), reason: '$screen $id ${entry.key}');
        }
      }
    });
    test('typed notes print for Fair, Poor and Very poor but not for Good or Reasonable', () {
      const id = 'actv_condition_chimney';
      const notesId = 'et_notes_chimney';
      for (final c in ['Fair', 'Poor', 'Very poor']) {
        expect(say('val_chimney_stacks', {id: c, notesId: 'cracked pots'}), contains('Cracked pots'), reason: c);
      }
      for (final c in ['Good', 'Reasonable']) {
        expect(say('val_chimney_stacks', {id: c, notesId: 'cracked pots'}), isNot(contains('Cracked pots')), reason: c);
      }
    });
    test('surveys saved with Satisfactory / Unsatisfactory keep their wording', () {
      expect(say('val_chimney_stacks', {'actv_condition_chimney': 'Satisfactory'}), contains('considered satisfactory'));
      expect(say('val_chimney_stacks', {'actv_condition_chimney': 'Unsatisfactory', 'et_notes_chimney': 'loose'}),
          allOf(contains('considered unsatisfactory and remedial work is necessary'), contains('Loose')));
    });
  });

  group('V11 Outside Property: the client sentences', () {
    List<String> labelsOf(String screen, String from, String to) {
      final f = screens[kValuationHeldBy[screen] ?? screen]!;
      final ids = f.keys.toList();
      return [for (final id in ids.sublist(ids.indexOf(from), ids.indexOf(to) + 1)) f[id]!['label'] as String];
    }

    test('Roof: the client list in his order, one sentence per tick', () {
      // 30 Nov: the screen is gone from the tree (Inspection roof covering screens replace it); old answers keep printing.
      expect(screens.keys, isNot(contains('val_pitched_roof')));
      const words = {
        'cb_r_clay': 'clay tiles', 'cb_r_concrete': 'concrete tiles', 'cb_r_natural': 'natural slate',
        'cb_r_artificial': 'artificial slate', 'cb_r_fibre': 'fibre cement slates', 'cb_r_metal': 'metal sheeting',
        'cb_r_felt': 'mineral felt', 'cb_r_rubber': 'rubber membrane', 'cb_r_single': 'single-ply membrane',
      };
      words.forEach((id, w) => expect(say('val_pitched_roof', {id: 'true'}), 'The roof covering is formed in $w.', reason: id));
      expect(say('val_pitched_roof', {'cb_r_clay': 'true', 'cb_r_metal': 'true', 'cb_r_other': 'true', 'et_r_other_text': 'Copper'}),
          'The roof covering is formed in clay tiles, metal sheeting and copper.');
      expect(say('val_pitched_roof', {'cb_r_other': 'true'}), isEmpty);
      expect(say('val_pitched_roof', {'cb_r_clay': 'true', 'actv_condition_pitched_roof': 'Reasonable'}),
          startsWith('The roof covering is formed in clay tiles. The pitched roof covering is considered reasonable'));
    });
    test('Roof: surveys saved with the earlier ticks keep their sentence', () {
      expect(say('val_pitched_roof', {'cb_tile': 'true'}), startsWith('The main roof is of pitched construction, covered with tile materials'));
    });

    test('Rainwater Goods', () {
      // 30 Nov: the screen is gone from the tree; old answers keep printing ("and associated fittings" is fixed text).
      expect(screens.keys, isNot(contains('val_rainwater_goods')));
      expect(say('val_rainwater_goods', {'cb_rw_pvc': 'true'}), 'The rainwater goods comprise PVC, and associated fittings.');
      expect(say('val_rainwater_goods', {'cb_rw_cast': 'true', 'cb_rw_gutters': 'true', 'cb_rw_down': 'true'}),
          'The rainwater goods comprise cast iron, gutters, downpipes, and associated fittings.');
      expect(say('val_rainwater_goods', {'cb_rw_asbestos': 'true'}),
          'The rainwater goods comprise asbestos cement, and associated fittings.');
      expect(say('val_rainwater_goods', {'cb_rw_other': 'true', 'et_rw_other_text': 'Lead', 'cb_rw_hoppers': 'true'}),
          'The rainwater goods comprise lead, hoppers, and associated fittings.');
    });

    test('Chimney', () {
      expect(say('val_chimney_stacks', {'cb_ch_brick': 'true'}), 'The property is installed with chimney stack(s) of brick construction.');
      expect(say('val_chimney_stacks', {'cb_ch_stone': 'true', 'cb_ch_rendered': 'true', 'cb_ch_original': 'true'}),
          'The property is installed with chimney stack(s) of stone and rendered masonry construction and the chimney stack(s) appear original.');
      expect(say('val_chimney_stacks', {'cb_ch_other': 'true', 'et_ch_other_text': 'Concrete block', 'cb_ch_rebuilt': 'true'}),
          'The property is installed with chimney stack(s) of concrete block construction and the chimney stack(s) appear rebuilt.');
      expect(say('val_chimney_stacks', {'cb_ch_replaced': 'true'}), 'The chimney stack(s) appear replaced.');
    });

    test('Main Walls', () {
      expect(screens.keys, isNot(contains('val_walls_type')));
      expect(say('val_walls_type', {'cb_w_cavity': 'true'}), 'External walls: The external walls are constructed of cavity brick.');
      expect(say('val_walls_type', {'cb_w_solid': 'true', 'cb_w_rendered': 'true', 'cb_w_other': 'true', 'et_w_other_text': 'cob'}),
          'External walls: The external walls are constructed of solid brick, rendered masonry and cob.');
    });

    test('Windows', () {
      expect(screens.keys, isNot(contains('val_external_joinery')));
      expect(say('val_external_joinery', {'cb_wn_pvcu': 'true'}), 'The windows are formed of PVCu.');
      expect(say('val_external_joinery', {'cb_wn_replacement': 'true', 'cb_wn_pvcu': 'true', 'cb_wn_timber': 'true'}),
          'The windows are formed of replacement PVCu and timber.');
      expect(say('val_external_joinery', {'cb_wn_composite': 'true', 'cb_wn_other': 'true', 'et_wn_other_text': 'steel'}),
          'The windows are formed of composite and steel.');
    });

    test('External Decorations/finishes', () {
      for (final c in ['Good', 'Reasonable', 'Fair', 'Poor', 'Very poor']) {
        expect(say('val_decorations_ext', {'actv_condition_dec_ext': c}),
            'Where visible, the walls appear in ${c.toLowerCase()} condition, consistent with their age and type of construction.');
      }
      expect(say('val_decorations_ext', {'actv_condition_dec_ext': 'Poor', 'et_notes_dec_ext': 'flaking'}), endsWith('Flaking'));
      expect(screens['val_decorations_ext']!.keys, isNot(contains('cb_paint_de')));
      expect(say('val_decorations_ext', {'cb_paint_de': 'true', 'actv_condition_dec_ext': 'Satisfactory'}),
          startsWith('The external decorations comprise paint finishes.'));
    });

    test('Floor', () {
      expect(labelsOf('val_floor_ext', 'cb_f_concrete', 'cb_f_other'), ['solid concrete', 'suspended timber', 'beam and block', 'other construction']);
      expect(screens['val_floor_ext']!.keys, isNot(contains('actv_condition_upper_floor')));
      expect(say('val_floor_ext', {'cb_f_concrete': 'true'}), 'Floors are of solid concrete.');
      expect(say('val_floor_ext', {'cb_f_timber': 'true', 'cb_f_beam': 'true', 'actv_condition_floor_ext': 'Good'}),
          startsWith('Floors are of suspended timber and beam and block. The floors are considered good'));
      expect(say('val_floor_ext', {'cb_f_other': 'true', 'et_f_other_text': 'Stone flags'}), 'Floors are of stone flags.');
      expect(say('val_floor_ext', {'cb_solid_gf': 'true'}), startsWith('The ground floor is of solid concrete construction.'));
    });

    test('Garage: off the form (client, 3 Dec, it is in Accommodation); surveys that already hold garage answers keep their sentences', () {
      expect(screens.keys, isNot(contains('val_garage')));
      expect(say('val_garage', {'cb_g_block': 'true'}), 'The property incorporates a garage in a block of garages.');
      expect(say('val_garage', {'cb_g_attached': 'true'}), 'The property incorporates an attached garage.');
      expect(say('val_garage', {'cb_g_detached': 'true'}), 'The property incorporates a detached garage.');
      expect(say('val_garage', {'cb_g_integral': 'true'}), 'The property incorporates an integral garage.');
      expect(say('val_garage', {'cb_g_croft': 'true'}), 'The property incorporates an under croft garage.');
      expect(say('val_garage', {'cb_g_other': 'true', 'et_g_other_text': 'Linked'}), 'The property incorporates a linked garage(s).');
      expect(say('val_garage', {'actv_garage_type': 'Detached', 'actv_number_of_garage': 'Double'}),
          startsWith('The property includes a double detached garage'));
    });

    test('Outbuilding: off the form (client, 3 Dec, it is in Accommodation); surveys that already hold answers keep their sentences', () {
      expect(screens.keys, isNot(contains('val_outbuildings')));
      expect(say('val_outbuildings', {'cb_o_shed': 'true'}), 'The property incorporates a large shed.');
      expect(say('val_outbuildings', {'cb_o_annex': 'true', 'cb_o_office': 'true', 'cb_o_studio': 'true'}),
          'The property incorporates an annex, an office and a studio.');
      expect(say('val_outbuildings', {'cb_o_other': 'true', 'et_o_other_text': 'Gazebo'}), 'The property incorporates a gazebo.');
      expect(say('val_outbuildings', {'et_outbuilding_describe': 'Summer house'}), startsWith('The property includes outbuildings comprising Summer house.'));
    });
  });

  group('V12 Flat Roof and Main Wall (handwritten note)', () {
    test('Flat Roof has no Partial View and no Visibility Condition', () {
      final f = screens['outside_property_roof_covering']!.keys;
      for (final gone in ['cb_partial_view_fr', 'actv_visibility_condition_fr', 'et_visibility_notes_fr']) {
        expect(f, isNot(contains(gone)));
      }
      expect(say('val_flat_roof', {'cb_partial_view_fr': 'true', 'actv_visibility_condition_fr': 'Unsatisfactory', 'et_visibility_notes_fr': 'x'}), isEmpty);
    });
    test('Flat Roof still prints its material and condition', () {
      expect(say('val_flat_roof', {'cb_felt_fr': 'true', 'actv_condition_flat_roof': 'Good'}),
          allOf(startsWith('The flat roof covering is of mineral felt construction.'), contains('The flat roof covering is considered good')));
    });
    test('Main Wall Building movement: none / minor movement / significant movement', () {
      expect(say('val_walls_type', {'actv_building_movement': 'None'}),
          'A careful examination was made of all accessible wall surfaces for evidence of structural movement, including cracking, distortion, bulging, or displacement of masonry.');
      expect(say('val_walls_type', {'actv_building_movement': 'Minor movement'}), contains('Evidence of building movement was noted: minor movement.'));
      expect(say('val_walls_type', {'actv_building_movement': 'Significant movement'}), contains('Evidence of building movement was noted: significant movement.'));
    });
    test('older answers (Structural Movement, Underpinning) still print', () {
      expect(say('val_walls_type', {'actv_building_movement': 'Underpinning'}), contains('Evidence of building movement was noted: underpinning.'));
    });
  });

  group('V13 Inside Property: the client sentences', () {
    List<String> labelsOf(String screen, String from, String to) {
      final f = screens[kValuationHeldBy[screen] ?? screen]!;
      final ids = f.keys.toList();
      return [for (final id in ids.sublist(ids.indexOf(from), ids.indexOf(to) + 1)) f[id]!['label'] as String];
    }

    test('Roof Space', () {
      expect(screens.keys, isNot(contains('val_roof_space')));
      expect(say('val_roof_space', {'cb_rs_timber': 'true'}), 'The roof structure is formed in traditional cut timber.');
      expect(say('val_roof_space', {'cb_rs_trussed': 'true', 'cb_rs_steel': 'true'}), 'The roof structure is formed in prefabricated trussed rafters and steel.');
      expect(say('val_roof_space', {'cb_rs_other': 'true', 'et_rs_other_text': 'Green oak'}), 'The roof structure is formed in green oak.');
      expect(say('val_roof_space', {'cb_trussed': 'true'}), startsWith('The roof space was entered and inspected where accessible.'));
    });

    test('Walls', () {
      expect(screens.keys, isNot(contains('val_walls_internal')));
      expect(say('val_walls_internal', {'cb_wi_masonry': 'true'}), 'The walls are formed in solid masonry.');
      expect(say('val_walls_internal', {'cb_wi_stud': 'true', 'cb_wi_lath': 'true'}), 'The walls are formed in timber stud partitions and lath and plaster.');
      expect(say('val_walls_internal', {'cb_wi_other': 'true', 'et_wi_other_text': 'Brick nogging'}), 'The walls are formed in brick nogging.');
      expect(say('val_walls_internal', {'cb_solid_wi': 'true'}), startsWith('The internal walls and partitions are of solid construction.'));
    });

    test('Bathroom is off the form (client, 3 Dec); Kitchen moved into Built In Fittings, Internal Fittings is gone', () {
      expect(screens.keys, contains('activity_in_side_property_built_in_fittings'));
      expect(screens.keys, isNot(contains('val_bathroom')));
      expect(screens.keys, isNot(contains('val_kitchen')));
      expect(screens.keys, isNot(contains('val_internal_fittings')));
    });

    test('Kitchen worktops', () {
      expect(say('val_kitchen', {'cb_k_loc_kitchen': 'true', 'cb_k_laminate': 'true'}), 'The kitchen worktops comprise laminate particle board.');
      expect(say('val_kitchen', {'cb_k_loc_kitchen': 'true', 'cb_k_loc_utility': 'true', 'cb_k_granite': 'true', 'cb_k_quartz': 'true'}),
          'The kitchen and utility room worktops comprise granite and quartz.');
      expect(say('val_kitchen', {'cb_k_loc_other': 'true', 'et_k_loc_other_text': 'pantry', 'cb_k_marble': 'true'}), 'The pantry worktops comprise marble.');
      expect(say('val_kitchen', {'cb_k_other': 'true', 'et_k_other_text': 'Slate', 'cb_k_loc_kitchen': 'true'}), 'The kitchen worktops comprise slate.');
      expect(say('val_kitchen', {'cb_k_steel': 'true', 'actv_condition_kitchen': 'Fair', 'et_notes_kitchen': 'chipped'}),
          allOf(startsWith('The worktops comprise steel.'), contains('The kitchen has been assessed as fair.'), endsWith('Chipped')));
    });

    test('Bathroom: surveys that already hold bathroom answers keep their sentences', () {
      expect(say('val_bathroom', {'cb_b_family': 'true'}), 'The property incorporates family bathroom(s).');
      expect(say('val_bathroom', {'cb_b_shower': 'true', 'cb_b_ensuite_bath': 'true', 'cb_b_toilet': 'true'}),
          'The property incorporates shower room(s), ensuite bathroom(s) and separate toilet(s).');
      expect(say('val_bathroom', {'cb_b_other': 'true', 'et_b_other_text': 'wet room'}), 'The property incorporates wet room.');
      expect(say('val_bathroom', {'cb_b_utility': 'true', 'actv_condition_bathroom': 'Good'}),
          startsWith('The property incorporates utility room. The bathroom is considered good'));
    });

    test('Damp: locations and Damp Source only with Damp Found', () {
      expect(labelsOf('val_damp_meter', 'cb_dw_lounge', 'cb_dw_other'), ['lounge', 'dining room', 'bedroom', 'kitchen', 'bathroom', 'other']);
      expect(labelsOf('val_damp_meter', 'cb_ds_rainwater', 'cb_ds_other'),
          ['defective rainwater goods', 'blocked gullies', 'leaking pipework', 'bridged damp-proof course', 'other']);
      for (final id in ['cb_dw_lounge', 'cb_ds_rainwater']) {
        expect(screens[kValuationHeldBy['val_damp_meter']]![id]!['conditionalOn'], 'actv_damp_meter=Damp Found');
      }
      expect(say('val_damp_meter', {'actv_damp_meter': 'Damp Found', 'cb_dw_lounge': 'true', 'cb_dw_bathroom': 'true'}),
          'Elevated moisture readings were recorded to sections of the wall surfaces in lounge and bathroom.');
      expect(say('val_damp_meter', {'actv_damp_meter': 'Damp Found', 'cb_dw_other': 'true', 'et_dw_other_text': 'hall'}),
          'Elevated moisture readings were recorded to sections of the wall surfaces in hall.');
      expect(say('val_damp_meter', {'actv_damp_meter': 'Damp Found', 'cb_ds_rainwater': 'true', 'cb_ds_dpc': 'true'}),
          allOf(contains('Elevated moisture levels were detected.'), contains('Dampness is suspected to be caused by defective rainwater goods and bridged damp-proof course.')));
      expect(say('val_damp_meter', {'actv_damp_meter': 'Damp Found', 'cb_ds_other': 'true', 'et_ds_other_text': 'condensation', 'cb_dw_kitchen': 'true'}),
          'Elevated moisture readings were recorded to sections of the wall surfaces in kitchen. Dampness is suspected to be caused by condensation.');
      // 7 Dec 2026 (client: "incorrect sentence for damp not found, see phrase from inspection")
      expect(say('val_damp_meter', {'actv_damp_meter': 'Damp Not Found'}), 'No Damp: Random moisture readings were taken to accessible wall surfaces using a hand-held electronic moisture meter. No elevated moisture readings were recorded at the time of inspection.');
      expect(say('val_damp_meter', {'actv_damp_meter': 'Damp Found', 'et_damp_found': 'bathroom'}), contains('Elevated readings were noted at bathroom.'));
    });
  });

  group('V14 Services: the client sentences', () {
    List<String> labelsOf(String screen, String from, String to) {
      final f = screens[kValuationHeldBy[screen] ?? screen]!;
      final ids = f.keys.toList();
      return [for (final id in ids.sublist(ids.indexOf(from), ids.indexOf(to) + 1)) f[id]!['label'] as String];
    }

    test('Electricity Metre', () {
      expect(screens.keys, isNot(contains('val_electric_material')));
      const base = 'There is a mains electricity supply connected to the property, and the meter unit is located';
      const where = {
        'cb_em_stairs': 'under the stairs', 'cb_em_outside': 'in an outside box', 'cb_em_hall': 'in the entrance hall',
        'cb_em_kitchen': 'in the kitchen', 'cb_em_garage': 'in the garage', 'cb_em_cupboard': 'in a communal cupboard',
      };
      where.forEach((id, w) => expect(say('val_electric_material', {id: 'true'}), '$base $w.', reason: id));
      expect(say('val_electric_material', {'cb_em_hall': 'true', 'cb_em_garage': 'true'}), '$base in the entrance hall and in the garage.');
      expect(say('val_electric_material', {'cb_em_other': 'true', 'et_em_other_text': 'in the loft'}), '$base in the loft.');
      expect(say('val_electric_material', {'cb_old': 'true'}), startsWith('The electrical installation appears dated.'));
    });

    test('Gas: meter location shows and prints for Mains', () {
      expect(screens.keys, isNot(contains('val_gas')));
      const base = 'There is a mains gas connection to the property, and the meter unit is located';
      expect(say('val_gas', {'actv_gas_supply': 'Mains', 'cb_gm_outside': 'true'}), '$base in an outside box.');
      expect(say('val_gas', {'actv_gas_supply': 'Mains', 'cb_gm_kitchen': 'true', 'cb_gm_garage': 'true', 'actv_condition_gas': 'Good'}),
          startsWith('$base in the kitchen and in the garage. The gas installation is considered good'));
      expect(say('val_gas', {'actv_gas_supply': 'Mains', 'cb_gm_other': 'true', 'et_gm_other_text': 'in the porch'}), '$base in the porch.');
      // Without a location the usual Mains sentence stays.
      expect(say('val_gas', {'actv_gas_supply': 'Mains'}), startsWith('The property is connected to mains gas supply.'));
      expect(say('val_gas', {'actv_gas_supply': 'LPG', 'cb_gm_stairs': 'true'}), isNot(contains('meter unit')));
    });

    test('Water: stopcock location shows and prints for Mains', () {
      expect(screens.keys, isNot(contains('val_water')));
      const base = 'There is an independent mains water supply to the property. The stopcock within the property is located';
      expect(say('val_water', {'actv_water_supply': 'Mains', 'cb_sc_sink': 'true'}), '$base under the kitchen sink.');
      expect(say('val_water', {'actv_water_supply': 'Mains', 'cb_sc_hall': 'true', 'cb_sc_bathroom': 'true'}), '$base in the bathroom and in the hall.');
      expect(say('val_water', {'actv_water_supply': 'Mains', 'cb_sc_other': 'true', 'et_sc_other_text': 'in the cellar'}), '$base in the cellar.');
      expect(say('val_water', {'actv_water_supply': 'Mains'}), startsWith('The property is connected to mains water supply.'));
    });

    test('Heating and Water Heating', () {
      expect(screens.keys, isNot(contains('val_hot_water_central_heating')));
      const heat = {
        'cb_h_combi': 'a combination boiler', 'cb_h_conventional': 'a conventional boiler', 'cb_h_sealed': 'a sealed boiler system',
        'cb_h_electric': 'an electrical boiler', 'cb_h_oil': 'an oil-fired boiler',
      };
      heat.forEach((id, w) => expect(say('val_hot_water_central_heating', {id: 'true'}), 'The property is heated by $w.', reason: id));
      const water = {
        'cb_hw_combi': 'the combination boiler', 'cb_hw_conventional': 'the conventional boiler', 'cb_hw_sealed': 'the sealed boiler system',
        'cb_hw_electric': 'the electrical boiler', 'cb_hw_oil': 'the oil-fired boiler',
      };
      water.forEach((id, w) => expect(say('val_hot_water_central_heating', {id: 'true'}), 'The hot water is provided by $w.', reason: id));
      expect(say('val_hot_water_central_heating', {'cb_h_combi': 'true', 'cb_h_oil': 'true', 'cb_hw_combi': 'true'}),
          'The property is heated by a combination boiler and an oil-fired boiler. The hot water is provided by the combination boiler.');
      expect(say('val_hot_water_central_heating', {'cb_h_other': 'true', 'et_h_other_text': 'a heat pump', 'cb_hw_other': 'true', 'et_hw_other_text': 'a solar cylinder'}),
          'The property is heated by a heat pump. The hot water is provided by a solar cylinder.');
      expect(say('val_hot_water_central_heating', {'cb_gas_hw': 'true', 'cb_radiators': 'true'}),
          startsWith('The hot water and central heating system is fuelled by gas.'));
    });
  });

  group('V15 Overall Condition, Other Matters / EPC removed, Valuation, Purpose', () {
    test('Overall Condition: the two client options and sentences', () {
      expect(screens['overall_condition']!['actv_overall_condition']!['options'], ['Reasonable', 'Reasonable with repair']);
      expect(say('overall_condition', {'actv_overall_condition': 'Reasonable'}),
          'I am pleased to advise you that this property is believed to be in reasonable condition consistent with the age and type of construction.');
      expect(say('overall_condition', {'actv_overall_condition': 'Reasonable with repair'}),
          'I am pleased to advise you that this property is believed to be in reasonable condition consistent with the age and type of construction. '
          'You should be prepared to cover the costs and accept the inconvenience of dealing with any repairs or improvement works reported.');
      expect(say('overall_condition', {'actv_overall_condition': 'Reasonable', 'et_restrictions': 'no access to the loft'}),
          endsWith('Notes on the overall condition: no access to the loft'));
    });
    test('Overall Condition: surveys saved with Good / Average / Poor keep their wording', () {
      expect(say('overall_condition', {'actv_overall_condition': 'Good'}), contains('considered good'));
      expect(say('overall_condition', {'actv_overall_condition': 'Poor'}), contains('considered unsatisfactory'));
    });
    test('Other Matters and Energy Performance are gone', () {
      expect(screens.keys, isNot(contains('other_matters')));
      expect(screens.keys, isNot(contains('energy_performance')));
      expect(say('other_matters', {'cb_flooding': 'true', 'et_notes_flooding': 'low'}), isEmpty);
      expect(say('energy_performance', {'actv_epc_current_rating': 'C'}), isEmpty);
      expect(
          ValuationAnswerValidator.validateSurvey({'energy_performance': {'et_epc_current_score': '999'}}, liveScreens: screens.keys.toSet()),
          isEmpty);
    });
    test('Valuation: the client sentence with the amount in figures and words', () {
      expect(say('valuation', {'et_purchase_price': '325000'}),
          "The valuation of £325,000 (Three Hundred and Twenty-Five Thousand Pounds) represents my professional opinion of the property's Market "
          'Value as at the valuation date and is supported by the comparable evidence considered.');
      expect(say('valuation', {'et_purchase_price': '£1,250,500'}),
          contains('£1,250,500 (One Million Two Hundred and Fifty Thousand Five Hundred Pounds)'));
      expect(say('valuation', {}), isEmpty);
    });
    test('Valuation: the other fields are gone from the form (client, 3 Dec); old saved answers print nothing', () {
      for (final id in ['et_estimated_value', 'cb_open_market_value', 'et_value_of_share', 'et_share', 'et_after_works_value', 'et_retention', 'cb_suitable_security']) {
        expect(screens['valuation']!.keys, isNot(contains(id)), reason: id);
      }
      // 30 Nov: only the purchase-price and reinstatement sentences print (the rest are empty in the Valuation bank).
      expect(say('valuation', {'et_retention': '5000'}), isEmpty);
    });
    test('Purpose of Valuation: the client list, Staircasing added', () {
      final f = screens['general_details']!['actv_vl_reason']!;
      expect(f['options'], ['Market Value', 'Shared Ownership', 'Staircasing', 'Help to Buy', 'Compulsory Purchase', 'Other']);
      for (final o in (f['options'] as List).take(5)) {
        expect(say('general_details', {'actv_vl_reason': o as String}),
            'The inspection has been carried out for the purpose of calculating the ${{'Market Value': 'market', 'Help to Buy': 'help to buy repayment'}[o] ?? o.toLowerCase()} value of the subject property.', reason: o);
      }
      expect(say('general_details', {'actv_vl_reason': 'Other', 'actv_vl_reason_other_text': 'probate'}),
          'The inspection has been carried out for the purpose of calculating the probate value of the subject property.');
      expect(say('general_details', {'actv_vl_reason': 'Right to Buy'}),
          'The inspection has been carried out for the purpose of calculating the right to buy value of the subject property.');
    });
  });

  group('V16 Every Other opens a text box (strict)', () {
    final all = <String, List<Map<String, dynamic>>>{
      for (final s in tree['sections'] as List)
        for (final n in (s as Map)['nodes'] as List)
          (n as Map)['id'] as String: [for (final f in (n['fields'] as List? ?? const [])) (f as Map).cast<String, dynamic>()],
    };
    test('every dropdown with an Other option has <id>_other_text shown exactly when Other is chosen', () {
      var seen = 0;
      all.forEach((screen, fields) {
        for (final f in fields) {
          final opts = (f['options'] as List?)?.cast<String>() ?? const [];
          if (f['type'] != 'dropdown' || !opts.any((o) => o.toLowerCase().startsWith('other'))) continue;
          seen++;
          final box = fields.where((x) => x['id'] == '${f['id']}_other_text').toList();
          expect(box, hasLength(1), reason: '$screen ${f['id']}');
          expect(box.single['type'], 'text', reason: '$screen ${f['id']}');
          expect(box.single['conditionalOn'], '${f['id']}=Other', reason: '$screen ${f['id']}');
        }
      });
      expect(seen, greaterThanOrEqualTo(2)); // Property Type and Valuation Reason
    });
    test('every Other tick has its own text box that shows when the tick is on', () {
      var seen = 0;
      all.forEach((screen, fields) {
        for (final f in fields) {
          if (f['type'] != 'checkbox' || !(f['label'] as String).toLowerCase().startsWith('other')) continue;
          seen++;
          // a box can also wait for a parent answer: "actv_status=Damp found&<tick id>"
          final box = fields.where((x) => x['type'] == 'text' && (x['conditionalOn'] == f['id'] || '${x['conditionalOn']}'.endsWith('&${f['id']}'))).toList();
          expect(box, hasLength(1), reason: '$screen ${f['id']}');
        }
      });
      expect(seen, greaterThan(30));
    });
    test('the typed words print for both dropdowns and nothing prints without them', () {
      expect(say('general_details', {'actv_type': 'Other', 'actv_type_other_text': 'chalet'}), 'Property type: The property is a chalet.');
      expect(say('general_details', {'actv_vl_reason': 'Other', 'actv_vl_reason_other_text': 'probate'}), 'The inspection has been carried out for the purpose of calculating the probate value of the subject property.');
      expect(say('general_details', {'actv_type': 'Other'}), isEmpty);
      expect(say('general_details', {'actv_vl_reason': 'Other'}), isEmpty);
    });
  });

  group('V19 Significant Valuation Consideration (client file, second version)', () {
    List<String> labelsOf(String screen) => [for (final f in screens[screen]!.values) f['label'] as String];

    test('a group with six screens sits after Overall Condition and before the Valuation section', () {
      final sections = tree['sections'] as List;
      final ids = [for (final n in (sections[3] as Map)['nodes'] as List) (n as Map)['id']];
      // 30 Nov: the Limitations screen is gone from the Condition section.
      expect(ids, ['overall_condition', 'val_significant', 'val_sv_roof', 'val_sv_cladding', 'val_sv_movement', 'val_sv_damp', 'val_sv_timber', 'val_sv_other']);
      final group = ((sections[3] as Map)['nodes'] as List).firstWhere((n) => (n as Map)['id'] == 'val_significant') as Map;
      expect(group['title'], 'Significant Valuation Consideration');
      expect((sections[4] as Map)['key'], 'valuation_completion');
    });

    test('each list is exactly the client list and Others has its text box', () {
      expect(labelsOf('val_sv_roof'), ['Additional concerns', 'Poor Structural Condition', 'Old/Dilapidated Roof Covering', 'Spray Form Insulation', 'Others', 'Others (describe)']);
      expect(labelsOf('val_sv_cladding'), ['Additional concerns', 'No Compliant Fire Inspection Form (EWS1)', 'EWS1 Remediation Required', 'Ongoing Remediation Work', 'Others', 'Others (describe)']);
      expect(labelsOf('val_sv_movement'), ['Additional concerns', 'Structural Movement', 'Subsidence', 'Bowing Walls', 'Wall Tie Failure', 'Others', 'Others (describe)']);
      expect(labelsOf('val_sv_damp'), ['Additional concerns', 'Significant Penetrating Damp', 'Rising Damp', 'Others', 'Others (describe)']);
      expect(labelsOf('val_sv_timber'), ['Additional concerns', 'Wood-boring Insects', 'Extensive Dry Rot', 'Extensive Wet Rot', 'Others', 'Others (describe)']);
      for (final (screen, tick) in [('val_sv_roof', 'cb_svr_other'), ('val_sv_cladding', 'cb_svc_other'), ('val_sv_movement', 'cb_svm_other'), ('val_sv_damp', 'cb_svd_other'), ('val_sv_timber', 'cb_svt_other')]) {
        final box = screens[screen]!.values.where((f) => f['type'] == 'text' && f['conditionalOn'] == tick);
        expect(box, hasLength(1), reason: screen);
      }
    });

    test('Roof sentences', () {
      const frame = 'The following are the additional roof related valuation concerns:';
      expect(say('val_sv_roof', {'cb_svr_structural': 'true'}), '$frame Poor Structural Condition.');
      expect(say('val_sv_roof', {'cb_svr_covering': 'true'}), '$frame Old/Dilapidated Roof Covering.');
      expect(say('val_sv_roof', {'cb_svr_spray': 'true'}), '$frame Spray Form Insulation.');
      expect(say('val_sv_roof', {'cb_svr_structural': 'true', 'cb_svr_spray': 'true'}), '$frame Poor Structural Condition and Spray Form Insulation.');
      expect(say('val_sv_roof', {'cb_svr_covering': 'true', 'cb_svr_other': 'true', 'et_svr_other_text': 'Lightning damage'}), '$frame Old/Dilapidated Roof Covering and Lightning damage.');
      expect(say('val_sv_roof', {'cb_svr_other': 'true'}), isEmpty);
      expect(say('val_sv_roof', {}), isEmpty);
    });
    test('External Wall Cladding sentences', () {
      const frame = 'The following are the additional external wall cladding related valuation concerns:';
      expect(say('val_sv_cladding', {'cb_svc_ews1': 'true'}), '$frame No Compliant Fire Inspection Form (EWS1).');
      expect(say('val_sv_cladding', {'cb_svc_remediation': 'true'}), '$frame EWS1 Remediation Required.');
      expect(say('val_sv_cladding', {'cb_svc_ongoing': 'true', 'cb_svc_ews1': 'true'}), '$frame No Compliant Fire Inspection Form (EWS1) and Ongoing Remediation Work.');
      expect(say('val_sv_cladding', {'cb_svc_other': 'true', 'et_svc_other_text': 'Combustible insulation'}), '$frame Combustible insulation.');
    });
    test('Building Movement sentences', () {
      const frame = 'The following are the additional building movement related valuation concerns:';
      expect(say('val_sv_movement', {'cb_svm_structural': 'true'}), '$frame Structural Movement.');
      expect(say('val_sv_movement', {'cb_svm_subsidence': 'true'}), '$frame Subsidence.');
      expect(say('val_sv_movement', {'cb_svm_bowing': 'true'}), '$frame Bowing Walls.');
      expect(say('val_sv_movement', {'cb_svm_tie': 'true'}), '$frame Wall Tie Failure.');
      expect(say('val_sv_movement', {'cb_svm_subsidence': 'true', 'cb_svm_bowing': 'true', 'cb_svm_tie': 'true'}), '$frame Subsidence, Bowing Walls and Wall Tie Failure.');
      expect(say('val_sv_movement', {'cb_svm_other': 'true', 'et_svm_other_text': 'Heave'}), '$frame Heave.');
    });
    test('Damp sentences', () {
      const frame = 'The following are the additional damp related valuation concerns:';
      expect(say('val_sv_damp', {'cb_svd_penetrating': 'true'}), '$frame Significant Penetrating Damp.');
      expect(say('val_sv_damp', {'cb_svd_rising': 'true'}), '$frame Rising Damp.');
      expect(say('val_sv_damp', {'cb_svd_rising': 'true', 'cb_svd_penetrating': 'true'}), '$frame Significant Penetrating Damp and Rising Damp.');
      expect(say('val_sv_damp', {'cb_svd_other': 'true', 'et_svd_other_text': 'Condensation'}), '$frame Condensation.');
    });
    test('Timber Defects sentences', () {
      const frame = 'The following are the additional timber defects related valuation concerns:';
      expect(say('val_sv_timber', {'cb_svt_insects': 'true'}), '$frame Wood-boring Insects.');
      expect(say('val_sv_timber', {'cb_svt_rot': 'true'}), '$frame Extensive Dry Rot.');
      expect(say('val_sv_timber', {'cb_svt_insects': 'true', 'cb_svt_rot': 'true'}), '$frame Wood-boring Insects and Extensive Dry Rot.');
      expect(say('val_sv_timber', {'cb_svt_other': 'true', 'et_svt_other_text': 'Wet rot'}), '$frame Wet rot.');
    });
    test('Other Concerns prints the typed notes', () {
      expect(say('val_sv_other', {'et_sv_other_notes': 'Flying freehold to the rear'}), 'Other valuation concerns include: Flying freehold to the rear.');
      expect(say('val_sv_other', {'et_sv_other_notes': 'Mining risk.'}), 'Other valuation concerns include: Mining risk.');
      expect(say('val_sv_other', {}), isEmpty);
    });
    test('Others without text is refused by the validator, with text it passes', () {
      for (final (screen, tick, box) in [
        ('val_sv_roof', 'cb_svr_other', 'et_svr_other_text'),
        ('val_sv_cladding', 'cb_svc_other', 'et_svc_other_text'),
        ('val_sv_movement', 'cb_svm_other', 'et_svm_other_text'),
        ('val_sv_damp', 'cb_svd_other', 'et_svd_other_text'),
        ('val_sv_timber', 'cb_svt_other', 'et_svt_other_text'),
      ]) {
        expect(ValuationAnswerValidator.validateScreen(screen, {tick: 'true'}), hasLength(1), reason: screen);
        expect(ValuationAnswerValidator.validateScreen(screen, {tick: 'true', box: 'x'}), isEmpty, reason: screen);
      }
    });
  });
}
