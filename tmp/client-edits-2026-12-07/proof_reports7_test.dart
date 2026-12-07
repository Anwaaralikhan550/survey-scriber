// Not part of the suite: the real PDF and Word Valuation report for the client message of 7 Dec 2026.
//   flutter test tmp/client-edits-2026-12-07/proof_reports7_test.dart
// Output: tmp/client-edits-2026-12-07/report/valuation.{pdf,docx}
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';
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
  final out = Directory('tmp/client-edits-2026-12-07/report')..createSync(recursive: true);
  const config = ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false, reportCompanyName: 'Francis Blackstone Surveyors');

  test('Valuation report: every screen of the 7 Dec list', () async {
    final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
    final answers = <String, Map<String, String>>{
      'activity_outside_property_stacks': {'st_brick': 'true', 'actv_stack_appearance': 'original', 'pot_clay': 'true', 'pot_cowls': 'true', 'actv_stack_number': 'Two', 'android_material_design_spinner3': 'Good'},
      kValuationRoofScreen: {'actv_roof_type': 'Pitched', 'cb_main_building': 'true', 'actv_roof_age': 'Original', 'cb_natural': 'true', 'actv_condition': 'Fair'},
      kValuationWallsScreen: {'actv_wall_type': 'Solid brick', 'e4w_loc_main_building': 'true', 'et_thickness': '280', 'wf_rendered': 'true', 'actv_condition': 'Good'},
      'activity_outside_property_windows_aboutwindow': {'e5t_pvcu': 'true', 'e5g_double_glazing': 'true', 'actv_condition': 'Reasonable'},
      'activity_inside_property_limitation': {'cb_f0_concealed': 'true', 'cb_f0_roofspace': 'true', 'cb_f0_visual': 'true', 'cb_f0_limited': 'true', 'f0l_furniture': 'true', 'f0l_stored_items': 'true'},
      'activity_inside_property_wap_walls': {'f3m_solid_masonry': 'true', 'actv_condition': 'Good', 'cb_paint_di': 'true', 'actv_condition_dec_int': 'Fair', 'et_notes_dec_int': 'some peeling to the hall ceiling', 'actv_damp_meter': 'Damp Not Found'},
      'activity_in_side_property_floors_about_floor': {'f4f_carpet': 'true', 'f4f_floorboards': 'true', 'actv_condition': 'Good'},
      'activity_service_about_electricity': {'cb_electricity_not_inspected': 'true', 'cb_fuse_not_inspected': 'true', 'cb_dated_electrical_system': 'true'},
      'activity_services_main_gas': {'cb_gas_smell_noted': 'true', 'cb_gas_supply_is_capped_off': 'true', 'cb_dated_gas': 'true'},
      'activity_services_water_main_water': {'actv_g3_stopcock': 'Not found', 'cb_lead_rising': 'true'},
      'activity_services_heating_about_heating': {'cb_no_heating': 'true', 'g4b_combination_boiler': 'true', 'g4b_conventional_boiler': 'true', 'cb_old_boiler': 'true', 'cb_room_heaters': 'true', 'g4r_oil_filled': 'true'},
      'activity_services_water_heating_gas_heating': {'cb_wh_not_found': 'true', 'cb_wh_communal': 'true', 'cb_poor_cylinder_condition': 'true'},
      'activity_services_drainage': {'cb_public_system': 'true', 'cb_dr_chamber': 'true', 'g6cf_recent_blockage': 'true'},
      'general_remarks': {'et_general_remarks': 'The property is in a sound condition for its age.'},
    };
    final survey = Survey(
      id: 'v',
      title: '45 Bird Court, Kent',
      type: SurveyType.valuation,
      status: SurveyStatus.completed,
      createdAt: DateTime(2026, 12, 7),
      address: '45 Bird Court, Kent',
      clientName: 'Dan Baker',
      jobRef: 'VL1456',
    );
    final doc = ReportBuilder(valuationPhraseEngine: ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync()))).build(
      V2RawReportData(survey: survey, tree: tree, allAnswers: answers, screenStates: const {}, photoFilePaths: const [], signatureRows: const []),
      config,
    );
    final pdf = await PdfGeneratorService(config).generatePdf(doc);
    File('${out.path}/valuation.pdf').writeAsBytesSync(pdf.bytes);
    final docx = await DocxGeneratorService(config).generateDocx(doc);
    File('${out.path}/valuation.docx').writeAsBytesSync(docx.bytes);
  });
}
