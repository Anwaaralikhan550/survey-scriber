// Level 3 plan, A4: the report carries the AI commentary the surveyor accepted, and only that.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/features/ai/domain/services/commentary_record.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/report_export/data/services/docx_generator_service.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_document.dart';
import 'package:survey_scriber/shared/domain/entities/section_ai_enhancement.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.docs);
  final String docs;
  @override
  Future<String?> getApplicationDocumentsPath() async => docs;
}

const _field = InspectionFieldDefinition(id: 'cond', label: 'Condition', type: InspectionFieldType.dropdown, options: ['Poor', 'Fair']);

final _tree = InspectionTreePayload(sections: [
  InspectionSectionDefinition(key: 'E', title: 'Outside Property', description: '', nodes: [
    InspectionNodeDefinition(id: 'lim_e', title: 'Limitations', type: InspectionNodeType.screen, fields: const [_field]),
    InspectionNodeDefinition(id: 'roof', title: 'Roof Covering', type: InspectionNodeType.screen, fields: const [_field]),
    InspectionNodeDefinition(id: 'group_e1_chimney', title: 'E1 Chimney', type: InspectionNodeType.group, fields: const []),
    InspectionNodeDefinition(
        id: 'stack', title: 'Stacks', type: InspectionNodeType.screen, fields: const [_field], parentId: 'group_e1_chimney'),
    InspectionNodeDefinition(
        id: 'pots', title: 'Pots', type: InspectionNodeType.screen, fields: const [_field], parentId: 'group_e1_chimney'),
  ]),
]);

const _phrases = {
  'roof': ['Several tiles have slipped.'],
  'stack': ['The chimney stack is leaning.'],
  'pots': ['The pots are cracked.'],
};

Map<String, Map<String, String>> _answers() => {
      'roof': {'cond': 'Poor'},
      'stack': {'cond': 'Poor'},
      'pots': {'cond': 'Fair'},
    };

String _hash(Map<String, Map<String, String>> answers, String screen, {String note = ''}) =>
    CommentaryRecord(_tree).hash(screen, answers, note);

SectionAiEnhancement _enh(String hash, {AiEnhancementStatus status = AiEnhancementStatus.approved, String text = 'The slipped tiles may allow water in.', String? edited}) {
  var e = SectionAiEnhancement(rev: 1, status: AiEnhancementStatus.suggested, suggestion: text, baseHash: hash);
  if (edited != null) e = e.withEdit(edited);
  return switch (status) {
    AiEnhancementStatus.approved => e.approve(),
    AiEnhancementStatus.rejected => e.reject(),
    AiEnhancementStatus.suggested => e,
  };
}

ReportDocument _build({
  required Map<String, Map<String, String>> answers,
  SurveyLevel level = SurveyLevel.level3,
  ExportConfig config = const ExportConfig(),
}) =>
    ReportBuilder().build(
      V2RawReportData(
        survey: Survey(
          id: 's1',
          title: 'T',
          type: SurveyType.inspection,
          level: level,
          status: SurveyStatus.inProgress,
          createdAt: DateTime(2026, 12, 18),
        ),
        tree: _tree,
        allAnswers: answers,
        screenStates: const {},
        photoFilePaths: const [],
        signatureRows: const [],
        persistedPhrases: _phrases,
        // the saved sentences are the surveyor's own wording, so the report prints them as they are
        persistedPhraseManualFlags: {for (final id in _phrases.keys) id: true},
      ),
      config,
    );

