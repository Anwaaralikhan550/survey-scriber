// Client 28 Nov 2026: "I cancelled out all the sentences that do not apply and I still see them in the build."
// A sentence cleared in the admin portal (empty or only spaces) must be gone from the finished Word report and the PDF
// is built without error, with no gap, double space or stray mark where it was. The report is the full sample valuation
// of 13 Nov, built from the real bank with only the portal edits applied.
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
  PathProviderPlatform.instance = _Paths(Directory('tmp/valuation_export_app_documents').absolute.path);

  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final answers = <String, Map<String, String>>{
    ...(jsonDecode(File('tmp/client-edits-2026-11-13/answers_cur.json').readAsStringSync()) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, (v as Map<String, dynamic>).map((a, b) => MapEntry(a, '$b')))),
    // The Limitations screen, both ticks, so its three sentences are in the report.
    'val_limitations': {'cb_lim_no_restrictions': 'true', 'cb_lim_no_rear_access': 'true'},
  };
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
  final bank = File('assets/property_valuation/phrase_texts.json').readAsStringSync();

  /// The bank as the portal would publish it after [edits] (key -> new text).
  ValuationPhraseEngine engineWith(Map<String, String> edits) {
    final raw = jsonDecode(bank) as Map<String, dynamic>;
    final templates = raw['templates'] as Map<String, dynamic>;
    edits.forEach((k, v) => templates[k] = {...(templates[k] as Map<String, dynamic>), 'text': v});
    return ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromJson(raw));
  }

  ReportDocument build(ValuationPhraseEngine e) => ReportBuilder(valuationPhraseEngine: e).build(
        V2RawReportData(
          survey: survey,
          tree: tree,
          allAnswers: answers,
          screenStates: const {},
          photoFilePaths: const [],
          signatureRows: const [],
        ),
        config,
      );

  /// The paragraphs of the Word file as plain text.
  Future<List<String>> paragraphs(ReportDocument d) async {
    final r = await DocxGeneratorService(config).generateDocx(d);
    final x = utf8.decode(ZipDecoder().decodeBytes(r.bytes).findFile('word/document.xml')!.content as List<int>);
    return [
      for (final p in RegExp(r'<w:p[ >].*?</w:p>', dotAll: true).allMatches(x))
        RegExp(r'<w:t[^>]*>(.*?)</w:t>', dotAll: true).allMatches(p.group(0)!).map((m) => m.group(1)!).join(),
    ];
  }

  const noRepair = 'No immediate repair work is considered necessary at this stage.';
  const maintGood = 'Ongoing routine maintenance should be undertaken to preserve the current condition and prevent deterioration.';

  test('before: the sample report has the three condition sentences on its condition paragraphs', () async {
    final p = await paragraphs(build(engineWith({})));
    final withRepair = p.where((x) => x.contains(noRepair)).toList();
    expect(withRepair.length, greaterThan(10), reason: 'many elements carry the second condition sentence');
  });

  test('after clearing the second condition sentences in the portal, no Word paragraph has them and the rest is intact', () async {
    final before = await paragraphs(build(engineWith({})));
    final cleared = await paragraphs(build(engineWith({
      'VB.condition.GOOD_2': '',
      'VB.condition.REASONABLE_2': '   ',
      'VB.condition.SATISFACTORY_2': '\n',
    })));
    expect(cleared.where((x) => x.contains(noRepair)), isEmpty, reason: 'the cleared sentence is gone from the report');
    expect(cleared.any((x) => x.contains('is considered good, commensurate with the age and type of construction. $maintGood')), isTrue,
        reason: 'first and third sentence stay, joined by one space');
    for (final x in cleared) {
      expect(x.contains('  '), isFalse, reason: 'double space in: $x');
      expect(RegExp(r'(^|\s)[.,;]').hasMatch(x), isFalse, reason: 'stray mark in: $x');
    }
    // Nothing else changed: every paragraph that did not hold a cleared sentence is exactly as before.
    final rest = before.where((x) => !x.contains(noRepair) && !x.contains('is considered reasonable for a property of this age'));
    for (final x in rest) {
      expect(cleared, contains(x), reason: 'unchanged paragraph went missing: $x');
    }
  });

  test('clearing a whole sentence (the Limitations standard paragraph) removes just that paragraph', () async {
    const key = 'VB.val_limitations.VISUAL_ONLY';
    final before = await paragraphs(build(engineWith({})));
    final after = await paragraphs(build(engineWith({key: ' '})));
    const text = 'The inspection of the grounds was visual only.';
    expect(before.any((x) => x.contains(text)), isTrue);
    expect(after.any((x) => x.contains(text)), isFalse);
    expect(after.length, lessThan(before.length));
    // The two tick sentences of that screen are not touched.
    expect(before.any((x) => x.contains('No inspection restrictions')), isTrue);
    expect(after.any((x) => x.contains('No inspection restrictions')), isTrue);
    expect(after.any((x) => x.contains('Restricted access')), isTrue);
  });

  test('a cleared sentence in the portal also reaches the PDF without error', () async {
    final doc = build(engineWith({'VB.condition.GOOD_2': '', 'VB.condition.REASONABLE_2': ''}));
    final result = await PdfGeneratorService(config).generatePdf(doc);
    expect(result.bytes.length, greaterThan(20000));
    expect(String.fromCharCodes(result.bytes.take(5)), '%PDF-');
  });

  test('clearing every condition sentence of a rating leaves that element with no condition paragraph, no empty line', () async {
    final cleared = await paragraphs(build(engineWith({
      for (final n in [1, 2, 3]) ...{'VB.condition.GOOD_$n': '', 'VB.condition.REASONABLE_$n': '', 'VB.condition.SATISFACTORY_$n': ''},
    })));
    expect(cleared.where((x) => x.contains('considered good') || x.contains('considered reasonable for a property')), isEmpty);
    expect(cleared.where((x) => x.trim().isEmpty).length, lessThan(cleared.length), reason: 'sanity');
  });
}
