// Level 3 plan, A3: the real inspection screen shows the AI commentary card for a Level 3 survey and not for Level 2.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/core/database/app_database.dart' hide Survey;
import 'package:survey_scriber/core/database/daos/surveys_dao.dart';
import 'package:survey_scriber/core/database/database_providers.dart';
import 'package:survey_scriber/features/property_inspection/data/inspection_repository.dart';
import 'package:survey_scriber/features/property_inspection/presentation/pages/inspection_screen_page.dart';
import 'package:survey_scriber/features/property_inspection/presentation/providers/inspection_providers.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  // A screen of the real tree with several fields.
  const screenId = 'activity_property_location';

  late AppDatabase db;
  setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
  tearDown(() => db.close());

  Future<void> open(WidgetTester t, SurveyLevel level) async {
    await t.binding.setSurfaceSize(const Size(420, 900));
    addTearDown(() => t.binding.setSurfaceSize(null));
    // The database works in real time: its futures only complete inside runAsync.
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
    });
    await t.pumpWidget(ProviderScope(
      overrides: [
        appDatabaseProvider.overrideWithValue(db),
        // no call to the live server from a test
        inspectionPhraseTextsProvider.overrideWith((ref) async => <String, String>{}),
      ],
      child: const MaterialApp(home: InspectionScreenPage(surveyId: 's1', screenId: screenId)),
    ));
    for (var i = 0; i < 12; i++) {
      await t.runAsync(() => Future<void>.delayed(const Duration(milliseconds: 80)));
      await t.pump(const Duration(milliseconds: 50));
    }
  }

  testWidgets('a Level 3 survey shows the card, and develop is off while nothing is recorded', (t) async {
    await open(t, SurveyLevel.level3);
    final card = find.byKey(const ValueKey('section-commentary-card'), skipOffstage: false);
    await t.drag(find.byType(ListView).first, const Offset(0, -3000));
    await t.pump(const Duration(milliseconds: 100));
    expect(card, findsOneWidget);
    expect(find.text('AI commentary (Level 3)'), findsOneWidget);
    expect(find.textContaining('Record something on this screen first'), findsOneWidget);
  });

  testWidgets('a Level 2 survey does not', (t) async {
    await open(t, SurveyLevel.level2);
    expect(find.byKey(const ValueKey('section-commentary-card')), findsNothing);
    expect(find.text('AI commentary (Level 3)'), findsNothing);
  });
}
