// Remote editor and the screens the client folded into one (3 Dec 2026): a merged screen is one section of the editor with
// one block per paragraph; what is edited in the browser comes back onto that screen and the other screens are untouched.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';
import 'package:survey_scriber/features/report_editing/domain/report_blocks_mapper.dart';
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
  PathProviderPlatform.instance = _Paths(Directory.systemTemp.createTempSync('val_edit_').path);

  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final survey = Survey(
    id: 'a3071eed-7381-4040-9076-62efdbce1b87',
    title: '54 Gas Lane, Dartford',
    type: SurveyType.valuation,
    status: SurveyStatus.completed,
    createdAt: DateTime(2026, 12, 4),
    address: '54 Gas Lane, Dartford, Kent',
    clientName: 'Dan Baker',
    jobRef: 'VL1433',
  );
  const config = ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false);
  ReportDocument build() => ReportBuilder(valuationPhraseEngine: ValuationPhraseEngine()).build(
        V2RawReportData(
          survey: survey,
          tree: tree,
          allAnswers: {
            kValuationWallsScreen: {
              'actv_wall_type': 'Cavity brick',
              'actv_condition': 'Good',
              'e4c_timber_cladding': 'true',
              'cb_wall_tie_corrosion': 'true',
            },
            kValuationRoofScreen: {'actv_roof_type': 'Pitched', 'cb_main_building': 'true', 'cb_natural': 'true'},
          },
          screenStates: const {},
          photoFilePaths: const [],
          signatureRows: const [],
        ),
        config,
      );

  test('Main Walls is one section of the editor, one block per paragraph, in the order of the report', () {
    final doc = build();
    final sections = ReportBlocksMapper.toSections(doc);
    final walls = sections.singleWhere((s) => (s['key'] as String).endsWith('/$kValuationWallsScreen'));
    final blocks = (walls['blocks'] as List).cast<Map<String, dynamic>>();
    final texts = [for (final b in blocks) b['text'] as String];
    expect(texts.length, 3, reason: 'type and condition; cladding; wall tie corrosion');
    expect(texts[0], startsWith('Description: The external walls of the building are constructed of cavity brick walls.'));
    expect(texts[1], startsWith('Cladding:'));
    expect(texts[2], startsWith('Evidence of wall tie corrosion'));
  });

  test('an edit in the browser comes back on Main Walls only: a paragraph reworded, one removed', () {
    final doc = build();
    final sections = ReportBlocksMapper.toSections(doc);
    final before = ReportBlocksMapper.screenTexts(sections);
    final edited = [
      for (final s in sections)
        if ((s['key'] as String).endsWith('/$kValuationWallsScreen'))
          {
            ...s,
            'blocks': [
              {...(s['blocks'] as List)[0] as Map<String, dynamic>, 'text': 'The walls are cavity brick, checked on site.'},
              (s['blocks'] as List)[2],
            ],
          }
        else
          s,
    ];
    final after = ReportBlocksMapper.applyEdits(doc, edited);
    ReportScreen screen(ReportDocument d, String id) => [for (final s in d.sections) ...s.screens].firstWhere((x) => x.screenId == id);
    final walls = screen(after, kValuationWallsScreen);
    expect(walls.phrases, ['The walls are cavity brick, checked on site.', screen(doc, kValuationWallsScreen).phrases[2]]);
    // Roof Covering was not touched
    expect(screen(after, kValuationRoofScreen).phrases, screen(doc, kValuationRoofScreen).phrases);
    // the editor sees what changed and where
    final afterTexts = ReportBlocksMapper.screenTexts(ReportBlocksMapper.toSections(after));
    final changed = [for (final e in afterTexts.entries) if (before[e.key] != e.value) e.key];
    expect(changed.length, 1);
    expect(changed.single, endsWith('/$kValuationWallsScreen'));
  });
}
