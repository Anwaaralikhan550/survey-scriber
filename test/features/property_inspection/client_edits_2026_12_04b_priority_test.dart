// Client file "Valuation Edit Dec3 (1).docx" (4 Dec 2026): "Recommended Action / Priority" on every Inspection repair screen
// (Immediate, Urgent, Short-term, Planned, Monitor, Investigate), printed as one line after the screen's sentences.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/data/inspection_repository.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_inspection/domain/option_labels.dart';
import 'package:survey_scriber/features/report_editing/domain/report_blocks_mapper.dart';
import 'package:survey_scriber/features/report_export/data/services/client_paragraph_rules.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

const _field = 'actv_recommended_priority';
const _label = 'Recommended Action / Priority';
const _values = ['Immediate', 'Urgent', 'Short-term', 'Planned', 'Monitor', 'Investigate'];

// by the literal label, not by the app's own helper, so the test does not depend on what it checks
bool _isLine(String p) => p.startsWith('$_label:');

void main() {
  final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, v.toString()));
  final engine = InspectionPhraseEngine(bank);
  final tree = InspectionTreePayload.fromJson(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
  final nodes = {for (final s in tree.sections) for (final n in s.nodes) n.id: n};

  // the leaf screens whose id says "repair" and the leaf screens under a "Repairs" group; the Risks screen "Repair or improve
  // the property" is not a repair element
  final repairScreens = [
    for (final n in nodes.values)
      if (n.type == InspectionNodeType.screen &&
          n.id != 'activity_risks_repair_or_improve' &&
          (n.id.toLowerCase().contains('repair') ||
              (nodes[n.parentId]?.type == InspectionNodeType.group && nodes[n.parentId]?.title == 'Repairs')))
        n.id,
  ];

  group('the tree', () {
    test('82 repair screens, each with the dropdown as its last field, in the client\'s order of words', () {
      expect(repairScreens.length, 82);
      for (final id in repairScreens) {
        final f = nodes[id]!.fields.last;
        expect(f.id, _field, reason: id);
        expect(f.label, _label, reason: id);
        expect(f.type, InspectionFieldType.dropdown, reason: id);
        expect(f.options, _values, reason: id);
        expect(nodes[id]!.fields.where((x) => x.id == _field).length, 1, reason: id);
      }
    });
    test('no other screen has it; the Risks "Repair or improve" screen is left alone', () {
      final holders = [for (final n in nodes.values) if (n.fields.any((f) => f.id == _field)) n.id];
      expect(holders.toSet(), repairScreens.toSet());
      expect(nodes['activity_risks_repair_or_improve']!.fields.any((f) => f.id == _field), isFalse);
    });
    test('the existing Repair Timescales dropdowns stay', () {
      final n = [for (final node in nodes.values) for (final f in node.fields) if (f.label == 'Repair Timescales') f];
      expect(n.length, 15);
      expect(n.where((f) => (f.options ?? const []).any((o) => o == 'Repair now' || o == 'Repaired now')).length, 15);
    });
    test('the tree is a new bundled version, so a tree published for the old one stops applying', () {
      expect(InspectionRepository.bundledVersion, 15);
    });
  });

  group('the sentence', () {
    test('the bank has the label with its blank, in the client\'s words', () {
      expect(bank['{RECOMMENDED_ACTION_PRIORITY}'], '$_label: {PRIORITY}');
    });
    test('every repair screen prints one line after its own sentences, and nothing before a value is chosen', () {
      for (final id in repairScreens) {
        final without = engine.buildPhrases(id, const {});
        expect(without.any(_isLine), isFalse, reason: id);
        final withValue = engine.buildPhrases(id, {_field: 'Urgent'});
        expect(withValue, [...without, '$_label: Urgent'], reason: id);
      }
    });
    test('each of the six values prints as chosen', () {
      for (final v in _values) {
        expect(engine.buildPhrases('activity_outside_property_repair_flashing', {_field: v}).last, '$_label: $v');
      }
    });
    test('blank or spaces print nothing', () {
      for (final v in ['', '   ']) {
        expect(engine.buildPhrases('activity_outside_property_repair_flashing', {_field: v}), isEmpty);
      }
    });
    test('the line follows the sentences of the screen, whatever else is chosen', () {
      const s = 'activity_outside_property_roof_repair_tiles';
      final a = {'actv_condition': 'Repair now', 'rc_rt_loose': 'true'};
      final plain = engine.buildPhrases(s, a);
      expect(plain, isNotEmpty);
      expect(engine.buildPhrases(s, {...a, _field: 'Short-term'}), [...plain, '$_label: Short-term']);
    });
    test('the words an admin chose for an option are the words printed; the stored value stays', () {
      final renamed = InspectionPhraseEngine(bank, optionLabels: const OptionLabels({
        'activity_outside_property_repair_flashing': {
          _field: {'Urgent': 'Act this month'},
        },
      }));
      expect(renamed.buildPhrases('activity_outside_property_repair_flashing', {_field: 'Urgent'}), ['$_label: Act this month']);
      expect(renamed.buildPhrases('activity_outside_property_repair_flashing', {_field: 'Monitor'}), ['$_label: Monitor']);
    });
    test('the label is the bank\'s: edited in the portal it is what prints, blank switches the line off', () {
      final edited = InspectionPhraseEngine({...bank, '{RECOMMENDED_ACTION_PRIORITY}': 'Priority of the repair: {PRIORITY}'});
      expect(edited.buildPhrases('activity_outside_property_repair_flashing', {_field: 'Planned'}), ['Priority of the repair: Planned']);
      final off = InspectionPhraseEngine({...bank, '{RECOMMENDED_ACTION_PRIORITY}': ''});
      expect(off.buildPhrases('activity_outside_property_repair_flashing', {_field: 'Planned'}), isEmpty);
    });
  });

  group('the report', () {
    final survey = Survey(
      id: '0b6a3f5e-6f3c-4d2e-9d3a-1c2b3d4e5f60',
      title: '1 Test Road',
      type: SurveyType.inspection,
      status: SurveyStatus.completed,
      createdAt: DateTime(2026, 12, 4),
      address: '1 Test Road',
      clientName: 'Test Client',
    );
    List<String> reportLines(Map<String, Map<String, String>> answers) {
      final doc = ReportBuilder(inspectionPhraseEngine: engine).build(
        V2RawReportData(
          survey: survey,
          tree: tree,
          allAnswers: answers,
          screenStates: {for (final k in answers.keys) k: true},
          photoFilePaths: const [],
          signatureRows: const [],
        ),
        const ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false),
      );
      return [for (final s in doc.sections) for (final sc in s.screens) ...sc.phrases];
    }

    test('one screen with a priority prints it once', () {
      final lines = reportLines({
        'activity_outside_property_repair_flashing': {'android_material_design_spinner4': 'Repaired now', _field: 'Urgent'},
      });
      expect(lines.where(_isLine).toList(), ['$_label: Urgent']);
    });

    test('screens in one element with the same priority each keep their line', () {
      // Roof Covering: Repair Tiles and Flat Roof Repair are two repair screens of one element
      final lines = reportLines({
        'activity_outside_property_roof_repair_tiles': {'actv_condition': 'Repair now', 'rc_rt_loose': 'true', _field: 'Urgent'},
        'activity_outside_property_roof_repair_flat_roof': {_field: 'Urgent'},
      });
      expect(lines.where(_isLine).length, 2);
    });

    test('every repair screen, with only the priority chosen, puts the line in the report', () {
      final missing = <String>[];
      for (final id in repairScreens) {
        final lines = reportLines({id: {_field: 'Planned'}});
        if (!lines.contains('$_label: Planned')) missing.add(id);
      }
      expect(missing, isEmpty);
    });

    test('Repair windows (its sentences are joined into one paragraph): the priority line is its own paragraph after it', () {
      final lines = reportLines({
        'activity_outside_property_windows_repairs_repair_window': {'e5rl_lounge': 'true', 'e5rd_are_rotten': 'true', _field: 'Short-term'},
      });
      final i = lines.indexWhere((l) => l.startsWith('Repair windows:'));
      expect(i, greaterThanOrEqualTo(0));
      expect(lines[i], isNot(contains(_label)));
      expect(lines[i + 1], '$_label: Short-term');
    });

    test('Other Joinery and Finishes keeps its order and puts the priority line after Repair and Hazards', () {
      final out = applyClientParagraphRules('group_e8_other_joinery_and_finishes_31', [
        '$_label: Urgent',
        'Repair: The fascia boards are rotten.',
        'Hazards: A fall from height is possible.',
        'General Maintenance: Routine maintenance is advised.',
        'Condition: The joinery appears in fair condition.',
        'Description: The soffits are timber.',
      ]);
      expect(out, [
        'Description: The soffits are timber.',
        'Condition: The joinery appears in fair condition.',
        'General Maintenance: Routine maintenance is advised.',
        'Repair: The fascia boards are rotten.',
        'Hazards: A fall from height is possible.',
        '$_label: Urgent',
      ]);
    });

    test('the remote editor gets the line as a block of its own', () {
      final doc = ReportBuilder(inspectionPhraseEngine: engine).build(
        V2RawReportData(
          survey: survey,
          tree: tree,
          allAnswers: {
            'activity_outside_property_windows_repairs_repair_window': {'e5rl_lounge': 'true', 'e5rd_are_rotten': 'true', _field: 'Short-term'},
          },
          screenStates: const {'activity_outside_property_windows_repairs_repair_window': true},
          photoFilePaths: const [],
          signatureRows: const [],
        ),
        const ExportConfig(includePhotos: false, includeSignatures: false, includeRecommendations: false),
      );
      final blocks = [
        for (final s in ReportBlocksMapper.toSections(doc)) for (final b in (s['blocks'] as List).cast<Map<String, dynamic>>()) b['text'] as String,
      ];
      expect(blocks.where(_isLine).toList(), ['$_label: Short-term']);
      expect(blocks.any((b) => b.startsWith('Repair windows:') && !b.contains(_label)), isTrue);
    });

    test('a screen with no priority chosen adds no line', () {
      final lines = reportLines({
        'activity_outside_property_repair_flashing': {'android_material_design_spinner4': 'Repaired now', 'cb_is_causing_dump': 'true'},
      });
      expect(lines.any(_isLine), isFalse);
    });
  });
}
