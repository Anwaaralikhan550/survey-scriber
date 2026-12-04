// Not part of the suite: makes the real PDF and Word reports for the proof pack of "Valuation Edit Dec3 (1).docx".
//   flutter test tmp/client-edits-2026-12-04b/proof_reports_test.dart
// Output: tmp/client-edits-2026-12-04b/report/{valuation,inspection}.{pdf,docx}
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';
import 'package:survey_scriber/features/report_export/data/services/docx_generator_service.dart';
import 'package:survey_scriber/features/report_export/data/services/pdf_generator_service.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_document.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';


class _Paths extends PathProviderPlatform {
  _Paths(this.docs);
  final String docs;
  @override
  Future<String?> getApplicationDocumentsPath() async => docs;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  // the PDF needs the cached fonts
  PathProviderPlatform.instance = _Paths(Directory('tmp/valuation_export_app_documents').absolute.path);
  final out = Directory('tmp/client-edits-2026-12-04b/report')..createSync(recursive: true);
  const config = ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false, reportCompanyName: 'Francis Blackstone Surveyors');

  Future<void> write(String name, ReportDocument doc) async {
    final pdf = await PdfGeneratorService(config).generatePdf(doc);
    File('${out.path}/$name.pdf').writeAsBytesSync(pdf.bytes);
    final docx = await DocxGeneratorService(config).generateDocx(doc);
    File('${out.path}/$name.docx').writeAsBytesSync(docx.bytes);
  }

  test('Valuation report', () async {
    final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
    // the screens this round changed, on the ids the form has now (the sample answers of earlier rounds use the old screen ids)
    final answers = <String, Map<String, String>>{
      'valuation': {'et_purchase_price': '635000', 'et_reinstatement_value': '517000'},
      'general_remarks': {'et_general_remarks': 'The property is in a sound condition for its age.'},
      'activity_outside_property_stacks': {'st_brick': 'true', 'actv_stack_appearance': 'original', 'android_material_design_spinner3': 'Good'},
      kValuationRoofScreen: {
        'actv_roof_type': 'Pitched',
        'cb_main_building': 'true',
        'cb_natural': 'true',
        'actv_condition': 'Fair',
        'cb_mineral_felt': 'true',
        'actv_condition_flat': 'Poor',
        'cb_lead_fl': 'true',
        'actv_condition_flashings': 'Good',
      },
      kValuationWallsScreen: {
        'actv_wall_type': 'Cavity brick',
        'actv_condition': 'Good',
        'e4c_timber_cladding': 'true',
        'cb_wall_tie_corrosion': 'true',
      },
      'val_floor_ext': {'cb_f_concrete': 'true', 'actv_condition_floor_ext': 'Fair', 'cb_felt_dpc': 'true', 'actv_sub_floor_vents': 'Adequate'},
      'activity_inside_property_about_roof_structure': {'f1d_traditional_cut_timber': 'true', 'f1r_wet_rot': 'true'},
      'activity_inside_property_wap_walls': {'f3m_solid_masonry': 'true', 'cb_paint_di': 'true', 'actv_condition_dec_int': 'Good', 'actv_damp_meter': 'Damp Not Found'},
      // the consumer unit by number of places
      'activity_service_about_electricity': {'g1c_under_the_stairs': 'true', 'g1c_in_the_entrance_hall': 'true'},
    };
    final survey = Survey(
      id: 'v',
      title: '54 Gas Lane, Dartford',
      type: SurveyType.valuation,
      status: SurveyStatus.completed,
      createdAt: DateTime(2026, 12, 4),
      address: '54 Gas Lane, Dartford, Kent',
      clientName: 'Dan Baker',
      jobRef: 'VL1433',
    );
    final doc = ReportBuilder(valuationPhraseEngine: ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync()))).build(
      V2RawReportData(survey: survey, tree: tree, allAnswers: answers, screenStates: const {}, photoFilePaths: const [], signatureRows: const []),
      config,
    );
    await write('valuation', doc);
  });

  test('Inspection report with the priority lines and the singular/plural sentences', () async {
    final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v.toString()));
    final engine = InspectionPhraseEngine(bank);
    final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
    VerbatimRule rule(String id) => kVerbatimRules.firstWhere((r) => r.id == id);
    // the answers that fire a rule (its gate and the first choice of every token), with [n] choices of the counted token
    Map<String, String> answersFor(String ruleId, {String? counted, int n = 1}) {
      final r = rule(ruleId);
      final a = <String, String>{};
      if (r.whenField != null) a[r.whenField!] = r.whenValue!;
      for (final t in r.tokens) {
        if (t.constant != null) continue;
        if (t.dropdown != null) {
          a[t.dropdown!] = t.dropdownOptions.first;
        } else if (t.text != null) {
          a[t.text!] = 'sample';
        } else {
          a[t.options.keys.first] = 'true';
        }
      }
      if (counted != null) {
        final t = r.tokens.firstWhere((x) => x.token == counted);
        a.removeWhere((k, _) => t.options.containsKey(k));
        for (final id in t.options.keys.take(n)) {
          a[id] = 'true';
        }
      }
      return a;
    }

    const p = 'actv_recommended_priority';
    final answers = <String, Map<String, String>>{
      // singular and plural
      'activity_outside_property_stacks': {'actv_stack_number': 'Two', 'st_brick': 'true', 'actv_stack_appearance': 'original', 'st_pot_clay': 'true'},
      'activity_service_about_electricity': answersFor('g1_cu', counted: '{ELE_CU_LOCATION}', n: 2),
      rule('f5_vented').screen: answersFor('f5_vented', counted: '{BLOCKED_LOCATIONS}', n: 1),
      rule('e5_fire_trap').screen: answersFor('e5_fire_trap', counted: '{FIRE_LOCATIONS}', n: 2),
      // the priority line on repair screens
      'activity_outside_property_windows_repairs_repair_window': {'e5rl_lounge': 'true', 'e5rd_are_rotten': 'true', p: 'Short-term'},
      'activity_outside_property_roof_repair_tiles': {'actv_condition': 'Repair now', 'rc_rt_loose': 'true', 'rc_rt_missing': 'true', p: 'Urgent'},
      'activity_outside_property_repair_flashing': {'android_material_design_spinner4': 'Repaired now', 'cb_is_causing_dump': 'true', p: 'Immediate'},
      'activity_outside_property_roof_repair_flat_roof': {p: 'Monitor'},
      'activity_inside_property_repair_timber_rot': {p: 'Investigate'},
      'activity_in_side_property_floors_repair_floor_repair': {...answersFor('f4_repair', counted: '{FLOOR_DEFECTS}', n: 2), p: 'Planned'},
    };
    final survey = Survey(
      id: 'i',
      title: '12 High Street, Leeds',
      type: SurveyType.inspection,
      status: SurveyStatus.completed,
      createdAt: DateTime(2026, 12, 4),
      address: '12 High Street, Leeds, LS1 4AB',
      clientName: 'Grace Hill',
      jobRef: 'HS2026',
    );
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
    await write('inspection', doc);
  });
}
