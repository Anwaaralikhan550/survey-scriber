// Level 3 plan, A3: the AI commentary card and sheet on a Level 3 screen.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/core/database/app_database.dart' hide Survey;
import 'package:survey_scriber/core/database/daos/surveys_dao.dart';
import 'package:survey_scriber/core/database/database_providers.dart';
import 'package:survey_scriber/features/ai/presentation/providers/section_commentary_providers.dart';
import 'package:survey_scriber/features/ai/presentation/widgets/section_commentary_card.dart';
import 'package:survey_scriber/shared/domain/entities/section_ai_enhancement.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

class _Fake extends SectionCommentaryController {
  _Fake(super.ref, super.key, SectionCommentaryState initial) {
    state = initial;
  }

  final calls = <String>[];

  @override
  Future<void> refresh() async {}

  @override
  Future<void> generate({bool again = false}) async {
    calls.add(again ? 'generate-again' : 'generate');
  }

  @override
  Future<void> edit(String text) async {
    calls.add('edit:$text');
  }

  @override
  Future<void> approve() async {
    calls.add('approve');
  }

  @override
  Future<void> reject() async {
    calls.add('reject');
  }
}

SectionAiEnhancement _e({AiEnhancementStatus status = AiEnhancementStatus.suggested, String text = 'The roof covering shows slipped tiles.'}) {
  final s = SectionAiEnhancement(rev: 1, status: status, suggestion: text, baseHash: 'h1');
  return switch (status) {
    AiEnhancementStatus.approved => s.approve(),
    AiEnhancementStatus.rejected => s.reject(),
    _ => s,
  };
}

