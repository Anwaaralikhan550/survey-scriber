// Screens the client folded into one (3 Dec 2026): in the report the merged screen is one element, and it keeps the paragraphs
// each of its parts had when they were screens of their own.
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';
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
  PathProviderPlatform.instance = _Paths(Directory.systemTemp.createTempSync('val_merged_').path);

  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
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
  const config = ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false);

  ReportScreen screenOf(Map<String, Map<String, String>> answers, String id) {
    final doc = ReportBuilder(valuationPhraseEngine: ValuationPhraseEngine()).build(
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
    return [for (final s in doc.sections) ...s.screens].firstWhere((s) => s.screenId == id);
  }

  test('Main Walls is one element: the type and condition are one paragraph, each sub another', () {
    final screen = screenOf({
      kValuationWallsScreen: {
        'actv_wall_type': 'Cavity brick',
        'actv_condition': 'Good',
        'e4c_timber_cladding': 'true',
        'cb_wall_tie_corrosion': 'true',
      },
    }, kValuationWallsScreen);
    expect(screen.title, 'Main Walls');
    final engine = ValuationPhraseEngine();
    final groups = engine.buildPhraseGroups(kValuationWallsScreen, {
      'actv_wall_type': 'Cavity brick',
      'actv_condition': 'Good',
      'e4c_timber_cladding': 'true',
      'cb_wall_tie_corrosion': 'true',
    });
    expect(groups.map((g) => g.screen), [
      'activity_outside_property_main_walls_about_wall__cavity_brick_wall',
      'activity_outside_property_main_walls_cladding',
      'activity_outside_property_main_walls_ews1',
      'activity_outside_property_main_walls_damp',
      'activity_outside_property_main_walls_movements',
      'activity_outside_property_main_wall_repairs_near_by_tress',
      'val_wall_tie_corrosion',
    ]);
    final printing = groups.where((g) => g.phrases.isNotEmpty).toList();
    expect(printing.length, 3);
    expect(screen.phrases.length, 3, reason: 'one paragraph for the type and condition, one for Cladding, one for Wall Tie Corrosion');
    expect(screen.phrases.first, startsWith('Description: The external walls of the building are constructed of cavity brick walls.'));
    expect(screen.phrases.first, contains('Condition: Where visible, the walls appear in good condition'));
    expect(screen.phrases[1], startsWith('Cladding:'));
  });

  test('Floor holds DPC and Sub Floor Vents: their sentences come after the floor sentence, in the same element', () {
    final screen = screenOf({
      'val_floor_ext': {'cb_f_concrete': 'true', 'cb_eng_brick': 'true', 'actv_sub_floor_vents': 'Adequate'},
    }, 'val_floor_ext');
    expect(screen.phrases.length, greaterThanOrEqualTo(3));
    final floor = screen.phrases.indexWhere((p) => p.startsWith('Floors are of'));
    final dpc = screen.phrases.indexWhere((p) => p.toLowerCase().contains('damp proof course'));
    final vents = screen.phrases.indexWhere((p) => p.toLowerCase().contains('sub-floor ventilation'));
    expect(floor, 0);
    expect(dpc, greaterThan(floor));
    expect(vents, greaterThan(dpc));
  });

  test('a survey saved on the earlier screens reads into the merged element (answers held on the old ids)', () {
    // The repository merges these before the report reads them; the sample here does the same by hand.
    final held = {
      'activity_outside_property_main_walls_about_wall': {'actv_condition': 'Good'},
      'activity_outside_property_main_walls_cladding': {'e4c_timber_cladding': 'true'},
    };
    final merged = mergeValuationAnswers(kValuationWallsScreen, const {}, held);
    final screen = screenOf({...held, kValuationWallsScreen: merged}, kValuationWallsScreen);
    expect(screen.phrases.first, startsWith('Description: The external walls of the building are constructed of solid brick walls.'));
    expect(screen.phrases.length, 2);
  });
}
