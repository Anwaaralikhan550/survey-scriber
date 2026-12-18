// Level 3 step L1.3: the report's cover and running header follow the survey's level. Level 2 stays as it was.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/report_export/data/services/docx_generator_service.dart';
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

Survey _survey(SurveyType type, SurveyLevel level) => Survey(
      id: 's1',
      title: 'Test Property',
      type: type,
      level: level,
      status: SurveyStatus.inProgress,
      createdAt: DateTime(2026, 12, 18),
      address: '1 High St',
      clientName: 'Ann',
    );

final _tree = InspectionTreePayload(
  sections: [
    InspectionSectionDefinition(
      key: 'E',
      title: 'Outside Property',
      description: 'External',
      nodes: const [
        InspectionNodeDefinition(
          id: 'activity_roof',
          title: 'Roof',
          type: InspectionNodeType.screen,
          fields: [
            InspectionFieldDefinition(id: 'field_notes', label: 'Notes', type: InspectionFieldType.text),
          ],
        ),
      ],
    ),
  ],
);

ReportDocument _build(Survey survey) => ReportBuilder().build(
      V2RawReportData(
        survey: survey,
        tree: _tree,
        allAnswers: const {},
        screenStates: const {},
        photoFilePaths: const [],
        signatureRows: const [],
        persistedPhrases: const {},
        persistedPhraseManualFlags: const {},
      ),
      const ExportConfig(),
    );

Future<String> _part(ReportDocument doc, String part) async {
  final result = await DocxGeneratorService(const ExportConfig()).generateDocx(doc);
  final file = ZipDecoder().decodeBytes(result.bytes).findFile(part)!;
  return utf8.decode(file.content as List<int>);
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _Paths(Directory.systemTemp.createTempSync('l3_cover_').path);

  group('survey and level names', () {
    test('Level 2 names are the ones the app always printed', () {
      final s = _survey(SurveyType.inspection, SurveyLevel.level2);
      expect(s.reportLevel, 'Level 2 Home Survey');
      expect(s.reportTitle, 'Home Buyer Report');
    });

    test('Level 3 names', () {
      final s = _survey(SurveyType.inspection, SurveyLevel.level3);
      expect(s.reportLevel, 'Level 3 Building Survey');
      expect(s.reportTitle, 'Building Survey Report');
    });

    test('a valuation never prints a level, whatever its level field says', () {
      final s = _survey(SurveyType.valuation, SurveyLevel.level3);
      expect(s.isLevel3, isFalse);
      expect(s.reportLevel, 'Level 2 Home Survey'); // not shown: the valuation cover has its own lines
    });
  });

  group('report document', () {
    test('a Level 2 survey builds the document it always did', () {
      final meta = _build(_survey(SurveyType.inspection, SurveyLevel.level2)).surveyMeta;
      expect(meta.reportLevel, 'Level 2 Home Survey');
      expect(meta.reportTitle, 'Home Buyer Report');
    });

    test('a Level 3 survey builds a Level 3 document', () {
      final doc = _build(_survey(SurveyType.inspection, SurveyLevel.level3));
      expect(doc.reportType, ReportType.inspection);
      expect(doc.surveyMeta.reportLevel, 'Level 3 Building Survey');
      expect(doc.surveyMeta.reportTitle, 'Building Survey Report');
    });
  });

  group('Word file', () {
    test('Level 3 cover and page header', () async {
      final doc = _build(_survey(SurveyType.inspection, SurveyLevel.level3));
      final cover = await _part(doc, 'word/document.xml');
      expect(cover, contains('Building Survey Report'));
      expect(cover, contains('Level 3 Building Survey'));
      expect(cover, isNot(contains('Home Buyer Report')));
      expect(cover, isNot(contains('Level 2')));
      final header = await _part(doc, 'word/header1.xml');
      expect(header, contains('Level 3 Building Survey Report'));
      expect(header, isNot(contains('Level 2')));
    });

    test('Level 2 cover and page header are unchanged', () async {
      final doc = _build(_survey(SurveyType.inspection, SurveyLevel.level2));
      final cover = await _part(doc, 'word/document.xml');
      expect(cover, contains('Home Buyer Report'));
      expect(cover, contains('Level 2 Home Survey'));
      expect(cover, isNot(contains('Building Survey')));
      final header = await _part(doc, 'word/header1.xml');
      expect(header, contains('Level 2 Home Survey Report'));
    });
  });
}
