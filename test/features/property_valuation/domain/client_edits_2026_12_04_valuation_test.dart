// Client answers of 3 Dec 2026 and the marked file "Valuation Edit Dec3.docx".
// docs/CLIENT-EDITS-DEC04-PLAN.md: one group per step.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final engine = ValuationPhraseEngine();
  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final nodes = {for (final sec in tree.sections) for (final n in sec.nodes) n.id: n};
  List<String> fieldIds(String screen) => [for (final f in nodes[screen]!.fields) f.id];
  InspectionFieldDefinition field(String screen, String id) => nodes[screen]!.fields.firstWhere((f) => f.id == id);

  final templates = (jsonDecode(File('assets/property_valuation/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)['templates']
      as Map<String, dynamic>;

  List<String> phrases(String screen, Map<String, String> a) => engine.buildPhrases(screen, a);

  group('D1 Valuation screen: only the valuation amount and the reinstatement stay', () {
    test('the form has five fields, the client names', () {
      expect(fieldIds('valuation'), [
        'label_purchase_info',
        'et_purchase_price',
        'label_reinstatement',
        'et_reinstatement_value',
        'cb_higher_reinstatement',
      ]);
      expect(field('valuation', 'label_purchase_info').label, 'Valuation');
      expect(field('valuation', 'et_purchase_price').label, 'Valuation amount');
      expect(field('valuation', 'label_reinstatement').label, 'Reinstatement');
      expect(field('valuation', 'et_reinstatement_value').label, 'Reinstatement Value');
      expect(field('valuation', 'cb_higher_reinstatement').label, 'Higher Reinstatement Value');
    });
    test('the cancelled fields are gone from the form, old saved answers print nothing', () {
      const gone = [
        'et_estimated_value', 'label_valuation_figures', 'cb_open_market_value', 'et_value_of_share', 'et_share',
        'et_after_works_value', 'et_retention', 'cb_suitable_security',
      ];
      for (final id in gone) {
        expect(fieldIds('valuation'), isNot(contains(id)), reason: id);
      }
      expect(phrases('valuation', {
        'et_estimated_value': '600000', 'cb_open_market_value': 'true', 'et_value_of_share': '300000', 'et_share': '50',
        'et_after_works_value': '590000', 'et_retention': '5000', 'cb_suitable_security': 'true',
      }), isEmpty);
    });
    test('the amount prints in figures and words, no pence (client, Q7), in the client sentence of 5 Dec 2026 with the hyphen', () {
      const lead = 'The valuation of ';
      const tail = " represents my professional opinion of the property's Market Value as at the valuation date and is supported by the comparable evidence considered.";
      expect(phrases('valuation', {'et_purchase_price': '635000'}),
          ['$lead£635,000 (Six Hundred and Thirty-Five Thousand Pounds)$tail']);
      expect(phrases('valuation', {'et_purchase_price': '£635,000'}),
          ['$lead£635,000 (Six Hundred and Thirty-Five Thousand Pounds)$tail']);
      expect(phrases('valuation', {'et_purchase_price': '635000.00'}),
          ['$lead£635,000 (Six Hundred and Thirty-Five Thousand Pounds)$tail']);
      // the hyphen joins tens and units only
      expect(phrases('valuation', {'et_purchase_price': '221021'}).single,
          contains('(Two Hundred and Twenty-One Thousand Twenty-One Pounds)'));
      expect(phrases('valuation', {'et_purchase_price': '550000'}).single, contains('(Five Hundred and Fifty Thousand Pounds)'));
      // the old wording of the sentence is gone
      expect(phrases('valuation', {'et_purchase_price': '635000'}).single, isNot(contains('agreed purchase price')));
      expect(phrases('valuation', {'et_purchase_price': '635000'}).single, isNot(startsWith('Valuation:')));
      expect(phrases('valuation', {'et_purchase_price': '1250500'}).single,
          contains('£1,250,500 (One Million Two Hundred and Fifty Thousand Five Hundred Pounds)'));
      for (final out in [
        phrases('valuation', {'et_purchase_price': '635000'}).single,
        phrases('valuation', {'et_reinstatement_value': '517000'}).single,
      ]) {
        expect(out, isNot(contains('.00')));
      }
    });
    test('the reinstatement sentence is unchanged', () {
      expect(phrases('valuation', {'et_reinstatement_value': '517000'}).single,
          startsWith('Reinstatement cost: £517,000 (Five Hundred and Seventeen Thousand Pounds).'));
      // the hyphen of 5 Dec 2026 is for the valuation sentence only
      expect(phrases('valuation', {'et_reinstatement_value': '521000'}).single,
          startsWith('Reinstatement cost: £521,000 (Five Hundred and Twenty One Thousand Pounds).'));
    });
  });

  group('D1 Valuation Analysis and Comments', () {
    test('the screen and its box are renamed, the box prints as before', () {
      expect(nodes['general_remarks']!.title, 'Valuation Analysis and Comments');
      expect(fieldIds('general_remarks'), ['et_general_remarks']);
      expect(field('general_remarks', 'et_general_remarks').label, 'Valuation Analysis and Comments (300 words)');
      expect(phrases('general_remarks', {'et_general_remarks': 'good condition.'}), ['Good condition.']);
    });
  });

  group('D1 outside Limitations: two options cancelled', () {
    const screen = 'activity_outside_property_limitation';
    test('health and safety considerations and Binoculars are gone, the rest stays', () {
      final ids = fieldIds(screen);
      expect(ids, isNot(contains('e0l_health_and_safety_considerations')));
      expect(ids, isNot(contains('cb_e0_binoculars')));
      expect(ids.length, 12, reason: '11 fields and the Notes box of 15 Dec 2026');
      expect(ids, containsAll(['e0l_roof_configuration', 'cb_e0_restricted']));
      final labels = [for (final f in nodes[screen]!.fields) f.label];
      expect(labels, isNot(contains('health and safety considerations')));
      expect(labels, isNot(contains('Binoculars / nothing opened up')));
    });
    test('the inside Limitations screen keeps its health and safety option', () {
      expect(fieldIds('activity_inside_property_limitation'), contains('f0l_health_and_safety_considerations'));
    });
    test('old saved ticks of the two options add nothing to the sentence', () {
      final base = phrases(screen, {'e0l_roof_configuration': 'true'});
      final old = phrases(screen, {'e0l_roof_configuration': 'true', 'e0l_health_and_safety_considerations': 'true', 'cb_e0_binoculars': 'true'});
      expect(old, base);
    });
  });

  group('D1 Heating: sealed boiler system and electrical boiler are gone from the form', () {
    const heating = 'activity_services_heating_about_heating';
    test('the seven types of the client list stay', () {
      final ids = fieldIds(heating);
      expect(ids, isNot(contains('g4b_sealed_boiler_system')));
      expect(ids, isNot(contains('g4b_electrical_boiler')));
      expect(ids, containsAll([
        'g4b_combination_boiler', 'g4b_conventional_boiler', 'g4b_oil_fired_boiler', 'cb_air_source_heat_pump',
        'cb_forced_air', 'cb_ground_source_heat_pump', 'g4b_other', 'g4b_other_text',
      ]));
    });
    test('surveys that already ticked them keep their words', () {
      expect(phrases(heating, {'g4b_sealed_boiler_system': 'true', 'g4l_airing_cupboard': 'true'}).single, contains('a sealed boiler system'));
      expect(phrases(heating, {'g4b_electrical_boiler': 'true', 'g4l_utility_room': 'true'}).single, contains('an electrical boiler'));
    });
  });

  group('D1 Gas: the form says Meter, the stored value stays Metre', () {
    const gas = 'activity_services_main_gas';
    test('the option labels read Meter', () {
      final f = field(gas, 'actv_condition');
      expect(f.options, ['Metre', 'Metre not found']);
      expect(f.optionText('Metre'), 'Meter');
      expect(f.optionText('Metre not found'), 'Meter not found');
      expect(f.label, 'Gas meter');
    });
    test('saved surveys and the rules still work on the stored value', () {
      expect(phrases(gas, {'actv_condition': 'Metre', 'g2m_under_the_stairs': 'true'}).single,
          'Gas meter: There is a mains gas connection to the property, and the meter unit is located under the stairs.');
      // 7 Dec 2026 (client: "no sentence for meter not found"): the Inspection sentence, in her spelling
      expect(phrases(gas, {'actv_condition': 'Metre not found'}).single,
          'Meter not found: I did not find the gas meter. Please ask the vendor about the location of the gas meter, as you must know where it is located.');
    });
    test('no "Metre" left in the Gas sentence the client reads', () {
      final out = phrases(gas, {'actv_condition': 'Metre', 'g2m_under_the_stairs': 'true', 'g2m_in_an_outside_box': 'true'}).join(' ');
      expect(out.toLowerCase(), isNot(contains('metre')));
    });
  });

  group('D2 cancelled screens leave the form, nothing else', () {
    const gone = [
      'val_garage', 'val_outbuildings', 'val_site', 'val_chimney_breasts', 'val_bathroom', 'val_timber_defects', 'val_smoke_detectors',
    ];
    test('none of the seven is a node of the tree', () {
      for (final id in gone) {
        expect(nodes.containsKey(id), isFalse, reason: id);
      }
    });
    test('their bank keys stay, retired: the portal hides them, older phones and old surveys still read them', () {
      for (final id in gone) {
        final keys = templates.entries.where((e) => (e.value as Map)['screenId'] == id).toList();
        expect(keys, isNotEmpty, reason: id);
        for (final e in keys) {
          expect((e.value as Map)['retired'], true, reason: e.key);
        }
      }
    });
    test('surveys that already hold answers on those screens keep their sentences', () {
      expect(phrases('val_garage', {'cb_g_attached': 'true'}), ['The property incorporates an attached garage.']);
      expect(phrases('val_outbuildings', {'cb_o_shed': 'true'}), ['The property incorporates a large shed.']);
      expect(phrases('val_bathroom', {'cb_b_family': 'true'}), ['The property incorporates family bathroom(s).']);
    });
    test('Accommodation (Ground/Other Structures) carries Parking, Garage, Outbuilding and Garden', () {
      final labels = [for (final f in nodes['accommodation_summary']!.fields) f.label.toLowerCase()];
      for (final word in ['parking', 'garage', 'outbuilding', 'garden']) {
        expect(labels.any((l) => l.contains(word)), isTrue, reason: word);
      }
    });
  });
}
