// Level 3 plan, A3: what the AI is given for a screen, and what the commentary service does with the answer.
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survey_scriber/core/database/app_database.dart';
import 'package:survey_scriber/core/feature_flags/feature_flags.dart';
import 'package:survey_scriber/core/sync/sync_state.dart';
import 'package:survey_scriber/features/ai/data/section_ai_store.dart';
import 'package:survey_scriber/features/ai/domain/section_enhance.dart';
import 'package:survey_scriber/features/ai/domain/services/section_commentary_input_builder.dart';
import 'package:survey_scriber/features/ai/domain/services/section_commentary_service.dart';
import 'package:survey_scriber/features/property_inspection/data/inspection_repository.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/shared/domain/entities/section_ai_enhancement.dart';

/// Gives each screen the sentences a test names.
class _Engine extends InspectionPhraseEngine {
  _Engine(this.byScreen) : super(const {});

  final Map<String, List<String>> byScreen;

  @override
  List<String> buildPhrases(String screenId, Map<String, String> rawAnswers) =>
      rawAnswers.isEmpty ? const [] : (byScreen[screenId] ?? const []);
}

InspectionNodeDefinition _group(String id, {String? parent}) =>
    InspectionNodeDefinition(id: id, title: id, type: InspectionNodeType.group, fields: const [], parentId: parent);

InspectionNodeDefinition _screen(String id, String title, {String? parent, List<InspectionFieldDefinition> fields = const []}) =>
    InspectionNodeDefinition(id: id, title: title, type: InspectionNodeType.screen, fields: fields, parentId: parent);

const _fRepair = InspectionFieldDefinition(id: 'cond', label: 'Condition', type: InspectionFieldType.dropdown, options: ['Poor', 'Fair']);
const _fSlipped = InspectionFieldDefinition(id: 'slipped', label: 'Slipped tiles', type: InspectionFieldType.checkbox);
const _fNote = InspectionFieldDefinition(id: 'hdr', label: 'Heading', type: InspectionFieldType.label);

final _tree = InspectionTreePayload(sections: [
  InspectionSectionDefinition(key: 'E', title: 'Outside Property', description: '', nodes: [
    _screen('lim_e', 'Limitations'),
    _group('g_roof'),
    _screen('roof', 'Roof Covering', parent: 'g_roof', fields: const [_fRepair, _fSlipped, _fNote]),
    _group('g_rain'),
    _screen('gutters', 'Rainwater Goods', parent: 'g_rain', fields: const [_fRepair]),
    _group('g_other'),
    _screen('fence', 'Fence', parent: 'g_other', fields: const [_fRepair]),
  ]),
]);

