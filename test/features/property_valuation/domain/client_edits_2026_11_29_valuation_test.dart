// Client file "Inspection for Valuation" (29 Nov 2026): the Valuation report follows the client's own Word report.
// The generated test (valuation_inspection_screens_generated_test.dart) covers every sentence of the imported
// Inspection screens; this file covers what is around them.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/data/valuation_repository.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_inspection_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_document.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

void main() {
  final engine = ValuationPhraseEngine();
  final treeText = File('assets/property_valuation/valuation_tree.json').readAsStringSync();
  final tree = InspectionTreePayload.fromJson(treeText);
  final nodes = {for (final s in tree.sections) for (final n in s.nodes) n.id: n};

  List<String> phrases(String screen, Map<String, String> a) => engine.buildPhrases(screen, a);

  group('tree', () {
    test('bundled version 12; every imported Inspection screen is in the Valuation tree or held by a screen that is, none of the replaced ones', () {
      expect(ValuationRepository.bundledVersion, 12);
      for (final id in kValuationInspectionScreens) {
        // The Other roof type (3 Dec 2026) is worded by the rules of a screen the form never had.
        if (id == 'outside_property_about_roof_layout__other') continue;
        expect(nodes.containsKey(id) || nodes.containsKey(kValuationHeldBy[id]), isTrue, reason: id);
      }
      for (final id in const [
        'val_pitched_roof', 'val_flat_roof', 'val_other_roof', 'val_rainwater_goods', 'val_chimney_stacks',
        'val_walls_type', 'val_external_joinery', 'val_drainage', 'val_roof_space', 'val_ceilings',
        'val_walls_internal', 'val_kitchen', 'val_electric_material', 'val_gas', 'val_oil_lpg', 'val_water',
        'val_hot_water_central_heating', 'no_of_rooms', 'val_limitations',
      ]) {
        expect(nodes.containsKey(id), isFalse, reason: '$id is replaced');
      }
    });
    test('the Condition section has no Limitations screen and no "Restrictions" in its name; Overall Condition has Notes', () {
      final section = tree.sections.firstWhere((s) => s.key == 'condition_restrictions');
      expect(section.title, 'Condition');
      expect(section.nodes.map((n) => n.id), isNot(contains('val_limitations')));
      final restrictions = nodes['overall_condition']!.fields.firstWhere((f) => f.id == 'et_restrictions');
      expect(restrictions.label, 'Notes');
    });
    test('Valuation and Completions: General Remarks is one text box, Valuation Analysis and Comments (client, 3 Dec)', () {
      final n = nodes['general_remarks']!;
      expect(n.title, 'Valuation Analysis and Comments');
      expect(n.fields.map((f) => f.id), ['et_general_remarks']);
      expect(n.fields.single.label, 'Valuation Analysis and Comments (300 words)');
    });
    test('accommodation is one screen per floor, as the client table', () {
      final floors = nodes.values.where((n) => n.parentId == 'activity_no_of_room_on_each_floor').map((n) => n.title).toList();
      expect(floors, ['Lower Ground', 'Ground', 'First', 'Second', 'Third', 'Other', 'Roof Space']);
    });
    test('tenure has the client list', () {
      final f = nodes['general_details']!.fields.firstWhere((x) => x.id == 'actv_tenure');
      expect(f.options, ['Freehold', 'Leasehold', 'Share of Leasehold', 'Other']);
    });
  });

  group('General Details: the client wording, in the client order', () {
    test('one report block holds Weather, Property type, Year built, Type, Extended, Status, Finishes, Tenure, Purpose, Listed', () {
      final out = phrases('general_details', {
        'actv_weather': 'Dry',
        'actv_type': 'Detached house',
        'actv_bedrooms': 'Three',
        'actv_year_band': '1930–1949',
        'cb_c_cavity': 'true',
        'cb_ext_rear': 'true',
        'cb_ext_two': 'true',
        'actv_status': 'Occupied',
        'actv_finishes': 'Partially furnished',
        'actv_carpeted': 'Partially',
        'actv_tenure': 'Share of Leasehold',
        'actv_vl_reason': 'Help to Buy',
        'cb_is_listed_building': 'true',
      });
      expect(out, [
        'Weather: At the time of my inspection, the weather was dry.',
        'Property type: The property is a detached house with three bedrooms.',
        'Year built: The property is understood to have been built in 1930–1949.',
        'Type: The property is believed to be built using cavity wall construction.',
        'Extended: The property has been extended to provide rear and two-storey accommodation.',
        'Status: At the time of my inspection, the property was occupied.',
        'At the time of the inspection, the property is partly furnished, and the floors are partially covered.',
        'The property is held on a share of leasehold basis.',
        'The inspection has been carried out for the purpose of calculating the help to buy repayment value of the subject property.',
        'Listed building: The property is understood to be a listed building. Where the property is listed, your legal adviser should advise you regarding the implications for future alterations, repairs, and maintenance.',
      ]);
    });
    test('Party Disclosure comes first; None prints the client sentence, nothing chosen prints nothing', () {
      const none =
          'I am not aware of any conflict of interest in this instruction as defined by the current RICS Valuations Professional Standards incorporating the RICS Valuation - Global Professional Standards and the RICS Rules of Conduct. Should any conflict become apparent before completion of the inspection or report, you will be informed immediately.';
      expect(phrases('general_details', {'actv_party_disclosure': 'None', 'actv_weather': 'Dry'}).first, none);
      expect(phrases('general_details', {'actv_weather': 'Dry'}), ['Weather: At the time of my inspection, the weather was dry.']);
      expect(phrases('general_details', {'actv_party_disclosure': 'Conflict'}).single, startsWith('I suspect that a conflict-of-interest'));
    });
    test('Finishes: furnishing and floors alone, uncovered floors', () {
      expect(phrases('general_details', {'actv_finishes': 'Unfurnished'}),
          ['At the time of the inspection, the property is unfurnished.']);
      expect(phrases('general_details', {'actv_carpeted': 'Uncovered'}),
          ['At the time of the inspection, the floors are uncovered.']);
      expect(phrases('general_details', {'actv_finishes': 'Fully furnished', 'actv_carpeted': 'Uncovered'}),
          ['At the time of the inspection, the property is fully furnished, and the floors are uncovered.']);
    });
    test('Purpose: every reason reads as the client list, Other prints the typed words', () {
      const reasons = {
        'Market Value': 'market',
        'Shared Ownership': 'shared ownership',
        'Staircasing': 'staircasing',
        'Help to Buy': 'help to buy repayment',
        'Compulsory Purchase': 'compulsory purchase',
      };
      reasons.forEach((stored, words) {
        expect(phrases('general_details', {'actv_vl_reason': stored}),
            ['The inspection has been carried out for the purpose of calculating the $words value of the subject property.'],
            reason: stored);
      });
      expect(phrases('general_details', {'actv_vl_reason': 'Other', 'actv_vl_reason_other_text': 'Probate'}),
          ['The inspection has been carried out for the purpose of calculating the probate value of the subject property.']);
    });
    test('the advisory tails of the earlier wording are gone (weather note, year tail, tenure advice)', () {
      final out = phrases('general_details', {'actv_weather': 'Wet', 'et_age': '1962', 'actv_tenure': 'Freehold'}).join(' ');
      expect(out, isNot(contains('certain defects may be more or less apparent')));
      expect(out, isNot(contains('stated age should be regarded')));
      expect(out, isNot(contains('precise terms')));
      expect(out, contains('Year built: The property is understood to have been built in 1962.'));
    });
    test('the concrete / precast advisory prints only for those two ticks', () {
      const advisory = 'Concrete/Precast Concrete Walls: Where the property is of concrete or precast concrete panel construction';
      expect(phrases('general_details', {'cb_c_concrete': 'true'}).join(' '), contains(advisory));
      expect(phrases('general_details', {'cb_c_precast': 'true'}).join(' '), contains(advisory));
      expect(phrases('general_details', {'cb_c_cavity': 'true'}).join(' '), isNot(contains(advisory)));
    });
  });

  group('Ground / Other Structures', () {
    test('Parking, Garage, Outbuilding and Garden are one sentence each', () {
      final out = phrases('accommodation_summary', {
        'cb_parking_private': 'true',
        'cb_car_port': 'true',
        'cb_single': 'true',
        'cb_garage_block': 'true',
        'cb_ob_summer': 'true',
        'cb_ob_gym': 'true',
        'cb_external_garden': 'true',
        'cb_gd_front': 'true',
        'cb_gd_rear': 'true',
      });
      expect(out, [
        'Parking: The property comes with private parking and a carport.',
        'Garage: The property comes with a single garage and a garage in a block of garages.',
        'Outbuilding: The external structures on the grounds include summer house and gym.',
        'The property benefits from garden areas to the front and rear of the property.',
      ]);
    });
    test('Other boxes print what was typed', () {
      final out = phrases('accommodation_summary', {
        'cb_other_720': 'true',
        'et_other_792': 'Driveway',
        'cb_garage_other': 'true',
        'et_garage_other_text': 'Tandem',
        'cb_external_garden': 'true',
        'cb_gd_other': 'true',
        'et_gd_other_text': 'Roof Terrace',
      });
      expect(out[0], 'Parking: The property comes with driveway.');
      expect(out[1], 'Garage: The property comes with tandem.');
      expect(out[2], 'The property benefits from garden areas to the roof terrace of the property.');
    });
    test('a survey saved with the earlier ticks still prints its garage, outbuilding words and garden', () {
      final out = phrases('accommodation_summary', {
        'cb_garage': 'true',
        'cb_external_outbuildings': 'true',
        'et_describe': 'large shed',
        'cb_external_garden': 'true',
      });
      expect(out, [
        'Garage: The property comes with a garage.',
        'Outbuilding: The external structures on the grounds include large shed.',
        'The property benefits from garden areas.',
      ]);
    });
  });

  group('Outside Limitations: the two fixed sentences', () {
    const first = 'My inspection of the exterior was carried out from ground level and other reasonably accessible positions.';
    const second = 'My inspection was restricted by the surrounding elements, including the layout of the area, and available vantage points from which I was able to view the property.';
    test('print with nothing ticked', () {
      expect(phrases('activity_outside_property_limitation', const {}), [first, second]);
    });
    test('the portal switches one off by clearing its text', () {
      final bank = jsonDecode(File('assets/property_valuation/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>;
      final templates = bank['templates'] as Map<String, dynamic>;
      (templates['VB.activity_outside_property_limitation.E0_VANTAGE'] as Map<String, dynamic>)['text'] = '';
      final switchedOff = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromRawJson(jsonEncode(bank)));
      expect(switchedOff.buildPhrases('activity_outside_property_limitation', const {}), [first]);
    });
  });

  group('Condition and Valuation and Completions', () {
    test('Overall Condition: the notes box prints with its own lead-in', () {
      final out = phrases('overall_condition', {'actv_overall_condition': 'Reasonable', 'et_restrictions': 'Roof not accessed.'});
      expect(out.last, 'Notes on the overall condition: Roof not accessed.');
    });
    test('only the valuation, reinstatement and higher-reinstatement sentences print, whatever else is filled in', () {
      final out = phrases('valuation', {
        'et_purchase_price': '635000',
        'et_estimated_value': '600000',
        'cb_open_market_value': 'true',
        'et_value_of_share': '300000',
        'et_share': '50',
        'et_after_works_value': '590000',
        'et_retention': '5000',
        'cb_suitable_security': 'true',
        'et_reinstatement_value': '517000',
        'cb_higher_reinstatement': 'true',
      }).join(' ');
      expect(out, contains('The valuation of £635,000 (Six Hundred and Thirty-Five Thousand Pounds) represents my professional opinion'));
      expect(out, contains('The reinstatement cost of your home represents the estimated cost of completely rebuilding the property'));
      expect(out, contains('The reinstatement cost exceeds the purchase price; this is not unusual and does not indicate an error.'));
      for (final gone in const ['pre-inspection estimated value', 'open market value', 'applicant\'s share', 'retention', 'suitable security', 'following satisfactory completion']) {
        expect(out.toLowerCase(), isNot(contains(gone)), reason: gone);
      }
    });
    test('Inspection notes prints the one box only', () {
      expect(phrases('general_remarks', {
        'et_general_remarks': 'access was limited to the ground floor',
        'et_client_notes': 'client note',
        'et_agent_notes': 'agent note',
        'et_special_instructions': 'special',
      }), ['Access was limited to the ground floor']);
    });
  });

  group('report', () {
    final survey = Survey(
      id: 'val-nov29',
      title: 'Valuation Nov 29',
      type: SurveyType.valuation,
      status: SurveyStatus.inProgress,
      createdAt: DateTime(2026, 11, 30),
    );
    ReportDocument build(Map<String, Map<String, String>> answers) => ReportBuilder(valuationPhraseEngine: engine).build(
          V2RawReportData(
            survey: survey,
            tree: tree,
            allAnswers: answers,
            screenStates: {for (final k in answers.keys) k: true},
            photoFilePaths: const [],
            signatureRows: const [],
          ),
          const ExportConfig(),
        );

    test('the accommodation table has one row per floor with rooms', () {
      final doc = build({
        'activity_no_of_rooms__ground': {'ar_etFirstName': '1', 'ar_etPinCode': '1', 'ar_etLastName': '0'},
        'activity_no_of_rooms__first': {'ar_etLastName': '3', 'ar_etAddressLine1': '2'},
        'activity_no_of_rooms__roof_space': {'ar_etLastName': '2', 'ar_etAddressLine1': '1'},
      });
      expect(doc.accommodationSchedule.map((r) => r.floor), ['Ground', 'First', 'Roof space']);
      expect(doc.accommodationSchedule[1].bedrooms, '3');
      expect(doc.accommodationSchedule[1].bathOrShowerRooms, '2');
      // the floor screens are the table's rows: no sentence, and the PDF and Word skip their field lists
      for (final s in doc.sections.expand((s) => s.screens)) {
        if (s.screenId.startsWith('activity_no_of_rooms')) expect(s.phrases, isEmpty, reason: s.screenId);
      }
    });
    test('a valuation saved with the single room-count screen keeps its one total row', () {
      final doc = build({'no_of_rooms': {'et_liv': '2', 'et_bed': '3'}});
      expect(doc.accommodationSchedule.single.floor, 'Property total');
    });
    test('the report sections: About Inspection, About Property, Outside, Inside, Services, Condition, Valuation', () {
      final doc = build({
        'general_details': {'actv_weather': 'Dry'},
        'activity_no_of_rooms__ground': {'ar_etFirstName': '1'},
        'activity_outside_property_limitation': {'cb_e0_ground': 'true'},
        'activity_inside_property_limitation': {'cb_f0_concealed': 'true'},
        'activity_service_about_electricity': {'cb_dated_electrical_system': 'true'},
        'overall_condition': {'actv_overall_condition': 'Reasonable'},
        'valuation': {'et_purchase_price': '635000'},
      });
      expect(doc.sections.map((s) => s.title), [
        'About Inspection',
        'About Property',
        'Outside Property',
        'F Inside Property',
        'G Services',
        'Condition',
        'Valuation',
      ]);
    });
  });
}
