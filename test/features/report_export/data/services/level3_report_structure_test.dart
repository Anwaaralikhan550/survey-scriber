// Level 3 step L1.4: the order and headings of a Level 3 report come from a JSON file; nothing a survey recorded is lost.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_document.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_structure.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

ReportSection _section(String key, String title, {int order = 0}) => ReportSection(
      key: key,
      title: title,
      description: '',
      screens: [ReportScreen(screenId: 'screen_$key', title: 'Screen $key', fields: const [])],
      displayOrder: order,
    );

List<String> _keys(List<ReportSection> s) => [for (final x in s) x.key];

void main() {
  group('ReportStructure.apply', () {
    final input = [
      _section('A', 'About Inspection', order: 0),
      _section('E', 'Outside Property', order: 1),
      _section('G', 'G Services', order: 2),
      _section('X', 'Unlisted', order: 3),
    ];

    test('puts the listed sections in the file\'s order, the unlisted ones after them in their own order', () {
      const structure = ReportStructure(sections: [
        ReportStructureSection(key: 'G'),
        ReportStructureSection(key: 'A'),
      ]);
      final out = structure.apply(input);
      expect(_keys(out), ['G', 'A', 'E', 'X']);
      expect([for (final s in out) s.displayOrder], [0, 1, 2, 3]);
    });

    test('renames only where the file gives a heading, keeping key and screens', () {
      const structure = ReportStructure(sections: [
        ReportStructureSection(key: 'G', title: 'Services and installations'),
        ReportStructureSection(key: 'A'),
      ]);
      final out = structure.apply(input);
      expect(out.first.title, 'Services and installations');
      expect(out.first.key, 'G');
      expect(out[1].title, 'About Inspection');
      expect(out.first.screens.single.screenId, 'screen_G');
    });

    test('keeps every section and screen exactly once, whatever the file says', () {
      const structure = ReportStructure(sections: [
        ReportStructureSection(key: 'Z'), // not in the survey
        ReportStructureSection(key: 'E'),
        ReportStructureSection(key: 'e'), // the same key again
        ReportStructureSection(key: ' g '),
      ]);
      final out = structure.apply(input);
      expect(_keys(out), ['E', 'G', 'A', 'X']);
      expect([for (final s in out) ...s.screens.map((x) => x.screenId)]..sort(),
          [for (final s in input) ...s.screens.map((x) => x.screenId)]..sort());
    });

    test('an empty structure changes nothing but the numbering', () {
      final out = const ReportStructure(sections: []).apply(input);
      expect(_keys(out), _keys(input));
    });

    test('is read from JSON; a blank heading means no rename', () {
      final structure = ReportStructure.parse(jsonEncode({
        'version': 1,
        'sections': [
          {'key': 'G', 'title': ' Services and installations '},
          {'key': 'A', 'title': '  '},
          {'key': 'E'},
        ],
      }));
      expect(structure.sections.map((s) => s.title), ['Services and installations', null, null]);
    });
  });

  group('the bundled Level 3 structure', () {
    final structure = ReportStructure.parse(File('assets/property_inspection/level3_report_structure.json').readAsStringSync());
    final tree = jsonDecode(File('assets/property_inspection/inspection_tree.json').readAsStringSync()) as Map<String, dynamic>;
    final treeKeys = [for (final s in tree['sections'] as List) (s as Map<String, dynamic>)['key'] as String];

    test('names only sections that exist in the inspection tree, each once', () {
      final keys = structure.sections.map((s) => s.key).toList();
      expect(keys.toSet().length, keys.length);
      for (final k in keys) {
        expect(treeKeys, contains(k));
      }
    });

    test('lists every tree section, so none depends on the "unlisted" rule', () {
      expect(structure.sections.map((s) => s.key).toSet(), treeKeys.toSet());
    });

    test("the structure file only orders: the headings are the report tree's own (client 15 Dec 2026)", () {
      expect(structure.sections.every((s) => s.title == null), isTrue);
      final tree = jsonDecode(File('assets/property_inspection/inspection_tree.json').readAsStringSync()) as Map<String, dynamic>;
      final titles = {for (final s in tree['sections'] as List) (s as Map<String, dynamic>)['key']: s['title']};
      expect(titles['G'], 'Services and installations');
      expect(titles['H'], 'External grounds and structures');
      expect(titles['I'], 'Legal and documentary enquiries');
    });
  });

  group('ReportBuilder with the bundled structure', () {
    final structure = ReportStructure.parse(File('assets/property_inspection/level3_report_structure.json').readAsStringSync());

    InspectionSectionDefinition def(String key, String title) => InspectionSectionDefinition(
          key: key,
          title: title,
          description: '',
          nodes: [
            InspectionNodeDefinition(
              id: 'screen_$key',
              title: 'Screen $key',
              type: InspectionNodeType.screen,
              fields: const [InspectionFieldDefinition(id: 'field_notes', label: 'Notes', type: InspectionFieldType.text)],
            ),
          ],
        );

    final tree = InspectionTreePayload(sections: [
      def('A', 'About Inspection'),
      def('D', 'About Property'),
      def('E', 'Outside Property'),
      def('H', 'External grounds and structures'),
      def('F', 'F Inside Property'),
      def('G', 'Services and installations'),
      def('I', 'Legal and documentary enquiries'),
      def('J', 'J Risks'),
    ]);
    final answers = {
      for (final k in ['A', 'D', 'E', 'H', 'F', 'G', 'I', 'J']) 'screen_$k': {'field_notes': 'Note $k'},
    };

    ReportDocument build(SurveyLevel level, ReportBuilder builder) => builder.build(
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
            allAnswers: answers,
            screenStates: const {},
            photoFilePaths: const [],
            signatureRows: const [],
            persistedPhrases: const {},
            persistedPhraseManualFlags: const {},
          ),
          const ExportConfig(),
        );

    test('a Level 2 report is the same with or without the Level 3 structure', () {
      final plain = build(SurveyLevel.level2, ReportBuilder());
      final withStructure = build(SurveyLevel.level2, ReportBuilder(level3Structure: structure));
      expect(plain.sections, isNotEmpty);
      expect(_keys(withStructure.sections), _keys(plain.sections));
      expect([for (final s in withStructure.sections) s.title], [for (final s in plain.sections) s.title]);
    });

    test('a Level 3 report has the Level 3 headings and loses no screen', () {
      final level2 = build(SurveyLevel.level2, ReportBuilder(level3Structure: structure));
      final level3 = build(SurveyLevel.level3, ReportBuilder(level3Structure: structure));
      final titles = {for (final s in level3.sections) s.key: s.title};
      // the same three headings at Level 2 (client 15 Dec 2026): they are the tree's titles
      expect({for (final s in level2.sections) s.key: s.title}['G'], 'Services and installations');
      expect(titles['G'], 'Services and installations');
      expect(titles['H'], 'External grounds and structures');
      expect(titles['I'], 'Legal and documentary enquiries');
      expect(titles['E'], 'Outside Property'); // not renamed
      List<String> screens(ReportDocument d) => [for (final s in d.sections) ...s.screens.map((x) => x.screenId)]..sort();
      expect(screens(level3), screens(level2));
      expect([for (final s in level3.sections) s.displayOrder], List.generate(level3.sections.length, (i) => i));
    });

    test('Level 3 and Level 2 list the sections in the same order (client 15 Dec 2026: both levels keep the same report structure)', () {
      final level2 = build(SurveyLevel.level2, ReportBuilder(level3Structure: structure));
      final level3 = build(SurveyLevel.level3, ReportBuilder(level3Structure: structure));
      expect(_keys(level3.sections), _keys(level2.sections));
      expect(_keys(level3.sections), ['A', 'D', 'E', 'H', 'F', 'G', 'I', 'J']);
    });

    test('a Level 3 survey with no structure loaded keeps the tree\'s order and headings', () {
      final level3 = build(SurveyLevel.level3, ReportBuilder());
      final level2 = build(SurveyLevel.level2, ReportBuilder());
      expect(_keys(level3.sections), _keys(level2.sections));
      expect([for (final s in level3.sections) s.title], [for (final s in level2.sections) s.title]);
    });
  });
}