void main() {
  const key = (surveyId: 's1', screenId: 'roof');
  late _Fake fake;

  Future<void> pump(WidgetTester t, SectionCommentaryState initial, {Widget? child}) async {
    await t.pumpWidget(ProviderScope(
      overrides: [
        sectionCommentaryProvider.overrideWith((ref, k) => fake = _Fake(ref, k, initial)),
      ],
      child: MaterialApp(
        home: Scaffold(body: SingleChildScrollView(child: child ?? const SectionCommentaryCard(surveyId: 's1', screenId: 'roof'))),
      ),
    ));
    await t.pump();
  }

  group('the card', () {
    testWidgets('nothing recorded: the button is off and says why', (t) async {
      await pump(t, const SectionCommentaryState(ready: true));
      expect(find.text('No commentary yet'), findsOneWidget);
      expect(find.textContaining('Record something on this screen first'), findsOneWidget);
      final button = t.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton));
      expect(button.onPressed, isNull);
    });

    testWidgets('something recorded: develop commentary', (t) async {
      await pump(t, const SectionCommentaryState(ready: true, currentHash: 'h1'));
      expect(find.text('Develop commentary'), findsOneWidget);
      expect(t.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton)).onPressed, isNotNull);
      await t.tap(find.text('Develop commentary'));
      await t.pump();
      expect(fake.calls, ['generate']);
    });

    testWidgets('waiting for the surveyor: review', (t) async {
      await pump(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e()));
      expect(find.text('Waiting for your review'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);
    });

    testWidgets('accepted', (t) async {
      await pump(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e(status: AiEnhancementStatus.approved)));
      expect(find.text('Accepted'), findsOneWidget);
      expect(find.text('View or edit'), findsOneWidget);
    });

    testWidgets('accepted, but the observation changed since: it says so', (t) async {
      await pump(t, SectionCommentaryState(ready: true, currentHash: 'other', enhancement: _e(status: AiEnhancementStatus.approved)));
      expect(find.text('Observation changed: review again'), findsOneWidget);
    });

    testWidgets('turned down: try again asks again', (t) async {
      await pump(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e(status: AiEnhancementStatus.rejected)));
      expect(find.text('Not used'), findsOneWidget);
      await t.tap(find.text('Try again'));
      await t.pump();
      expect(fake.calls, ['generate-again']);
    });

    testWidgets('a failure message shows and does not hide the screen', (t) async {
      await pump(t, const SectionCommentaryState(ready: true, currentHash: 'h1', message: 'AI commentary is not available right now.'));
      expect(find.byKey(const ValueKey('section-commentary-message')), findsOneWidget);
      expect(find.text('Develop commentary'), findsOneWidget);
    });

    testWidgets('asked with no internet: it says queued, explains, and the button is off', (t) async {
      await pump(t, const SectionCommentaryState(ready: true, currentHash: 'h1', queued: true));
      expect(find.text('Queued: waiting for internet'), findsOneWidget);
      expect(find.byKey(const ValueKey('section-commentary-queued')), findsOneWidget);
      expect(find.textContaining('sent when it is online again'), findsOneWidget);
      expect(find.byKey(const ValueKey('section-commentary-message')), findsNothing, reason: 'waiting is not an error');
      expect(find.text('Queued'), findsOneWidget);
      expect(t.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton)).onPressed, isNull);
    });

    testWidgets('a commentary already waiting for review stays reviewable while a new request is queued', (t) async {
      await pump(t, SectionCommentaryState(ready: true, currentHash: 'h1', queued: true, enhancement: _e()));
      expect(find.text('Waiting for your review'), findsOneWidget);
      expect(find.text('Review'), findsOneWidget);
      expect(t.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton)).onPressed, isNotNull);
    });

    testWidgets('while it works the button is off', (t) async {
      await pump(t, const SectionCommentaryState(ready: true, currentHash: 'h1', busy: true));
      expect(find.text('Working...'), findsOneWidget);
      expect(t.widget<FilledButton>(find.byWidgetPredicate((w) => w is FilledButton)).onPressed, isNull);
    });
  });

  group('the sheet', () {
    Future<void> pumpSheet(WidgetTester t, SectionCommentaryState s) =>
        pump(t, s, child: const SectionCommentarySheet(surveyId: 's1', screenId: 'roof'));

    testWidgets('shows the text to edit, with the draft warning', (t) async {
      await pumpSheet(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e()));
      expect(find.byKey(const ValueKey('section-commentary-text')), findsOneWidget);
      expect(find.text('The roof covering shows slipped tiles.'), findsOneWidget);
      expect(find.textContaining('draft'), findsWidgets);
      expect(find.textContaining('stays exactly as it is'), findsOneWidget);
      expect(find.byKey(const ValueKey('section-commentary-stale')), findsNothing);
    });

    testWidgets('accepting the text as it is approves without an edit', (t) async {
      await pumpSheet(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e()));
      await t.tap(find.byKey(const ValueKey('section-commentary-accept')));
      await t.pumpAndSettle();
      expect(fake.calls, ['approve']);
    });

    testWidgets('accepting edited text saves the edit, then approves', (t) async {
      await pumpSheet(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e()));
      await t.enterText(find.byKey(const ValueKey('section-commentary-text')), 'My own words.');
      await t.tap(find.byKey(const ValueKey('section-commentary-accept')));
      await t.pumpAndSettle();
      expect(fake.calls, ['edit:My own words.', 'approve']);
    });

    testWidgets('empty text cannot be accepted', (t) async {
      await pumpSheet(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e()));
      await t.enterText(find.byKey(const ValueKey('section-commentary-text')), '   ');
      await t.tap(find.byKey(const ValueKey('section-commentary-accept')));
      await t.pump();
      expect(fake.calls, isEmpty);
    });

    testWidgets('"Do not use" turns it down', (t) async {
      await pumpSheet(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e()));
      await t.tap(find.byKey(const ValueKey('section-commentary-reject')));
      await t.pumpAndSettle();
      expect(fake.calls, ['reject']);
    });

    testWidgets('"Write it again" asks the AI afresh', (t) async {
      await pumpSheet(t, SectionCommentaryState(ready: true, currentHash: 'h1', enhancement: _e()));
      await t.tap(find.byKey(const ValueKey('section-commentary-again')));
      await t.pump();
      expect(fake.calls, ['generate-again']);
    });

    testWidgets('a changed observation shows a warning on the sheet', (t) async {
      await pumpSheet(t, SectionCommentaryState(ready: true, currentHash: 'changed', enhancement: _e(status: AiEnhancementStatus.approved)));
      expect(find.byKey(const ValueKey('section-commentary-stale')), findsOneWidget);
      expect(find.text('Accept again'), findsOneWidget);
    });
  });

  group('only a Level 3 survey has it', () {
    late AppDatabase db;
    setUp(() => db = AppDatabase.forTesting(NativeDatabase.memory()));
    tearDown(() => db.close());

    Future<bool> isLevel3(SurveyLevel level, {SurveyType type = SurveyType.inspection}) async {
      await SurveysDao(db).upsertSurvey(Survey(
        id: 'x',
        title: 'T',
        type: type,
        level: level,
        status: SurveyStatus.draft,
        createdAt: DateTime(2026, 12, 18),
      ));
      final c = ProviderContainer(overrides: [appDatabaseProvider.overrideWithValue(db)]);
      addTearDown(c.dispose);
      return c.read(isLevel3SurveyProvider('x').future);
    }

    test('a Level 3 inspection', () async => expect(await isLevel3(SurveyLevel.level3), isTrue));
    test('a Level 2 inspection', () async => expect(await isLevel3(SurveyLevel.level2), isFalse));
    test('a valuation', () async => expect(await isLevel3(SurveyLevel.level3, type: SurveyType.valuation), isFalse));
  });
}
