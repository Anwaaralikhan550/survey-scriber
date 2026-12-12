// Client file of 11 Dec 2026 ("Surveyscriber Edit 11 Dec.docx"): report-level behaviour of the Inspection report.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_document.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

const _config = ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false, reportCompanyName: 'Francis Blackstone Surveyors');

// The wording the client had in the phrase portal on 11 Dec 2026 for the sentences of her sample (the built-in bank has the PDF wording).
const _clientWording = <String, String>{
  '{D_CONSTRUCTION}::{A3_TYPE}': 'Type: The property is believed to be built using {A3_CONSTRUCTION_TYPE} construction.',
  '{D_CONSTRUCTION}::{A3_ROOF_TYPE}': 'Roof type: The main {A3_ROOF_FORM} roof over the building is built of {A3_ROOF_STRUCTURE}.',
  '{D_CONSTRUCTION}::{A3_ROOF_COVER}': 'Roof cover: The roof is covered with {A3_ROOF_COVER}.',
  '{D_CONSTRUCTION}::{A3_EXTERNAL_WALLS}': 'External walls: The external walls are constructed of {A3_EXTERNAL_WALLS} walls.',
  '{D_CONSTRUCTION}::{A3_INTERNAL_WALLS}': 'Internal walls: Internal walls are constructed of {A3_INTERNAL_WALLS}.',
  '{D_CONSTRUCTION}::{A3_FLOORS}': 'Floors: The floors are of {A3_FLOORS} construction.',
  '{D_CONSTRUCTION}::{A3_WINDOWS}': 'Windows: The windows are fitted with {A3_WINDOW_FRAMES} frames incorporating {A3_GLAZING} glazed units.',
  '{D_GROUND}::{A4_FRONT_GARDEN}': 'Front garden: The front garden is landscaped with a variety of surface finishes, comprising {A4_FRONT_FINISHES}.',
  '{D_GROUND}::{A4_REAR_GARDEN}': 'Rear garden: The rear garden is landscaped with a variety of surface finishes, comprising {A4_REAR_FINISHES}.',
  '{D_GROUND}::{A4_FRONT_FENCING}': 'Fencing: The property boundaries are formed by {A4_FRONT_BOUNDARIES} sections.',
  '{D_GROUND}::{A4_REAR_FENCING}': 'Fencing: The property boundaries are formed by {A4_REAR_BOUNDARIES} sections.',
};

