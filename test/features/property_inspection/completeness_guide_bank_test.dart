// Client guide of 15 Dec 2026 ("FBS_Level_2_3_Inspection_Completeness_Guide.docx") as the Inspection considerations bank.
// tool/completeness/build_prompts.py builds the asset; docs/completeness-prompts-mapping.md is the map.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/completeness_prompts.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

void main() {
  final bank = (jsonDecode(File('assets/property_inspection/completeness_prompts.json').readAsStringSync()) as Map<String, dynamic>)
      .map((k, v) => MapEntry(k, v as String));
  final prompts = CompletenessPrompts.parse(jsonEncode(bank));
  final tree = jsonDecode(File('assets/property_inspection/inspection_tree.json').readAsStringSync()) as Map<String, dynamic>;
  final parent = <String, String?>{
    for (final s in tree['sections'] as List)
      for (final n in (s as Map<String, dynamic>)['nodes'] as List) (n as Map<String, dynamic>)['id'] as String: n['parentId'] as String?,
  };
  List<String> lineage(String id) {
    final out = <String>[];
    String? cur = id;
    while (cur != null && !out.contains(cur)) {
      out.add(cur);
      cur = parent[cur];
    }
    return out;
  }

  String idOf(String key) => key.split('@').first;

  test('every id of the bank is a group or screen of the Inspection tree', () {
    for (final k in bank.keys) {
      expect(parent.containsKey(idOf(k)), isTrue, reason: '$k is not in the tree');
    }
  });

  test('every id has a Level 2 and a Level 3 entry, and Level 3 holds every Level 2 reminder (Level 3 adds to Level 2)', () {
    final ids = bank.keys.map(idOf).toSet();
    expect(ids.length, 34);
    for (final id in ids) {
      final l2 = CompletenessPrompts.linesOf(bank['$id@LEVEL_2'] ?? '');
      final l3 = CompletenessPrompts.linesOf(bank['$id@LEVEL_3'] ?? '');
      expect(l2, isNotEmpty, reason: id);
      expect(l3.length, greaterThan(l2.length), reason: id);
      expect(l3.toSet().containsAll(l2), isTrue, reason: id);
    }
  });

  test('the old example entry is gone: the guide covers Roof Structure', () {
    expect(bank.keys.any((k) => idOf(k) == 'group_roof_structure_58'), isFalse);
  });

  test('a Roof Structure screen shows the guide reminders, more at Level 3', () {
    final l = lineage('activity_inside_property_about_roof_structure');
    final two = prompts.remindersFor(lineage: l, level: SurveyLevel.level2)!;
    final three = prompts.remindersFor(lineage: l, level: SurveyLevel.level3)!;
    expect(two.key, 'group_f1_roof_structure_57');
    expect(two.lines.first, 'Roof form (cut, trussed, engineered or mixed)');
    expect(two.lines, contains('A visual inspection cannot confirm concealed connections or adequacy by calculation.'));
    expect(three.lines, contains('Enter and inspect all reasonably accessible areas'));
    expect(two.lines, isNot(contains('Enter and inspect all reasonably accessible areas')));
  });

  test('every mapped screen kind gets reminders: limitations, communal area, garage and its outbuilding', () {
    for (final id in [
      'activity_outside_property_limitation',
      'activity_inside_property_limitation',
      'activity_grounds_limitations',
      'activity_in_side_property_other_communal_area',
      'activity_grounds_garage',
      'activity_grounds_other_large_outbuildings__workshop',
      'activity_risks_risk_to_building_',
      'activity_services_drainage',
    ]) {
      expect(prompts.remindersFor(lineage: lineage(id), level: SurveyLevel.level2), isNotNull, reason: id);
    }
    // the outbuilding gets the Garages and outbuildings reminders, not the Grounds ones
    expect(prompts.remindersFor(lineage: lineage('activity_grounds_other_large_outbuildings__workshop'), level: SurveyLevel.level2)!.key, 'group_large_outbuilding_54');
    expect(prompts.remindersFor(lineage: lineage('activity_grounds_other_front_garden'), level: SurveyLevel.level2)!.key, 'group_h2_other_52');
  });
}
