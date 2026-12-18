// Level 3 plan, A1: the AI commentary of a screen: what is kept, how it is stored, and which copy wins when two meet.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/core/database/app_database.dart';
import 'package:survey_scriber/core/sync/sync_state.dart';
import 'package:survey_scriber/core/sync/v2_answer_pull.dart';
import 'package:survey_scriber/core/sync/v2_sync_helper.dart';
import 'package:survey_scriber/features/ai/data/section_ai_store.dart';
import 'package:survey_scriber/features/property_inspection/data/inspection_repository.dart';
import 'package:survey_scriber/shared/domain/entities/section_ai_enhancement.dart';

SectionAiEnhancement _suggested({int rev = 1, String text = 'The roof covering shows slipped tiles.', String hash = 'h1'}) =>
    SectionAiEnhancement(
      rev: rev,
      status: AiEnhancementStatus.suggested,
      suggestion: text,
      baseHash: hash,
      model: 'gemini-2.5-pro',
      promptVersion: 'l3-1',
      generatedAt: DateTime.utc(2026, 12, 18, 10),
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  group('SectionAiEnhancement', () {
    test('survives its JSON form', () {
      final e = _suggested().withEdit('Edited text.').approve(now: DateTime.utc(2026, 12, 18, 11));
      final back = SectionAiEnhancement.tryParse(e.toJsonString())!;
      expect(back.rev, e.rev);
      expect(back.status, AiEnhancementStatus.approved);
      expect(back.suggestion, 'The roof covering shows slipped tiles.');
      expect(back.edited, 'Edited text.');
      expect(back.baseHash, 'h1');
      expect(back.model, 'gemini-2.5-pro');
      expect(back.promptVersion, 'l3-1');
      expect(back.generatedAt, DateTime.utc(2026, 12, 18, 10));
      expect(back.decidedAt, DateTime.utc(2026, 12, 18, 11));
    });

    test('unreadable or empty values mean no commentary', () {
      for (final v in [null, '', '  ', 'not json', '[]', '{"status":"approved"}', '{"status":"weird","suggestion":"x","baseHash":"h"}']) {
        expect(SectionAiEnhancement.tryParse(v), isNull, reason: '$v');
      }
    });

    test('only an approved text prints, and the surveyor\'s own version comes first', () {
      final s = _suggested();
      expect(s.approvedText, isNull);
      expect(s.reject().approvedText, isNull);
      expect(s.approve().approvedText, 'The roof covering shows slipped tiles.');
      expect(s.withEdit('Mine.').approve().approvedText, 'Mine.');
      expect(s.withEdit('   ').approve().approvedText, 'The roof covering shows slipped tiles.');
    });

    test('the AI\'s own text is kept when the surveyor edits it', () {
      final e = _suggested().withEdit('Mine.');
      expect(e.suggestion, 'The roof covering shows slipped tiles.');
      expect(e.workingText, 'Mine.');
    });

    test('editing an approved text sends it back to review', () {
      final approved = _suggested().approve();
      final edited = approved.withEdit('Changed.');
      expect(edited.status, AiEnhancementStatus.suggested);
      expect(edited.approvedText, isNull);
    });

    test('every change raises the revision; a new suggestion starts undecided', () {
      final s = _suggested();
      expect(s.withEdit('x').rev, 2);
      expect(s.approve().rev, 2);
      expect(s.approve().reject().rev, 3);
      final again = SectionAiEnhancement.suggested(previous: s.approve(), suggestion: 'New.', baseHash: 'h2');
      expect(again.rev, 3);
      expect(again.status, AiEnhancementStatus.suggested);
      expect(again.edited, isNull);
    });

    test('it knows when the observation has changed since', () {
      final e = _suggested(hash: 'h1');
      expect(e.isStale('h1'), isFalse);
      expect(e.isStale('h2'), isTrue);
    });
  });

  group('which copy wins', () {
    test('the higher revision, whichever side it is on', () {
      final old = _suggested(rev: 2);
      final newer = _suggested(rev: 5).approve(); // rev 6
      expect(identical(SectionAiEnhancement.merge(old, newer), newer), isTrue);
      expect(identical(SectionAiEnhancement.merge(newer, old), newer), isTrue);
    });

    test('at the same revision a decision beats no decision, approved beats rejected', () {
      final undecided = _suggested(rev: 3);
      final approved = SectionAiEnhancement(rev: 3, status: AiEnhancementStatus.approved, suggestion: 'a', baseHash: 'h');
      final rejected = SectionAiEnhancement(rev: 3, status: AiEnhancementStatus.rejected, suggestion: 'a', baseHash: 'h');
      expect(identical(SectionAiEnhancement.merge(undecided, approved), approved), isTrue);
      expect(identical(SectionAiEnhancement.merge(approved, undecided), approved), isTrue);
      expect(identical(SectionAiEnhancement.merge(rejected, approved), approved), isTrue);
    });

    test('equal copies keep the local one', () {
      final a = _suggested(rev: 3);
      final b = _suggested(rev: 3);
      expect(identical(SectionAiEnhancement.merge(a, b), a), isTrue);
    });
  });

  group('stored with the screen\'s answers', () {
    late AppDatabase db;
    late InspectionRepository repo;
    const survey = 's1';
    const screen = 'activity_roof_structure';

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = InspectionRepository(db);
    });
    tearDown(() => db.close());

    test('a screen with no commentary has none', () async {
      expect(await repo.getAiEnhancement(survey, screen), isNull);
    });

    test('save and read it back; the first save reports a new row, the next an update', () async {
      expect(await repo.saveAiEnhancement(survey, screen, _suggested()), isTrue);
      expect(await repo.saveAiEnhancement(survey, screen, _suggested().approve()), isFalse);
      final back = (await repo.getAiEnhancement(survey, screen))!;
      expect(back.status, AiEnhancementStatus.approved);
      expect(back.rev, 2);
    });

    test('it is one more answer of the screen and leaves the surveyor\'s answers alone', () async {
      await repo.saveScreenAnswers(surveyId: survey, screenId: screen, answers: {'field_a': 'Slates', 'field_b': 'Poor'});
      await repo.saveAiEnhancement(survey, screen, _suggested());
      final map = await repo.getScreenAnswersMap(survey, screen);
      expect(map['field_a'], 'Slates');
      expect(map['field_b'], 'Poor');
      expect(map.containsKey(kAiEnhancementKey), isTrue);
    });

    test('a screen saving its own answers never writes the commentary back', () async {
      await repo.saveAiEnhancement(survey, screen, _suggested().approve());
      // a screen opened before the decision still holds the old copy and saves it with its answers
      await repo.saveScreenAnswers(
        surveyId: survey,
        screenId: screen,
        answers: {'field_a': 'Slates', kAiEnhancementKey: _suggested().toJsonString()},
      );
      final kept = (await repo.getAiEnhancement(survey, screen))!;
      expect(kept.status, AiEnhancementStatus.approved);
      expect((await repo.getScreenAnswersMap(survey, screen))['field_a'], 'Slates');
    });

    Future<void> pull(String value) => writePulledV2Answer(
          db,
          surveyId: survey,
          screenId: screen,
          fieldKey: kAiEnhancementKey,
          value: value,
          isValuation: false,
          createdAt: null,
          updatedAt: null,
          overwriteLocal: true,
        );

    test('a pull with no local copy stores the server copy', () async {
      await pull(_suggested(rev: 4).toJsonString());
      expect((await repo.getAiEnhancement(survey, screen))!.rev, 4);
    });

    test('a pulled older copy does not replace newer approved text', () async {
      await repo.saveAiEnhancement(survey, screen, _suggested(rev: 4).approve()); // rev 5
      await pull(_suggested(rev: 2).toJsonString());
      await pull(_suggested(rev: 5).toJsonString()); // same revision, undecided
      final kept = (await repo.getAiEnhancement(survey, screen))!;
      expect(kept.status, AiEnhancementStatus.approved);
      expect(kept.rev, 5);
    });

    test('a pulled newer copy replaces the local one', () async {
      await repo.saveAiEnhancement(survey, screen, _suggested(rev: 1));
      await pull(_suggested(rev: 1).approve().reject().toJsonString()); // rev 3
      expect((await repo.getAiEnhancement(survey, screen))!.status, AiEnhancementStatus.rejected);
    });

    test('an unreadable pulled value never replaces a readable local copy', () async {
      await repo.saveAiEnhancement(survey, screen, _suggested().approve());
      await pull('garbage');
      expect((await repo.getAiEnhancement(survey, screen))!.status, AiEnhancementStatus.approved);
    });

    test('it syncs under the same key shape as the other answers of its screen', () {
      final key = V2SyncHelper.answerQuestionKey(screen, kAiEnhancementKey);
      final parsed = V2SyncHelper.parseAnswerQuestionKey(key)!;
      expect(parsed.screenId, screen);
      expect(parsed.fieldKey, kAiEnhancementKey);
      expect(key.length, lessThan(255));
    });
  });
  storeTests();
}

