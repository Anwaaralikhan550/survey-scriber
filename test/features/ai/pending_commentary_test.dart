// Client 15 Dec 2026 (Level 3 answers): "YES - build an offline queue. I have tried to open a few times with no internet".
// A Level 3 commentary asked for with no connection waits on the phone and is written when the phone is online again;
// it then waits for the surveyor's review like any other. The inspection itself is never touched.
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survey_scriber/core/database/app_database.dart';
import 'package:survey_scriber/core/error/exceptions.dart';
import 'package:survey_scriber/core/feature_flags/feature_flags.dart';
import 'package:survey_scriber/features/ai/data/section_ai_store.dart';
import 'package:survey_scriber/features/ai/domain/pending_commentary_queue.dart';
import 'package:survey_scriber/features/ai/domain/section_enhance.dart';
import 'package:survey_scriber/features/ai/domain/services/pending_commentary_runner.dart';
import 'package:survey_scriber/features/ai/domain/services/section_commentary_input_builder.dart';
import 'package:survey_scriber/features/ai/domain/services/section_commentary_service.dart';
import 'package:survey_scriber/features/ai/presentation/providers/ai_inspection_providers.dart';
import 'package:survey_scriber/features/ai/presentation/providers/section_commentary_providers.dart';
import 'package:survey_scriber/features/property_inspection/data/inspection_repository.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_inspection/presentation/providers/inspection_providers.dart';
import 'package:survey_scriber/shared/domain/entities/section_ai_enhancement.dart';

class _Storage implements PendingCommentaryStorage {
  String? value;

  @override
  String? read() => value;

  @override
  Future<void> write(String v) async => value = v;
}

class _Api implements SectionEnhanceApi {
  Object? error;
  SectionEnhanceResponse response = const SectionEnhanceResponse(text: 'The roof shows slipped tiles.', refused: false);
  final sent = <String>[];

  @override
  Future<SectionEnhanceResponse> enhanceSection(SectionEnhanceRequest request) async {
    sent.add(request.screenId);
    if (error != null) throw error!;
    return response;
  }
}

class _Engine extends InspectionPhraseEngine {
  _Engine() : super(const {});

  @override
  List<String> buildPhrases(String screenId, Map<String, String> rawAnswers) =>
      rawAnswers.isEmpty ? const [] : const ['Several tiles have slipped.'];
}

const _survey = 's1';
// screens of the real tree, so the store finds their section
const _screenA = 'activity_property_location';
const _screenB = 'activity_listed_building';