const _relations = AiRelations([
  ['g_roof', 'g_rain'],
]);

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  group('SectionCommentaryInputBuilder', () {
    final engine = _Engine({
      'roof': ['I noted that several tiles have slipped.'],
      'lim_e': ['The roof was viewed from the ground.'],
      'gutters': ['The gutter to the rear is leaking at a joint.'],
      'fence': ['The fence is leaning.'],
    });
    SectionCommentaryInputBuilder builder() => SectionCommentaryInputBuilder(tree: _tree, engine: engine, relations: _relations);

    const answers = {
      'roof': {'cond': 'Poor', 'slipped': 'true', 'hdr': 'ignored', kAiEnhancementKey: '{"old":"commentary"}'},
      'lim_e': {'x': 'y'},
      'gutters': {'cond': 'Fair'},
      'fence': {'cond': 'Poor'},
    };

    test('gives the AI what was recorded: choices, the report sentences, the section limitations and related screens', () {
      final input = builder().build(screenId: 'roof', allAnswers: answers, userNote: ' Ridge looks uneven ')!;
      expect(input.screenTitle, 'Roof Covering');
      final byKind = <EnhanceItemKind, List<EnhanceItemInput>>{};
      for (final i in input.items) {
        (byKind[i.kind] ??= []).add(i);
      }
      expect(byKind[EnhanceItemKind.observation]!.map((i) => '${i.label}: ${i.text}'), ['Condition: Poor', 'Slipped tiles: selected']);
      expect(byKind[EnhanceItemKind.phrase]!.single.text, 'I noted that several tiles have slipped.');
      expect(byKind[EnhanceItemKind.note]!.single.text, 'Ridge looks uneven');
      expect(byKind[EnhanceItemKind.limitation]!.single.text, 'The roof was viewed from the ground.');
      final related = byKind[EnhanceItemKind.related]!;
      expect(related.single.label, 'Rainwater Goods');
      expect(related.single.text, 'The gutter to the rear is leaking at a joint.');
    });

    test('never sends the AI its own earlier commentary, a label, or an unrelated screen', () {
      final input = builder().build(screenId: 'roof', allAnswers: answers)!;
      final all = input.items.map((i) => '${i.label} ${i.text}').join(' ');
      expect(all, isNot(contains('commentary')));
      expect(all, isNot(contains('ignored')));
      expect(all, isNot(contains('fence')));
      expect(all, isNot(contains('leaning')));
    });

    test('item ids are unique', () {
      final input = builder().build(screenId: 'roof', allAnswers: answers, userNote: 'n')!;
      expect(input.items.map((i) => i.id).toSet().length, input.items.length);
    });

    test('with nothing recorded there is nothing to enhance', () {
      expect(builder().build(screenId: 'roof', allAnswers: {'roof': {}}), isNull);
      expect(builder().build(screenId: 'roof', allAnswers: {'roof': {kAiEnhancementKey: '{}'}}), isNull);
      expect(builder().build(screenId: 'unknown', allAnswers: answers), isNull);
      expect(builder().build(screenId: 'g_roof', allAnswers: answers), isNull); // a group is not a screen
    });

    test('a note alone is a record', () {
      final input = SectionCommentaryInputBuilder(tree: _tree, engine: _Engine({})).build(
        screenId: 'roof',
        allAnswers: {},
        userNote: 'Slipped tiles near the ridge',
      );
      expect(input, isNotNull);
    });

    test('the fingerprint follows the screen\'s own record, not the related screens', () {
      final a = builder().build(screenId: 'roof', allAnswers: answers)!;
      final same = builder().build(screenId: 'roof', allAnswers: answers)!;
      expect(a.baseHash, same.baseHash);

      final changed = {
        ...answers,
        'roof': {...answers['roof']!, 'cond': 'Fair'},
      };
      expect(builder().build(screenId: 'roof', allAnswers: changed)!.baseHash, isNot(a.baseHash));

      final relatedChanged = {
        ...answers,
        'gutters': {'cond': 'Poor'},
      };
      final engine2 = _Engine({
        'roof': ['I noted that several tiles have slipped.'],
        'lim_e': ['The roof was viewed from the ground.'],
        'gutters': ['A different sentence about the gutter.'],
      });
      final b = SectionCommentaryInputBuilder(tree: _tree, engine: engine2, relations: _relations)
          .build(screenId: 'roof', allAnswers: relatedChanged)!;
      expect(b.baseHash, a.baseHash);
      expect(b.items.where((i) => i.kind == EnhanceItemKind.related).single.text, 'A different sentence about the gutter.');
    });

    test('a related summary is cut to a length the request can carry', () {
      final long = _Engine({
        'roof': ['I noted that several tiles have slipped.'],
        'gutters': ['The gutter leaks. ' * 100],
      });
      final input = SectionCommentaryInputBuilder(tree: _tree, engine: long, relations: _relations)
          .build(screenId: 'roof', allAnswers: answers)!;
      expect(input.items.firstWhere((i) => i.kind == EnhanceItemKind.related).text.length, lessThan(600));
    });
  });

  group('SectionCommentaryService', () {
    late AppDatabase db;
    late InspectionRepository repo;
    late FeatureFlagService flags;
    late List<({SyncAction action, Map<String, dynamic> payload})> queued;
    late _Api api;
    late SectionCommentaryService service;
    const survey = 's1';
    const screen = 'activity_property_location'; // a screen of the real tree, so the store finds its section

    CommentaryInput input({String text = 'Slipped tiles to the rear slope.'}) => CommentaryInput(
          screenTitle: 'Roof Covering',
          baseHash: 'hash1',
          items: [
            EnhanceItemInput(id: 'o1', kind: EnhanceItemKind.observation, label: 'Slipped tiles', text: text),
            const EnhanceItemInput(id: 'o2', kind: EnhanceItemKind.note, text: 'Contact ann@example.com or 020 7946 0958.'),
          ],
        );

    setUp(() async {
      SharedPreferences.setMockInitialValues({});
      flags = FeatureFlagService(await SharedPreferences.getInstance());
      db = AppDatabase.forTesting(NativeDatabase.memory());
      repo = InspectionRepository(db);
      await repo.ensureSurveyInitialized(survey);
      queued = [];
      api = _Api();
      service = SectionCommentaryService(
        api: api,
        flags: flags,
        store: SectionAiStore(repo, ({required entityType, required entityId, required action, required payload}) async {
          queued.add((action: action, payload: payload));
        }),
      );
    });
    tearDown(() => db.close());

    test('a suggestion is kept as undecided, with the model and the fingerprint, and queued for sync', () async {
      api.response = const SectionEnhanceResponse(text: 'The roof shows slipped tiles.', refused: false, model: 'gemini-x', promptVersion: 'l3-1', disclaimer: 'Draft.');
      final out = await service.generate(surveyId: survey, screenId: screen, input: input());
      final ok = out as CommentarySuggested;
      expect(ok.enhancement.status, AiEnhancementStatus.suggested);
      expect(ok.enhancement.suggestion, 'The roof shows slipped tiles.');
      expect(ok.enhancement.baseHash, 'hash1');
      expect(ok.enhancement.model, 'gemini-x');
      expect(ok.disclaimer, 'Draft.');
      expect((await service.load(survey, screen))!.rev, 1);
      expect(queued.single.action, SyncAction.create);
    });

    test('names, e-mail addresses and phone numbers do not leave the phone, and come back in the text', () async {
      api.responder = (req) {
        final sent = req.items.map((i) => i.text).join(' ');
        expect(sent, isNot(contains('ann@example.com')));
        expect(sent, isNot(contains('020 7946 0958')));
        final token = RegExp(r'\[EMAIL_\d+\]').firstMatch(sent)!.group(0)!;
        return SectionEnhanceResponse(text: 'Please contact $token about the roof.', refused: false);
      };
      final out = await service.generate(surveyId: survey, screenId: screen, input: input()) as CommentarySuggested;
      expect(out.enhancement.suggestion, 'Please contact ann@example.com about the roof.');
    });

    test('an answer the safeguards refused is not kept', () async {
      api.response = const SectionEnhanceResponse(
        text: '',
        refused: true,
        violations: [SectionEnhanceViolation(code: 'RATING', message: 'rating')],
      );
      final out = await service.generate(surveyId: survey, screenId: screen, input: input());
      expect((out as CommentaryRefused).violations.single.code, 'RATING');
      expect(await service.load(survey, screen), isNull);
      expect(queued, isEmpty);
    });

    test('a failure is an outcome, never an exception, and nothing is kept', () async {
      api.error = Exception('no network');
      final out = await service.generate(surveyId: survey, screenId: screen, input: input());
      expect(out, isA<CommentaryUnavailable>());
      expect(await service.load(survey, screen), isNull);
    });

    test('switched off in the settings: nothing is sent', () async {
      await flags.setEnabled(AiFeature.level3Commentary, enabled: false);
      final out = await service.generate(surveyId: survey, screenId: screen, input: input());
      expect(out, isA<CommentaryUnavailable>());
      expect(api.calls, 0);
    });

    test('a text too long to keep is not kept', () async {
      api.response = SectionEnhanceResponse(text: 'x' * (SectionAiStore.maxTextLength + 1), refused: false);
      expect(await service.generate(surveyId: survey, screenId: screen, input: input()), isA<CommentaryUnavailable>());
      expect(await service.load(survey, screenId_), isNull);
    });

    test('a new suggestion replaces an old decision and starts undecided', () async {
      api.response = const SectionEnhanceResponse(text: 'First.', refused: false);
      final first = (await service.generate(surveyId: survey, screenId: screen, input: input()) as CommentarySuggested).enhancement;
      final approved = await service.approve(survey, screen, first);
      api.response = const SectionEnhanceResponse(text: 'Second.', refused: false);
      final again = await service.generate(surveyId: survey, screenId: screen, input: input(), previous: approved, skipCache: true);
      final e = (again as CommentarySuggested).enhancement;
      expect(e.status, AiEnhancementStatus.suggested);
      expect(e.suggestion, 'Second.');
      expect(e.rev, greaterThan(approved.rev));
      expect(api.lastRequest!.skipCache, isTrue);
    });

    test('edit, approve and reject are stored and queued', () async {
      api.response = const SectionEnhanceResponse(text: 'First.', refused: false);
      final first = (await service.generate(surveyId: survey, screenId: screen, input: input()) as CommentarySuggested).enhancement;
      final edited = await service.edit(survey, screen, first, 'My words.');
      expect(edited.status, AiEnhancementStatus.suggested);
      final approved = await service.approve(survey, screen, edited);
      expect(approved.approvedText, 'My words.');
      expect((await service.load(survey, screen))!.status, AiEnhancementStatus.approved);
      final rejected = await service.reject(survey, screen, approved);
      expect((await service.load(survey, screen))!.status, AiEnhancementStatus.rejected);
      expect(rejected.approvedText, isNull);
      expect(queued.map((q) => q.action), [SyncAction.create, SyncAction.update, SyncAction.update, SyncAction.update]);
    });
  });
}

const screenId_ = 'activity_property_location';

class _Api implements SectionEnhanceApi {
  SectionEnhanceResponse response = const SectionEnhanceResponse(text: 'Text.', refused: false);
  SectionEnhanceResponse Function(SectionEnhanceRequest)? responder;
  Object? error;
  int calls = 0;
  SectionEnhanceRequest? lastRequest;

  @override
  Future<SectionEnhanceResponse> enhanceSection(SectionEnhanceRequest request) async {
    calls++;
    lastRequest = request;
    if (error != null) throw error!;
    return responder?.call(request) ?? response;
  }
}
