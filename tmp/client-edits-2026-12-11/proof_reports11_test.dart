// Not part of the suite: the real PDF and Word Inspection report for the client file of 11 Dec 2026, every screen of her list filled in.
//   flutter test tmp/client-edits-2026-12-11/proof_reports11_test.dart
// Output: tmp/client-edits-2026-12-11/report/inspection.{pdf,docx}
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/report_export/data/services/docx_generator_service.dart';
import 'package:survey_scriber/features/report_export/data/services/pdf_generator_service.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.docs);
  final String docs;
  @override
  Future<String?> getApplicationDocumentsPath() async => docs;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _Paths(Directory('tmp/valuation_export_app_documents').absolute.path);
  final out = Directory('tmp/client-edits-2026-12-11/report')..createSync(recursive: true);

  test('Inspection report: her list of 11 Dec 2026', () async {
    // her portal wording of 11 Dec for the sentences of her sample, on top of the built-in bank (what the phones have live)
    final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v.toString()));
    bank.addAll({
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
    });
    final engine = InspectionPhraseEngine(bank);
    final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
    final answers = <String, Map<String, String>>{
      'activity_property_flate': {'actv_a2_floor': 'First floor', 'actv_a2_storeys': 'Three', 'actv_a2_access': 'Communal door', 'actv_a2_elevation': 'Front'},
      'activity_property_construction': {'cb_a3_type': 'true', 'a3_type_0_cavity_wall': 'true'},
      'activity_property_roof': {'cb_a3_roof_type': 'true', 'a3_roof_type_0_pitched': 'true', 'a3_roof_type_1_prefabricated_trussed_rafters': 'true', 'cb_a3_roof_cover': 'true', 'a3_roof_cover_0_concrete_tiles': 'true'},
      'activity_extended_wall': {'cb_a3_ext_walls': 'true', 'a3_ext_walls_0_cavity_brick': 'true'},
      'activity_internal_wall': {'cb_a3_int_walls': 'true', 'a3_int_walls_0_solid_masonry': 'true', 'a3_int_walls_0_timber_stud_partitions': 'true'},
      'activity_construction_floor': {'cb_a3_floors': 'true', 'a3_floors_0_solid_concrete': 'true', 'a3_floors_0_suspended_timber': 'true'},
      'activity_construction_window': {'cb_a3_windows': 'true', 'a3_windows_0_pvcu': 'true', 'a3_windows_1_double': 'true'},
      'activity_topography': {'android_material_design_spinner': 'Level'},
      'activity_front_garden': {'cb_front_type': 'true', 'front_type_0_paving': 'true', 'cb_front_fence': 'true', 'front_fence_0_timber_fencing': 'true'},
      'activity_rear_garden': {'cb_rear_type': 'true', 'rear_type_0_lawn': 'true', 'rear_type_0_paving': 'true', 'cb_rear_fence': 'true', 'rear_fence_0_timber_fencing': 'true'},
      'activity_parking__parking': {'a4_pp_k_private': 'true', 'cb_a4_pp_paid': 'true'},
      'activity_other_service': {'a3_os_none': 'true'},
      'activity_property_local_environment': {'a4_lenv_0_none': 'true'},
      'activity_property_facelities': {'cb_a4_facilities': 'true', 'a4_facilities_0_schools': 'true', 'a4_facilities_0_shops': 'true'},
      'activity_property_private_road': {'cb_a4_road': 'true', 'a4_road_0_adopted_public_road': 'true'},
      'activity_property_is_noisy_area': {'cb_a4_noise': 'true', 'a4_noise_0_major_roads': 'true'},
      'activity_outside_property_stacks': {'st_brick': 'true', 'pot_clay': 'true', 'actv_stack_number': 'One'},
      'activity_in_side_property_wap_removed_wall': {
        'f3ia_removed': 'true',
        'f3ia_loc_lounge': 'true',
        'f3ia_loc_dining_room': 'true',
        'actv_ia_outcome': 'Defects noted',
        'f3iad_loc_lounge': 'true',
        'f3iad_cracking': 'true',
      },
      'activity_inside_property_other_main_screen': {'cb_property_is_flat': 'true'},
      'activity_services_water_heating_gas_heating': {
        'cb_wh_boiler': 'true',
        'g5b_combination_boiler': 'true',
        'g5bl_kitchen': 'true',
        'actv_g5_availability': 'Not available',
        'actv_g5_unavailable_reason': 'the boiler was switched off',
        'cb_wh_service_reports': 'true',
      },
      'activity_risks_risk_to_building_': {'cb_j1_no_movement': 'true', 'cb_j1_damp_repair': 'true', 'cb_j1_decay_investigate': 'true', 'j1_decay_staircase': 'true', 'j1_decay_roof': 'true', 'cb_j1_trees_close': 'true'},
      'activity_risks_risk_to_grounds_': {'cb_j2_contamination_radon': 'true', 'cb_j2_flooding': 'true'},
      'activity_risks_risk_to_people_': {'cb_j3_stairs': 'true', 'cb_j3_cladding': 'true'},
      'activity_risks_other_': {'cb_airport': 'true', 'cb_train_station': 'true'},
      'activity_grounds_other_grounds': {'actv_type': 'Sloping', 'actv_j2_slope': 'gently'},
      'activity_other_repair_nearby_trees': {'actv_condition': 'Defects noted', 'actv_j2_tree_size': 'large'},
    };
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
    final logo = File('tmp/client-edits-2026-12-11/client_image1.png').readAsBytesSync();
    final config = ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false, reportCompanyName: 'Francis Blackstone Surveyors', reportCompanyLogo: logo);
    final doc = ReportBuilder(inspectionPhraseEngine: engine).build(
      V2RawReportData(
        survey: survey,
        tree: tree,
        allAnswers: answers,
        screenStates: {for (final k in answers.keys) k: true},
        photoFilePaths: const [],
        signatureRows: const [],
      ),
      config,
    );
    final pdf = await PdfGeneratorService(config).generatePdf(doc);
    File('${out.path}/inspection.pdf').writeAsBytesSync(pdf.bytes);
    final docx = await DocxGeneratorService(config).generateDocx(doc);
    File('${out.path}/inspection.docx').writeAsBytesSync(docx.bytes);
  });
}