Map<String, String> _bank({bool client = true}) => {
      ...(jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
          .map((k, v) => MapEntry(k, v.toString())),
      if (client) ..._clientWording,
    };

ReportDocument _report(Map<String, Map<String, String>> answers, {bool client = true}) {
  final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
  final survey = Survey(
    id: 'i',
    title: '12 High Street, Leeds',
    type: SurveyType.inspection,
    status: SurveyStatus.completed,
    createdAt: DateTime(2026, 12, 12),
    address: '12 High Street, Leeds, LS1 4AB',
    clientName: 'Grace Hill',
    jobRef: 'HS2026',
  );
  return ReportBuilder(inspectionPhraseEngine: InspectionPhraseEngine(_bank(client: client))).build(
    V2RawReportData(
      survey: survey,
      tree: tree,
      allAnswers: answers,
      screenStates: {for (final k in answers.keys) k: true},
      photoFilePaths: const [],
      signatureRows: const [],
    ),
    _config,
  );
}

ReportSection _section(ReportDocument d, String key) => d.sections.firstWhere((s) => s.key == key);

void main() {
  test('Risks: J2 comes before J3 (client 11 Dec 2026: "J3 is generated before J2")', () {
    final doc = _report({
      'activity_risks_risk_to_building_': {'cb_j1_structural': 'true', 'j1_structural_0_historic': 'true'},
      'activity_risks_risk_to_people_': {'cb_j3_stairs': 'true'},
      'activity_risks_other_': {'cb_airport': 'true'},
      'activity_grounds_other_grounds': {'actv_type': 'Sloping', 'actv_j2_slope': 'gently'},
    });
    final ids = _section(doc, 'J').screens.map((s) => s.screenId).toList();
    expect(ids.indexOf('activity_risks_risk_to_building_'), lessThan(ids.indexOf('derived_j2_risk_to_grounds')));
    expect(ids.indexOf('derived_j2_risk_to_grounds'), lessThan(ids.indexOf('activity_risks_risk_to_people_')));
    expect(ids.indexOf('activity_risks_risk_to_people_'), lessThan(ids.indexOf('activity_risks_other_')));
  });

  test('Risks: J2 still comes before J4 when J3 has nothing of its own', () {
    final doc = _report({
      'activity_risks_other_': {'cb_airport': 'true'},
      'activity_grounds_other_grounds': {'actv_type': 'Sloping', 'actv_j2_slope': 'gently'},
    });
    final ids = _section(doc, 'J').screens.map((s) => s.screenId).toList();
    expect(ids.indexOf('derived_j2_risk_to_grounds'), lessThan(ids.indexOf('activity_risks_other_')));
  });

  ReportScreen _screen(ReportDocument d, String section, String id) => _section(d, section).screens.firstWhere((s) => s.screenId == id);

  test('Construction is one continuous paragraph without the titles (client sample of 11 Dec 2026)', () {
    final doc = _report({
      'activity_property_construction': {'cb_a3_type': 'true', 'a3_type_0_cavity_wall': 'true'},
      'activity_property_roof': {
        'cb_a3_roof_type': 'true',
        'a3_roof_type_0_pitched': 'true',
        'a3_roof_type_1_prefabricated_trussed_rafters': 'true',
        'cb_a3_roof_cover': 'true',
        'a3_roof_cover_0_concrete_tiles': 'true',
      },
      'activity_extended_wall': {'cb_a3_ext_walls': 'true', 'a3_ext_walls_0_cavity_brick': 'true'},
      'activity_internal_wall': {'cb_a3_int_walls': 'true', 'a3_int_walls_0_solid_masonry': 'true'},
      'activity_construction_floor': {'cb_a3_floors': 'true', 'a3_floors_0_solid_concrete': 'true', 'a3_floors_0_suspended_timber': 'true'},
      'activity_construction_window': {'cb_a3_windows': 'true', 'a3_windows_0_pvcu': 'true', 'a3_windows_1_double': 'true'},
    });
    final phrases = _screen(doc, 'D', 'group_construction_2').phrases;
    expect(phrases.length, 1);
    expect(phrases.single,
        'The property is believed to be built using cavity wall construction. The main pitched roof over the building is built of prefabricated trussed rafters. '
        'The roof is covered with concrete tiles. The external walls are constructed of cavity brick walls, and the internal walls are constructed of solid masonry. '
        'The floors are of solid concrete and suspended timber construction. The windows are fitted with PVCu frames incorporating double glazed units.');
  });

  test('Grounds is one block: topology, gardens each with its fence, parking (client sample of 11 Dec 2026)', () {
    final doc = _report({
      'activity_topography': {'android_material_design_spinner': 'Level'},
      'activity_front_garden': {'cb_front_type': 'true', 'front_type_0_paving': 'true', 'cb_front_fence': 'true', 'front_fence_0_timber_fencing': 'true'},
      'activity_rear_garden': {'cb_rear_type': 'true', 'rear_type_0_lawn': 'true', 'rear_type_0_paving': 'true', 'cb_rear_fence': 'true', 'rear_fence_0_timber_fencing': 'true'},
      'activity_parking__parking': {'a4_pp_k_private': 'true'},
    });
    final d = _section(doc, 'D');
    final ids = d.screens.map((s) => s.screenId).toList();
    expect(ids, contains('group_ground_3'));
    expect(ids, isNot(contains('activity_front_garden')));
    final ground = _screen(doc, 'D', 'group_ground_3');
    expect(ground.title, 'Grounds');
    expect(ground.phrases.join('\n'), [
      'Topology: The property occupies level ground.',
      'Front garden: The front garden is landscaped with a variety of surface finishes, comprising paving. The property boundaries are formed by timber fencing sections.',
      'Rear garden: The rear garden is landscaped with a variety of surface finishes, comprising lawn and paving. The property boundaries are formed by timber fencing sections.',
      'Parking: The property comes with private parking.',
    ].join('\n'));
  });

  test('Water Heating prints its general comment (client 11 Dec 2026: "add General comment")', () {
    final doc = _report({
      'activity_services_water_heating_gas_heating': {'cb_wh_boiler': 'true', 'g5b_combination_boiler': 'true', 'g5bl_kitchen': 'true'},
    });
    final text = _screen(doc, 'G', 'group_g5_water_heating_93').phrases.join('\n');
    expect(text, contains('The water heating installations were not tested, and I recommend a test prior to purchase commitment'));
    expect(text, contains('The Gas Safe, OFTEC or other registered engineer should leave appropriate documentation'));
  });

  test('Risks: J2 has ticks of its own (Contamination, Flooding) and the grounds lines of the other screens follow them', () {
    final doc = _report({
      'activity_risks_risk_to_building_': {'cb_j1_no_movement': 'true'},
      'activity_risks_risk_to_grounds_': {'cb_j2_flooding': 'true'},
      'activity_risks_risk_to_people_': {'cb_j3_stairs': 'true'},
      'activity_risks_other_': {'cb_airport': 'true'},
      'activity_grounds_other_grounds': {'actv_type': 'Sloping', 'actv_j2_slope': 'gently'},
    });
    final ids = _section(doc, 'J').screens.map((s) => s.screenId).toList();
    expect(ids.where((i) => i.contains('grounds')).toList(), ['activity_risks_risk_to_grounds_']);
    expect(ids.indexOf('activity_risks_risk_to_building_'), lessThan(ids.indexOf('activity_risks_risk_to_grounds_')));
    expect(ids.indexOf('activity_risks_risk_to_grounds_'), lessThan(ids.indexOf('activity_risks_risk_to_people_')));
    final j2 = _screen(doc, 'J', 'activity_risks_risk_to_grounds_').phrases;
    expect(j2.first, startsWith('Flooding: Your legal adviser should make further enquiries'));
    expect(j2.last, startsWith('Sloping Ground: The property may be situated on gently sloping ground.'));
  });

  test('Risks: Influencing trees is listed under J1 (client 11 Dec 2026), not J2', () {
    final doc = _report({
      'activity_risks_risk_to_building_': {'cb_j1_trees_close': 'true'},
      'activity_other_repair_nearby_trees': {'actv_condition': 'Defects noted', 'actv_j2_tree_size': 'large'},
    });
    final j1 = _screen(doc, 'J', 'activity_risks_risk_to_building_').phrases.join('\n');
    expect(j1, contains('Influencing trees: There are large trees within influencing distance of the property.'));
    expect(_section(doc, 'J').screens.map((s) => s.screenId), isNot(contains('derived_j2_risk_to_grounds')));
  });

  test('About Property ends with Facilities and Local Environment, after Road and Noisy Area (client file of 12 Dec 2026)', () {
    final doc = _report({
      'activity_property_local_environment': {'cb_a4_lenv': 'true', 'a4_lenv_0_none': 'true'},
      'activity_property_facelities': {'cb_a4_facilities': 'true', 'a4_facilities_0_schools': 'true'},
      'activity_property_is_noisy_area': {'cb_a4_noise': 'true', 'a4_noise_0_major_roads': 'true'},
      'activity_property_private_road': {'cb_a4_road': 'true', 'a4_road_0_adopted_public_road': 'true'},
      'activity_property_location': {'cb_a4_location': 'true', 'a4_location_0_rural_location': 'true'},
    });
    final ids = _section(doc, 'D').screens.map((s) => s.screenId).where((i) => i.startsWith('activity_property_')).toList();
    expect(ids, [
      'activity_property_location',
      'activity_property_private_road',
      'activity_property_is_noisy_area',
      'activity_property_facelities',
      'activity_property_local_environment',
    ]);
  });
}