CommentaryInput _input() => const CommentaryInput(
      screenTitle: 'Roof Covering',
      baseHash: 'h1',
      items: [EnhanceItemInput(id: 'o1', kind: EnhanceItemKind.observation, label: 'Slipped tiles', text: 'selected')],
    );

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('PendingCommentaryQueue', () {
    test('a screen is queued once, and the queue survives the app being closed', () async {
      final storage = _Storage();
      final queue = PendingCommentaryQueue(storage);
      expect(queue.items, isEmpty);
      await queue.add('s1', 'roof');
      await queue.add('s1', 'roof'); // asking again changes nothing
      await queue.add('s1', 'walls');
      expect(queue.items.map((p) => '${p.surveyId}/${p.screenId}'), ['s1/roof', 's1/walls']);

      final afterRestart = PendingCommentaryQueue(storage); // a new run of the app reads the same phone storage
      expect(afterRestart.contains('s1', 'roof'), isTrue);
      expect(afterRestart.contains('s1', 'walls'), isTrue);
      expect(afterRestart.contains('s2', 'roof'), isFalse);
    });

    test('remove takes one request off and keeps the others', () async {
      final queue = PendingCommentaryQueue(_Storage());
      await queue.add('s1', 'roof');
      await queue.add('s1', 'walls');
      await queue.remove('s1', 'roof');
      expect(queue.items.map((p) => p.screenId), ['walls']);
      await queue.remove('s1', 'nothing-here'); // not an error
      expect(queue.items, hasLength(1));
    });

    test('a request that fails ${PendingCommentaryQueue.maxAttempts} times for a reason other than no connection is dropped', () async {
      final queue = PendingCommentaryQueue(_Storage());
      await queue.add('s1', 'roof');
      expect(await queue.recordFailure('s1', 'roof'), isTrue);
      expect(await queue.recordFailure('s1', 'roof'), isTrue);
      expect(queue.items.single.attempts, 2);
      expect(await queue.recordFailure('s1', 'roof'), isFalse);
      expect(queue.items, isEmpty);
    });

    test('an unreadable store is an empty queue; a damaged entry does not hide the good ones', () async {
      final broken = _Storage()..value = '{not json';
      expect(PendingCommentaryQueue(broken).items, isEmpty);

      final mixed = _Storage()
        ..value = '[{"surveyId":"s1","screenId":"roof","queuedAt":"2026-12-21T10:00:00.000","attempts":1},'
            '{"surveyId":"","screenId":"x","queuedAt":"2026-12-21T10:00:00.000"},'
            '{"screenId":"no-survey"}, 5]';
      final queue = PendingCommentaryQueue(mixed);
      expect(queue.items.map((p) => p.screenId), ['roof']);
      expect(queue.items.single.attempts, 1);
    });
  });

  group('the service tells a missing connection from other failures', () {
    late AppDatabase db;
    late InspectionRepository repo;
    late FeatureFlagService flags;
    late _Api api;
    late SectionCommentaryService service;

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      flags = FeatureFlagService(await SharedPreferences.getInstance());
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = InspectionRepository(db);
      await repo.ensureSurveyInitialized(_survey);
      api = _Api();
      service = SectionCommentaryService(
        api: api,
        flags: flags,
        store: SectionAiStore(repo, ({required entityType, required entityId, required action, required payload}) async {}),
      );
    });
    tearDown(() => db.close());

    test('no connection or a timeout: offline, so the request can wait', () async {
      api.error = const NetworkException();
      final out = await service.generate(surveyId: _survey, screenId: _screenA, input: _input());
      expect(out, isA<CommentaryUnavailable>());
      expect((out as CommentaryUnavailable).offline, isTrue);
      expect(out.switchedOff, isFalse);
      expect(await service.load(_survey, _screenA), isNull, reason: 'nothing was written');
    });

    test('a server error is not offline: it is not queued for ever', () async {
      api.error = const ServerException(message: 'boom', statusCode: 500);
      final out = await service.generate(surveyId: _survey, screenId: _screenA, input: _input()) as CommentaryUnavailable;
      expect(out.offline, isFalse);
    });

    test('switched off in the settings: nothing to wait for', () async {
      await flags.setEnabled(AiFeature.level3Commentary, enabled: false);
      final out = await service.generate(surveyId: _survey, screenId: _screenA, input: _input()) as CommentaryUnavailable;
      expect(out.switchedOff, isTrue);
      expect(out.offline, isFalse);
      expect(api.sent, isEmpty);
    });

    group('the runner', () {
      late PendingCommentaryQueue queue;
      late Map<String, CommentaryInput?> inputs;
      late PendingCommentaryRunner runner;

      setUp(() async {
        queue = PendingCommentaryQueue(_Storage());
        inputs = {_screenA: _input(), _screenB: _input()};
        runner = PendingCommentaryRunner(queue: queue, service: service, buildInput: (s, sc) async => inputs[sc]);
        await queue.add(_survey, _screenA);
        await queue.add(_survey, _screenB);
      });

      test('with a connection every waiting screen gets its commentary, kept as suggested for the surveyor to review', () async {
        final result = await runner.run();
        expect(result.suggested, 2);
        expect(result.stillWaiting, 0);
        expect(queue.items, isEmpty);
        expect(api.sent, [_screenA, _screenB]);
        final a = (await service.load(_survey, _screenA))!;
        expect(a.status, AiEnhancementStatus.suggested, reason: 'never accepted for the surveyor');
        expect(a.suggestion, 'The roof shows slipped tiles.');
        expect(a.baseHash, 'h1');
      });

      test('still no connection: nothing is lost, the first failure stops the run, the next connection tries again', () async {
        api.error = const NetworkException();
        final result = await runner.run();
        expect(result.suggested, 0);
        expect(result.stillWaiting, 2);
        expect(api.sent, [_screenA], reason: 'the second screen was not tried');
        expect(queue.items.map((p) => p.attempts), [0, 0], reason: 'no connection is not a failed try');

        api.error = null;
        api.sent.clear();
        expect((await runner.run()).suggested, 2);
        expect(queue.items, isEmpty);
      });

      test('a screen with nothing recorded any more (or deleted) leaves the queue without a request', () async {
        inputs[_screenA] = null;
        final result = await runner.run();
        expect(result.dropped, 1);
        expect(result.suggested, 1);
        expect(api.sent, [_screenB]);
        expect(queue.items, isEmpty);
      });

      test('an answer the safeguards refuse is not kept and not retried', () async {
        api.response = const SectionEnhanceResponse(text: '', refused: true);
        final result = await runner.run();
        expect(result.suggested, 0);
        expect(result.dropped, 2);
        expect(queue.items, isEmpty);
        expect(await service.load(_survey, _screenA), isNull);
      });

      test('a server error is tried again later, and dropped after the third failure', () async {
        api.error = const ServerException(message: 'boom', statusCode: 500);
        await runner.run();
        await runner.run();
        expect(queue.items, hasLength(2));
        final last = await runner.run();
        expect(last.dropped, 2);
        expect(queue.items, isEmpty);
      });

      test('turned off in the settings meanwhile: the waiting requests are dropped, not sent', () async {
        await flags.setEnabled(AiFeature.level3Commentary, enabled: false);
        final result = await runner.run();
        expect(result.dropped, 2);
        expect(api.sent, isEmpty);
        expect(queue.items, isEmpty);
      });
    });
  });

  group('a screen of a Level 3 survey with no connection', () {
    late AppDatabase db;
    late ProviderContainer container;
    late PendingCommentaryQueue queue;
    late _Api api;
    const key = (surveyId: _survey, screenId: _screenA);

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      final flags = FeatureFlagService(await SharedPreferences.getInstance());
      db = AppDatabase.forTesting(NativeDatabase.memory());
      final repo = InspectionRepository(db);
      await repo.ensureSurveyInitialized(_survey);
      api = _Api();
      queue = PendingCommentaryQueue(_Storage());
      final service = SectionCommentaryService(
        api: api,
        flags: flags,
        store: SectionAiStore(repo, ({required entityType, required entityId, required action, required payload}) async {}),
      );
      final tree = InspectionTreePayload(sections: [
        InspectionSectionDefinition(key: 'D', title: 'About Property', description: '', nodes: [
          InspectionNodeDefinition(
            id: _screenA,
            title: 'Roof Covering',
            type: InspectionNodeType.screen,
            fields: const [InspectionFieldDefinition(id: 'slipped', label: 'Slipped tiles', type: InspectionFieldType.checkbox)],
          ),
        ]),
      ]);
      container = ProviderContainer(overrides: [
        sectionCommentaryServiceProvider.overrideWithValue(service),
        pendingCommentaryQueueProvider.overrideWithValue(queue),
        inspectionRepositoryProvider.overrideWithValue(repo),
        inspectionPhraseEngineProvider.overrideWithValue(_Engine()),
        aiInspectionTreeProvider.overrideWith((ref) async => tree),
        aiInspectionAllAnswersProvider.overrideWith((ref, id) async => {
              _screenA: {'slipped': 'true'},
            }),
        level3AiRelationsProvider.overrideWith((ref) async => const AiRelations([])),
      ]);
      container.listen(sectionCommentaryProvider(key), (_, __) {}); // keep the autoDispose controller alive
      await Future<void>.delayed(Duration.zero);
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    SectionCommentaryState state() => container.read(sectionCommentaryProvider(key));

    test('asking with no connection queues the request and the screen says so; nothing is written', () async {
      api.error = const NetworkException();
      await container.read(sectionCommentaryProvider(key).notifier).generate();
      expect(state().queued, isTrue);
      expect(state().busy, isFalse);
      expect(state().message, isNull, reason: 'it is not an error: the request is waiting');
      expect(state().enhancement, isNull);
      expect(queue.contains(_survey, _screenA), isTrue);
    });

    test('when the connection is back the queued commentary is written and waits for review on that screen', () async {
      api.error = const NetworkException();
      final controller = container.read(sectionCommentaryProvider(key).notifier);
      await controller.generate();
      expect(queue.contains(_survey, _screenA), isTrue);

      api.error = null;
      final result = await container.read(pendingCommentaryRunnerProvider).run();
      expect(result.suggested, 1);
      expect(queue.items, isEmpty);

      await controller.refresh();
      expect(state().queued, isFalse);
      expect(state().enhancement!.status, AiEnhancementStatus.suggested);
      expect(state().enhancement!.suggestion, 'The roof shows slipped tiles.');
      expect(state().isStale, isFalse);
    });

    test('asking by hand with a connection takes the screen off the queue', () async {
      await queue.add(_survey, _screenA);
      await container.read(sectionCommentaryProvider(key).notifier).generate();
      expect(state().enhancement, isNotNull);
      expect(state().queued, isFalse);
      expect(queue.items, isEmpty);
    });

    test('a screen opened later still knows it is queued', () async {
      await queue.add(_survey, _screenA);
      await container.read(sectionCommentaryProvider(key).notifier).refresh();
      expect(state().queued, isTrue);
    });
  });
}
