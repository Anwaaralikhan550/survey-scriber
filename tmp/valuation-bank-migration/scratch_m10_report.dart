// Scratch (copied into test/ to run, then deleted): the full valuation report from a set of answers, as Word text, a
// .docx and a .pdf. Run on the code BEFORE the migration (worktree at 6746ead) and AFTER it, then compare the text.
//   OUT_DIR=<dir> ANSWERS=<json> flutter test test/_scratch_m10_report.dart --no-pub
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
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
  PathProviderPlatform.instance = _Paths('E:/survey-scriber/tmp/valuation_export_app_documents');

  test('build the report', () async {
    final out = Directory(Platform.environment['OUT_DIR']!)..createSync(recursive: true);
    final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
    final answers = (jsonDecode(File(Platform.environment['ANSWERS']!).readAsStringSync()) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as Map<String, dynamic>).map((a, b) => MapEntry(a, '$b'))));
    final survey = Survey(
      id: 'v',
      title: '54 Gas Lane, Dartford',
      type: SurveyType.valuation,
      status: SurveyStatus.completed,
      createdAt: DateTime(2026, 11, 28),
      address: '54 Gas Lane, Dartford, Kent',
      clientName: 'Dan Baker',
      jobRef: 'VL1433',
    );
    const config = ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false, reportCompanyName: 'Francis Blackstone Surveyors');
    final engine = ValuationPhraseEngine.catalog(
      ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync()),
    );
    final doc = ReportBuilder(valuationPhraseEngine: engine).build(
      V2RawReportData(survey: survey, tree: tree, allAnswers: answers, screenStates: const {}, photoFilePaths: const [], signatureRows: const []),
      config,
    );
    final docx = await DocxGeneratorService(config).generateDocx(doc);
    File('${out.path}/report.docx').writeAsBytesSync(docx.bytes);
    final x = utf8.decode(ZipDecoder().decodeBytes(docx.bytes).findFile('word/document.xml')!.content as List<int>);
    final text = [
      for (final p in RegExp(r'<w:p[ >].*?</w:p>', dotAll: true).allMatches(x))
        RegExp(r'<w:t[^>]*>(.*?)</w:t>', dotAll: true).allMatches(p.group(0)!).map((m) => m.group(1)!).join(),
    ].join('\n');
    File('${out.path}/report.txt').writeAsStringSync(text);
    final pdf = await PdfGeneratorService(config).generatePdf(doc);
    File('${out.path}/report.pdf').writeAsBytesSync(pdf.bytes);
  });
}