ReportScreen? _screen(ReportDocument d, String id) {
  for (final s in d.sections) {
    for (final sc in s.screens) {
      if (sc.screenId == id) return sc;
    }
  }
  return null;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _Paths(Directory.systemTemp.createTempSync('l3_comm_').path);

  group('accepted commentary prints', () {
    test('after the sentences of its screen, and the data shows where it begins', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof')).toJsonString();
      final doc = _build(answers: answers);
      final screen = _screen(doc, 'roof')!;
      expect(screen.phrases, ['Several tiles have slipped.', 'The slipped tiles may allow water in.']);
      expect(screen.aiPhraseStart, 1);
      expect(doc.aiCommentaryIncluded, 1);
      expect(doc.aiCommentaryNeedsReview, 0);
    });

    test('the surveyor\'s own version prints, not the AI\'s', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof'), edited: 'My own words about the roof.').toJsonString();
      final screen = _screen(_build(answers: answers), 'roof')!;
      expect(screen.phrases.last, 'My own words about the roof.');
      expect(screen.phrases.join(' '), isNot(contains('may allow water in')));
    });

    test('a text of several paragraphs prints as several paragraphs', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] =
          _enh(_hash(answers, 'roof'), edited: 'First paragraph.\n\nSecond paragraph.\n   \nThird paragraph.').toJsonString();
      final screen = _screen(_build(answers: answers), 'roof')!;
      expect(screen.phrases.sublist(1), ['First paragraph.', 'Second paragraph.', 'Third paragraph.']);
    });

    test('a screen inside a merged group adds its commentary to the group', () {
      final answers = _answers();
      answers['pots']![kAiEnhancementKey] = _enh(_hash(answers, 'pots'), text: 'The cracked pots may let water in.').toJsonString();
      final doc = _build(answers: answers);
      expect(doc.aiCommentaryIncluded, 1);
      final all = [for (final s in doc.sections) for (final sc in s.screens) ...sc.phrases];
      expect(all, contains('The cracked pots may let water in.'));
    });
  });

  group('what is left out, and counted', () {
    test('a suggestion the surveyor has not decided on', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof'), status: AiEnhancementStatus.suggested).toJsonString();
      final doc = _build(answers: answers);
      expect(_screen(doc, 'roof')!.phrases, ['Several tiles have slipped.']);
      expect(_screen(doc, 'roof')!.aiPhraseStart, isNull);
      expect(doc.aiCommentaryIncluded, 0);
      expect(doc.aiCommentaryNeedsReview, 1);
    });

    test('accepted, but what was recorded has changed since', () {
      final answers = _answers();
      final before = _hash(answers, 'roof');
      answers['roof']!['cond'] = 'Fair'; // the surveyor changed the observation after accepting
      answers['roof']![kAiEnhancementKey] = _enh(before).toJsonString();
      final doc = _build(answers: answers);
      expect(_screen(doc, 'roof')!.phrases, ['Several tiles have slipped.']);
      expect(doc.aiCommentaryNeedsReview, 1);
    });

    test('a changed section limitation counts as a changed record', () {
      final answers = {..._answers(), 'lim_e': {'cond': 'Poor'}};
      final before = _hash(answers, 'roof');
      answers['lim_e'] = {'cond': 'Fair'};
      answers['roof']![kAiEnhancementKey] = _enh(before).toJsonString();
      expect(_build(answers: answers).aiCommentaryNeedsReview, 1);
    });

    test('a text turned down is not printed and is not asked about again', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof'), status: AiEnhancementStatus.rejected).toJsonString();
      final doc = _build(answers: answers);
      expect(_screen(doc, 'roof')!.phrases, ['Several tiles have slipped.']);
      expect(doc.aiCommentaryNeedsReview, 0);
      expect(doc.aiCommentaryIncluded, 0);
    });

    test('unreadable stored text is ignored', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = 'garbage';
      final doc = _build(answers: answers);
      expect(_screen(doc, 'roof')!.phrases, ['Several tiles have slipped.']);
      expect(doc.aiCommentaryNeedsReview, 0);
    });
  });

  group('only where it belongs', () {
    test('a Level 2 report never prints commentary', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof')).toJsonString();
      final doc = _build(answers: answers, level: SurveyLevel.level2);
      expect(_screen(doc, 'roof')!.phrases, ['Several tiles have slipped.']);
      expect(doc.aiCommentaryIncluded, 0);
      expect(doc.aiCommentaryNeedsReview, 0);
    });

    test('a report without sentences carries none', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof')).toJsonString();
      final doc = _build(answers: answers, config: const ExportConfig(includePhrases: false));
      expect(doc.aiCommentaryIncluded, 0);
      expect([for (final s in doc.sections) for (final sc in s.screens) ...sc.phrases], isEmpty);
    });

    test('the commentary key is never printed as an answer', () {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof')).toJsonString();
      final screen = _screen(_build(answers: answers), 'roof')!;
      expect(screen.fields.map((f) => f.fieldId), isNot(contains(kAiEnhancementKey)));
    });
  });

  copyTests();

  group('in the Word file', () {
    Future<String> bodyXml(ReportDocument doc) async {
      final result = await DocxGeneratorService(const ExportConfig()).generateDocx(doc);
      return utf8.decode(ZipDecoder().decodeBytes(result.bytes).findFile('word/document.xml')!.content as List<int>);
    }

    test('the accepted text is in a Level 3 report and no other AI text is', () async {
      final answers = _answers();
      answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof')).toJsonString();
      answers['stack']![kAiEnhancementKey] = _enh(_hash(answers, 'stack'), status: AiEnhancementStatus.suggested, text: 'Undecided words.').toJsonString();
      final xml = await bodyXml(_build(answers: answers));
      expect(xml, contains('The slipped tiles may allow water in.'));
      expect(xml, contains('Several tiles have slipped.'));
      expect(xml, isNot(contains('Undecided words.')));
    });
  });
}

void copyTests() {
  test('copying the document keeps the commentary counts', () {
    final answers = _answers();
    answers['roof']![kAiEnhancementKey] = _enh(_hash(answers, 'roof')).toJsonString();
    answers['stack']![kAiEnhancementKey] = _enh(_hash(answers, 'stack'), status: AiEnhancementStatus.suggested).toJsonString();
    final doc = _build(answers: answers).copyWith(aiExecutiveSummary: 'Summary.');
    expect(doc.aiCommentaryIncluded, 1);
    expect(doc.aiCommentaryNeedsReview, 1);
  });
}