// ── the store: saves and queues the sync entry ─────────────────────────────────────────────────────────────────────
void storeTests() {
  group('SectionAiStore', () {
    late AppDatabase db;
    late InspectionRepository repo;
    late List<({SyncAction action, String id, Map<String, dynamic> payload})> queued;
    late SectionAiStore store;
    const survey = 's1';
    const screen = 'activity_property_location';

    setUp(() async {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = InspectionRepository(db);
      await repo.ensureSurveyInitialized(survey);
      queued = [];
      store = SectionAiStore(repo, ({required entityType, required entityId, required action, required payload}) async {
        expect(entityType, SyncEntityType.answer);
        queued.add((action: action, id: entityId, payload: payload));
      });
    });
    tearDown(() => db.close());

    test('the first save queues a create, the next an update, with the screen\'s composite key', () async {
      await store.save(survey, screen, _suggested());
      await store.save(survey, screen, _suggested().approve());
      expect(queued.map((q) => q.action), [SyncAction.create, SyncAction.update]);
      final p = queued.last.payload;
      expect(p['questionKey'], V2SyncHelper.answerQuestionKey(screen, kAiEnhancementKey));
      expect(p['surveyId'], survey);
      expect(p['sectionId'], isNotEmpty);
      expect(SectionAiEnhancement.tryParse(p['value'] as String)!.status, AiEnhancementStatus.approved);
      expect(queued.last.id, V2SyncHelper.answerSyncId(survey, screen, kAiEnhancementKey));
      expect((await store.load(survey, screen))!.rev, 2);
    });

    test('a commentary longer than the backend accepts is refused before anything is saved', () async {
      final long = _suggested(text: 'x' * (SectionAiStore.maxTextLength + 1));
      await expectLater(store.save(survey, screen, long), throwsArgumentError);
      expect(await store.load(survey, screen), isNull);
      expect(queued, isEmpty);
    });

    test('the stored form is far below the backend limit for the longest allowed text', () {
      final longest = _suggested(text: 'x' * SectionAiStore.maxTextLength).withEdit('y' * SectionAiStore.maxTextLength).approve();
      expect(longest.toJsonString().length, lessThan(10000));
    });
  });
}
