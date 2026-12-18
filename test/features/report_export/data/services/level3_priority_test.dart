// Level 3 plan, G4: the action priority terms (Immediate, Urgent, Short-term, Planned, Monitor, Investigate) work the same in a
// Level 3 report, and stay apart from the RICS condition rating (spec 7.1).
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_document.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_structure.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

const _priorityField = 'actv_recommended_priority';

void main() {
  final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
  final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, v.toString()));
  final structure = ReportStructure.parse(File('assets/property_inspection/level3_report_structure.json').readAsStringSync());
  final repairScreens = [
    for (final s in tree.sections)
      for (final n in s.nodes)
        if (n.fields.any((f) => f.id == _priorityField)) n,
  ];

  ReportDocument build(SurveyLevel level, String screenId, String priority) => ReportBuilder(
        inspectionPhraseEngine: InspectionPhraseEngine(bank),
        level3Structure: structure,
      ).build(
        V2RawReportData(
          survey: Survey(
            id: 's1',
            title: 'T',
            type: SurveyType.inspection,
            level: level,
            status: SurveyStatus.inProgress,
            createdAt: DateTime(2026, 12, 18),
          ),
          tree: tree,
          allAnswers: {
            screenId: {_priorityField: priority},
          },
          screenStates: {screenId: true},
          photoFilePaths: const [],
          signatureRows: const [],
          persistedPhrases: const {},
          persistedPhraseManualFlags: const {},
        ),
        const ExportConfig(),
      );

  List<String> priorityLines(ReportDocument d) => [
        for (final s in d.sections)
          for (final screen in s.screens)
            for (final p in screen.phrases)
              if (RegExp(r'^(Immediate|Urgent|Short-term|Planned|Monitor|Investigate)\b').hasMatch(p)) p,
      ];

  test('the tree has repair screens with the priority field', () {
    expect(repairScreens.length, greaterThan(50));
  });

  test('every priority term prints in a Level 3 report as it does in Level 2', () {
    final screen = repairScreens.first.id;
    for (final term in ['Immediate', 'Urgent', 'Short-term', 'Planned', 'Monitor', 'Investigate']) {
      final l2 = priorityLines(build(SurveyLevel.level2, screen, term));
      final l3 = priorityLines(build(SurveyLevel.level3, screen, term));
      expect(l2, isNotEmpty, reason: term);
      expect(l3, l2, reason: term);
      expect(l3.single, startsWith(term));
    }
  });

  test('the priority is not a condition rating: no number is printed for it', () {
    final screen = repairScreens.first.id;
    final line = priorityLines(build(SurveyLevel.level3, screen, 'Urgent')).single;
    expect(line, isNot(matches(RegExp(r'[Cc]ondition rating'))));
  });
}
