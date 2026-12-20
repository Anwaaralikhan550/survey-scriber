// Level 3 plan, Phase 4 (C1 to C3): the optional Inspection Completeness Assistant.
import 'dart:convert';
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survey_scriber/core/database/app_database.dart' hide Survey;
import 'package:survey_scriber/core/database/daos/surveys_dao.dart';
import 'package:survey_scriber/core/database/database_providers.dart';
import 'package:survey_scriber/features/property_inspection/data/inspection_repository.dart';
import 'package:survey_scriber/features/property_inspection/domain/completeness_prompts.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_inspection/presentation/pages/inspection_screen_page.dart';
import 'package:survey_scriber/features/property_inspection/presentation/providers/completeness_providers.dart';
import 'package:survey_scriber/features/property_inspection/presentation/providers/inspection_providers.dart';
import 'package:survey_scriber/features/property_inspection/presentation/widgets/completeness_card.dart';
import 'package:survey_scriber/features/settings/presentation/providers/preferences_provider.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

InspectionNodeDefinition _node(String id, {String? parent, InspectionNodeType type = InspectionNodeType.screen}) =>
    InspectionNodeDefinition(id: id, title: id, type: type, fields: const [], parentId: parent);

final _nodes = {
  'group_roof': _node('group_roof', type: InspectionNodeType.group),
  'roof_main': _node('roof_main', parent: 'group_roof'),
  'roof_movement': _node('roof_movement', parent: 'group_roof'),
  'walls': _node('walls'),
};

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('CompletenessPrompts', () {
    test('reads a bank of text and ignores anything else', () {
      expect(CompletenessPrompts.parse(null).isEmpty, isTrue);
      expect(CompletenessPrompts.parse('').isEmpty, isTrue);
      expect(CompletenessPrompts.parse('not json').isEmpty, isTrue);
      expect(CompletenessPrompts.parse('["a"]').isEmpty, isTrue);
      expect(CompletenessPrompts.parse('{"a": 5, "b": ["x"]}').isEmpty, isTrue);
      expect(CompletenessPrompts.parse('{"a": "One."}').isEmpty, isFalse);
    });

    test('a reminder is a line; a bullet, blanks and Windows line ends do not matter', () {
      expect(CompletenessPrompts.linesOf('- One.\r\n\r\n• Two.\n  * Three.\nFour.  \n   '), ['One.', 'Two.', 'Three.', 'Four.']);
    });

    CompletenessPrompts bank(Map<String, String> m) => CompletenessPrompts(m);

    test('the screen\'s own reminders come first, then those of its groups, nearest first', () {
      final b = bank({'group_roof': 'Group.', 'roof_main': 'Own.'});
      expect(b.remindersFor(lineage: ['roof_main', 'group_roof'], level: SurveyLevel.level2)!.lines, ['Own.']);
      expect(b.remindersFor(lineage: ['roof_movement', 'group_roof'], level: SurveyLevel.level2)!.key, 'group_roof');
      expect(b.remindersFor(lineage: ['walls'], level: SurveyLevel.level2), isNull);
    });

    test('a level can have its own reminders; with none it uses the plain ones', () {
      final b = bank({'group_roof': 'Plain.', 'group_roof@LEVEL_3': 'Plain.\nLevel 3 only.'});
      expect(b.remindersFor(lineage: ['roof_main', 'group_roof'], level: SurveyLevel.level2)!.lines, ['Plain.']);
      expect(b.remindersFor(lineage: ['roof_main', 'group_roof'], level: SurveyLevel.level3)!.lines, ['Plain.', 'Level 3 only.']);
    });

    test('reminders only for one level: the other level has none', () {
      final b = bank({'group_roof@LEVEL_3': 'Level 3 only.'});
      expect(b.remindersFor(lineage: ['roof_main', 'group_roof'], level: SurveyLevel.level2), isNull);
      expect(b.remindersFor(lineage: ['roof_main', 'group_roof'], level: SurveyLevel.level3)!.lines, ['Level 3 only.']);
    });

    test('an empty entry for a level switches the reminders off for it, and the groups above are not asked', () {
      final b = bank({'roof_main@LEVEL_2': '  ', 'group_roof': 'Group.'});
      expect(b.remindersFor(lineage: ['roof_main', 'group_roof'], level: SurveyLevel.level2), isNull);
      expect(b.remindersFor(lineage: ['roof_main', 'group_roof'], level: SurveyLevel.level3)!.lines, ['Group.']);
    });
  });

  group('the bundled reminders', () {
    final asset = jsonDecode(File('assets/property_inspection/completeness_prompts.json').readAsStringSync()) as Map<String, dynamic>;
    final tree = jsonDecode(File('assets/property_inspection/inspection_tree.json').readAsStringSync()) as Map<String, dynamic>;
    final ids = {for (final s in tree['sections'] as List) for (final n in (s as Map<String, dynamic>)['nodes'] as List) (n as Map<String, dynamic>)['id'] as String};

    test('name only screens or groups that the inspection tree has', () {
      for (final key in asset.keys) {
        expect(ids, contains(key.split('@').first), reason: key);
      }
    });

    test("hold the client's guide for the Roof Structure (the old example of the specification is replaced; see completeness_guide_bank_test.dart)", () {
      final lines = CompletenessPrompts.linesOf(asset['group_f1_roof_structure_57@LEVEL_2'] as String);
      expect(lines.first, 'Roof form (cut, trussed, engineered or mixed)');
      expect(lines.last, 'A visual inspection cannot confirm concealed connections or adequacy by calculation.');
      expect(asset.keys.any((k) => k.startsWith('group_roof_structure_58')), isFalse);
    });
  });

  group('the switch, the surveyor\'s hiding, and which reminders show', () {
    late SharedPreferences prefs;
    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      prefs = await SharedPreferences.getInstance();
    });

    ProviderContainer container({SurveyLevel level = SurveyLevel.level2, bool withPrefs = true}) {
      final c = ProviderContainer(overrides: [
        if (withPrefs) sharedPreferencesProvider.overrideWithValue(prefs),
        completenessPromptsProvider.overrideWith((ref) async => const CompletenessPrompts({
              'group_roof': 'Timbers.\nVentilation.',
              'group_roof@LEVEL_3': 'Timbers.\nVentilation.\nConcealed areas.',
            })),
        inspectionNodeMapProvider.overrideWith((ref) async => _nodes),
        surveyLevelProvider.overrideWith((ref, id) async => id == 's3' ? SurveyLevel.level3 : level),
      ]);
      addTearDown(c.dispose);
      return c;
    }

    const roof = (surveyId: 's1', screenId: 'roof_main');

    Future<CompletenessReminders?> reminders(ProviderContainer c, {({String surveyId, String screenId}) key = roof}) async {
      c.listen(completenessRemindersProvider(key), (_, __) {});
      await c.read(completenessPromptsProvider.future);
      await c.read(inspectionNodeMapProvider.future);
      await c.read(surveyLevelProvider(key.surveyId).future);
      return c.read(completenessRemindersProvider(key));
    }

    test('it is off until the surveyor switches it on', () async {
      final c = container();
      expect(c.read(completenessAssistantEnabledProvider), isFalse);
      expect(await reminders(c), isNull);
      await c.read(completenessAssistantEnabledProvider.notifier).setEnabled(true);
      expect((await reminders(c))!.lines, ['Timbers.', 'Ventilation.']);
    });

    test('the switch is remembered', () async {
      await container().read(completenessAssistantEnabledProvider.notifier).setEnabled(true);
      expect(prefs.getBool(kCompletenessAssistantKey), isTrue);
      expect(container().read(completenessAssistantEnabledProvider), isTrue);
    });

    test('without preferences (a test, or before they are ready) it stays off and does not fail', () async {
      final c = container(withPrefs: false);
      expect(c.read(completenessAssistantEnabledProvider), isFalse);
      await c.read(completenessAssistantEnabledProvider.notifier).setEnabled(true); // works for this session
      expect(c.read(completenessAssistantEnabledProvider), isTrue);
    });

    test('a screen outside the group has none', () async {
      final c = container();
      await c.read(completenessAssistantEnabledProvider.notifier).setEnabled(true);
      expect(await reminders(c, key: (surveyId: 's1', screenId: 'walls')), isNull);
    });

    test('a Level 3 survey gets the Level 3 reminders, a Level 2 survey the plain ones', () async {
      final c = container();
      await c.read(completenessAssistantEnabledProvider.notifier).setEnabled(true);
      expect((await reminders(c, key: (surveyId: 's3', screenId: 'roof_movement')))!.lines.last, 'Concealed areas.');
      expect((await reminders(c, key: (surveyId: 's1', screenId: 'roof_movement')))!.lines.last, 'Ventilation.');
    });

    test('hiding them hides them for the survey, on every screen of the group, and is remembered', () async {
      final c = container();
      await c.read(completenessAssistantEnabledProvider.notifier).setEnabled(true);
      expect(await reminders(c), isNotNull);
      await c.read(completenessDismissedProvider('s1').notifier).dismiss('group_roof');
      expect(c.read(completenessRemindersProvider(roof)), isNull);
      expect(await reminders(c, key: (surveyId: 's1', screenId: 'roof_movement')), isNull);
      expect(prefs.getStringList('completeness_dismissed_s1'), ['group_roof']);
      // another survey is not affected, and a fresh start still has it hidden
      expect(await reminders(c, key: (surveyId: 's2', screenId: 'roof_main')), isNotNull);
      expect(container().read(completenessDismissedProvider('s1')), {'group_roof'});
    });

    test('show again brings them back', () async {
      final c = container();
      await c.read(completenessAssistantEnabledProvider.notifier).setEnabled(true);
      await c.read(completenessDismissedProvider('s1').notifier).dismiss('group_roof');
      await c.read(completenessDismissedProvider('s1').notifier).showAgain();
      expect(await reminders(c), isNotNull);
      expect(prefs.getStringList('completeness_dismissed_s1'), isNull);
    });
  });

  group('the card', () {
    Future<void> pump(WidgetTester t, {bool enabled = true}) async {
      SharedPreferences.setMockInitialValues({kCompletenessAssistantKey: enabled});
      final prefs = await SharedPreferences.getInstance();
      await t.pumpWidget(ProviderScope(
        overrides: [
          sharedPreferencesProvider.overrideWithValue(prefs),
          completenessPromptsProvider.overrideWith((ref) async => const CompletenessPrompts({'group_roof': 'Timbers.\nVentilation.'})),
          inspectionNodeMapProvider.overrideWith((ref) async => _nodes),
          surveyLevelProvider.overrideWith((ref, id) async => SurveyLevel.level2),
        ],
        child: const MaterialApp(home: Scaffold(body: CompletenessCard(surveyId: 's1', screenId: 'roof_main'))),
      ));
      for (var i = 0; i < 4; i++) {
        await t.pump();
      }
    }

    testWidgets('shows the reminders, and says the decision is the surveyor\'s', (t) async {
      await pump(t);
      expect(find.text('Inspection considerations'), findsOneWidget);
      expect(find.text('Timbers.'), findsOneWidget);
      expect(find.text('Ventilation.'), findsOneWidget);
      expect(find.textContaining('You decide what is appropriate to inspect and record'), findsOneWidget);
    });

    testWidgets('shows nothing when the assistant is off', (t) async {
      await pump(t, enabled: false);
      expect(find.byKey(const ValueKey('completeness-card')), findsNothing);
    });

    testWidgets('Hide removes it', (t) async {
      await pump(t);
      await t.tap(find.byKey(const ValueKey('completeness-dismiss')));
      await t.pump();
      expect(find.byKey(const ValueKey('completeness-card')), findsNothing);
    });
  });

  group('on the real inspection screen', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<(int, int)> open(WidgetTester t, String screenId, {bool enabled = true, SurveyLevel level = SurveyLevel.level2}) async {
      await t.binding.setSurfaceSize(const Size(420, 900));
      addTearDown(() => t.binding.setSurfaceSize(null));
      SharedPreferences.setMockInitialValues({kCompletenessAssistantKey: enabled});
      final prefs = await SharedPreferences.getInstance();
      late int before;
      await t.runAsync(() async {
        await SurveysDao(db).upsertSurvey(Survey(
          id: 's1',
          title: 'T',
          type: SurveyType.inspection,
          level: level,
          status: SurveyStatus.draft,
          createdAt: DateTime(2026, 12, 18),
        ));
        await InspectionRepository(db).ensureSurveyInitialized('s1');
        before = (await db.select(db.inspectionV2Answers).get()).length;
      });
      await t.pumpWidget(ProviderScope(
        overrides: [
          appDatabaseProvider.overrideWithValue(db),
          sharedPreferencesProvider.overrideWithValue(prefs),
          inspectionPhraseTextsProvider.overrideWith((ref) async => <String, String>{}),
        ],
        child: MaterialApp(home: InspectionScreenPage(surveyId: 's1', screenId: screenId)),
      ));
      for (var i = 0; i < 12; i++) {
        await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
        await t.pump(const Duration(milliseconds: 50));
      }
      return (before, before);
    }

    testWidgets('a screen of the Roof Structure group shows the reminders, and they add no answers', (t) async {
      final (before, _) = await open(t, 'activity_inside_property_about_roof_structure');
      expect(find.byKey(const ValueKey('completeness-card')), findsOneWidget);
      expect(find.text('Roof form (cut, trussed, engineered or mixed)'), findsOneWidget);
      await t.tap(find.byKey(const ValueKey('completeness-dismiss')));
      await t.pump();
      expect(find.byKey(const ValueKey('completeness-card')), findsNothing);
      late int after;
      await t.runAsync(() async => after = (await db.select(db.inspectionV2Answers).get()).length);
      expect(after, before);
    });

    testWidgets('a screen of another section does not', (t) async {
      await open(t, 'activity_property_location');
      expect(find.byKey(const ValueKey('completeness-card')), findsNothing);
    });

    testWidgets('switched off: nothing, even on the roof screen', (t) async {
      await open(t, 'activity_inside_property_about_roof_structure', enabled: false);
      expect(find.byKey(const ValueKey('completeness-card')), findsNothing);
    });
  });
}
