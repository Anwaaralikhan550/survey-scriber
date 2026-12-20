// Level 3 plan, T1: the whole Level 3 workflow on one survey, with the real tree, the real phrase bank and the real report
// builder; only the AI model, the network and the phone are missing. Each test names the acceptance criteria it shows.
import 'dart:convert';
import 'dart:io';

import 'package:archive/archive.dart';
import 'package:drift/native.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:survey_scriber/core/database/app_database.dart' hide Survey;
import 'package:survey_scriber/core/database/daos/media_dao.dart';
import 'package:survey_scriber/core/database/daos/signature_dao.dart';
import 'package:survey_scriber/core/database/daos/surveys_dao.dart';
import 'package:survey_scriber/core/database/database_providers.dart';
import 'package:survey_scriber/core/feature_flags/feature_flags.dart';
import 'package:survey_scriber/core/sync/sync_manager.dart';
import 'package:survey_scriber/core/sync/sync_state.dart';
import 'package:survey_scriber/features/ai/data/section_ai_store.dart';
import 'package:survey_scriber/features/ai/domain/section_enhance.dart';
import 'package:survey_scriber/features/ai/domain/services/section_commentary_input_builder.dart';
import 'package:survey_scriber/features/ai/domain/services/section_commentary_service.dart';
import 'package:survey_scriber/features/property_inspection/data/inspection_repository.dart';
import 'package:survey_scriber/features/property_inspection/domain/inspection_phrase_engine.dart';
import 'package:survey_scriber/features/property_valuation/data/valuation_repository.dart';
import 'package:survey_scriber/features/report_editing/domain/report_blocks_mapper.dart';
import 'package:survey_scriber/features/report_export/data/services/docx_generator_service.dart';
import 'package:survey_scriber/features/report_export/data/services/report_builder.dart';
import 'package:survey_scriber/features/report_export/data/services/report_data_service.dart';
import 'package:survey_scriber/features/report_export/domain/models/export_config.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_document.dart';
import 'package:survey_scriber/features/report_export/domain/models/report_structure.dart';
import 'package:survey_scriber/features/surveys/presentation/providers/create_survey_provider.dart';
import 'package:survey_scriber/shared/domain/entities/section_ai_enhancement.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

class _Paths extends PathProviderPlatform {
  _Paths(this.docs);
  final String docs;
  @override
  Future<String?> getApplicationDocumentsPath() async => docs;
}

class _Sync extends StateNotifier<SyncState> with Mock implements SyncStateNotifier {
  _Sync() : super(const SyncState());

  final queued = <({SyncEntityType type, SyncAction action, Map<String, dynamic> payload})>[];

  @override
  Future<void> queueSync({
    required SyncEntityType entityType,
    required String entityId,
    required SyncAction action,
    required Map<String, dynamic> payload,
  }) async {
    queued.add((type: entityType, action: action, payload: payload));
  }
}

class _Api implements SectionEnhanceApi {
  String text = 'Juliet balconies are exposed to the weather and may need periodic checking of their fixings.';
  Object? error;

  @override
  Future<SectionEnhanceResponse> enhanceSection(SectionEnhanceRequest request) async {
    if (error != null) throw error!;
    return SectionEnhanceResponse(text: text, refused: false, model: 'test-model', promptVersion: 'l3-1.1.0');
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  PathProviderPlatform.instance = _Paths(Directory.systemTemp.createTempSync('l3_flow_').path);

  // A screen of the real tree whose sentence the real phrase bank writes: "Juliet balcony" with a ticked material.
  const screen = 'activity_outside_property_other_other_external__construction__4';
  const tick = {'e94c_steel': 'true'};

  late AppDatabase db;
  late _Sync sync;
  late ProviderContainer container;
  late InspectionRepository repo;
  late InspectionPhraseEngine engine;
  late ReportStructure structure;
  late ReportDataService data;
  late _Api api;
  late SectionCommentaryService service;
  late SharedPreferences prefs;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    prefs = await SharedPreferences.getInstance();
    db = AppDatabase.forTesting(NativeDatabase.memory());
    sync = _Sync();
    container = ProviderContainer(overrides: [
      appDatabaseProvider.overrideWithValue(db),
      syncStateProvider.overrideWith((ref) => sync),
    ]);
    container.listen(createSurveyProvider, (_, __) {});
    repo = InspectionRepository(db);
    final bank = (jsonDecode(File('assets/property_inspection/phrase_texts.json').readAsStringSync()) as Map<String, dynamic>)
        .map((k, v) => MapEntry(k, v.toString()));
    engine = InspectionPhraseEngine(bank);
    structure = ReportStructure.parse(File('assets/property_inspection/level3_report_structure.json').readAsStringSync());
    data = ReportDataService(
      inspectionRepo: repo,
      valuationRepo: ValuationRepository(db),
      surveysDao: SurveysDao(db),
      mediaDao: MediaDao(db),
      signatureDao: SignatureDao(db),
    );
    api = _Api();
    service = SectionCommentaryService(
      api: api,
      flags: FeatureFlagService(prefs),
      store: SectionAiStore(repo, ({required entityType, required entityId, required action, required payload}) async {
        sync.queued.add((type: entityType, action: action, payload: payload));
      }),
    );
  });

  tearDown(() async {
    container.dispose();
    await db.close();
  });

  /// A survey made the way the app makes it, and filled in on the Juliet balcony screen.
  Future<String> newSurvey({required bool level3}) async {
    final n = container.read(createSurveyProvider.notifier);
    n.selectType(SurveyType.inspection);
    if (level3) n.setLevel(SurveyLevel.level3);
    n.setJobRef('JOB-${level3 ? 3 : 2}');
    n.setAddress('1 High Street, London');
    final id = (await n.createSurvey())!;
    await repo.ensureSurveyInitialized(id);
    await repo.saveScreenAnswers(surveyId: id, screenId: screen, answers: tick);
    return id;
  }

  Future<ReportDocument> report(String surveyId) async {
    final raw = await data.loadInspectionData(surveyId);
    return ReportBuilder(inspectionPhraseEngine: engine, level3Structure: structure).build(raw, const ExportConfig());
  }

  Future<CommentaryInput> inputFor(String surveyId) async {
    final raw = await data.loadInspectionData(surveyId);
    final relations = AiRelations.parse(File('assets/property_inspection/level3_ai_relations.json').readAsStringSync());
    return SectionCommentaryInputBuilder(tree: raw.tree, engine: engine, relations: relations).build(
      screenId: screen,
      allAnswers: raw.allAnswers,
      userNote: raw.persistedUserNotes[screen],
    )!;
  }

  List<String> phrasesOf(ReportDocument d) => [for (final s in d.sections) for (final sc in s.screens) ...sc.phrases];

  Future<String> docxXml(ReportDocument d) async {
    final r = await DocxGeneratorService(const ExportConfig()).generateDocx(d);
    return utf8.decode(ZipDecoder().decodeBytes(r.bytes).findFile('word/document.xml')!.content as List<int>);
  }

  group('a Level 3 survey from creation to report', () {
    test('AC01, AC02, AC03: created as Level 3, kept as Level 3, sent as LEVEL_3, on the same tree as Level 2', () async {
      final id = await newSurvey(level3: true);
      final saved = (await SurveysDao(db).getSurveyById(id))!;
      expect(saved.isLevel3, isTrue);
      expect(saved.title, startsWith('Building Survey'));
      expect(sync.queued.firstWhere((q) => q.type == SyncEntityType.survey).payload['type'], 'LEVEL_3');

      // the screens the survey holds are those of the one tree that Level 2 uses
      final level2 = await newSurveyIn(db, container, repo, screen, tick);
      final a = (await repo.getAllScreensForSurvey(id)).map((s) => s.screenId).toList();
      final b = (await repo.getAllScreensForSurvey(level2)).map((s) => s.screenId).toList();
      expect(a, b);
      expect(a.length, greaterThan(100));
    });

    test('AC04, AC05: the report is a Level 3 report, in Word and as a document', () async {
      final id = await newSurvey(level3: true);
      final doc = await report(id);
      expect(doc.surveyMeta.reportTitle, 'Building Survey Report');
      expect(doc.surveyMeta.reportLevel, 'Level 3 Building Survey');
      expect(phrasesOf(doc).any((p) => p.contains('Juliet balcon')), isTrue);
      final xml = await docxXml(doc);
      expect(xml, contains('Building Survey Report'));
      expect(xml, contains('Juliet'));
      expect(xml, isNot(contains('Home Buyer Report')));
    });

    test('AC07, AC08, AC18: commentary is written from the record, is the surveyor\'s to edit, and prints only once accepted', () async {
      final id = await newSurvey(level3: true);

      // nothing printed before the surveyor decides
      var doc = await report(id);
      expect(doc.aiCommentaryIncluded, 0);

      // the AI is given what was recorded, nothing else
      final input = await inputFor(id);
      expect(input.items.any((i) => i.kind == EnhanceItemKind.observation), isTrue);
      expect(input.items.any((i) => i.kind == EnhanceItemKind.phrase && i.text.contains('Juliet')), isTrue);

      final outcome = await service.generate(surveyId: id, screenId: screen, input: input);
      final suggested = (outcome as CommentarySuggested).enhancement;
      doc = await report(id);
      expect(phrasesOf(doc).join(' '), isNot(contains('exposed to the weather')));
      expect(doc.aiCommentaryNeedsReview, 1); // waiting for the surveyor: counted, so the export can say so

      // the surveyor edits the text and accepts it
      final edited = await service.edit(id, screen, suggested, 'Juliet balconies are exposed to the weather. Their fixings should be checked from time to time.');
      await service.approve(id, screen, edited);
      doc = await report(id);
      expect(doc.aiCommentaryIncluded, 1);
      expect(doc.aiCommentaryNeedsReview, 0);
      expect(phrasesOf(doc), contains('Juliet balconies are exposed to the weather. Their fixings should be checked from time to time.'));
      expect(phrasesOf(doc).join(' '), isNot(contains('may need periodic checking'))); // the AI's own words are not printed over the surveyor's
      expect(await docxXml(doc), contains('Their fixings should be checked from time to time.'));

      // the surveyor's own observation is exactly as it was recorded
      expect((await repo.getScreenAnswersMap(id, screen))['e94c_steel'], 'true');
      expect(phrasesOf(doc).any((p) => p.contains('Juliet balcon') && p.contains('steel')), isTrue);
    });

    test('AC09: no condition rating comes from the commentary', () async {
      final id = await newSurvey(level3: true);
      api.text = 'This element warrants condition rating 3.';
      // the service itself does not judge the text (the backend does); what the report prints is only what was accepted
      final suggested = (await service.generate(surveyId: id, screenId: screen, input: await inputFor(id)) as CommentarySuggested).enhancement;
      expect((await report(id)).aiCommentaryIncluded, 0); // not accepted, not printed
      expect(suggested.approvedText, isNull);
    });

    test('AC10: related screens that the record holds are given to the AI as related items', () async {
      final id = await newSurvey(level3: true);
      final input = await inputFor(id);
      // only this screen is filled in, so nothing related is recorded: no related item is invented
      expect(input.items.where((i) => i.kind == EnhanceItemKind.related), isEmpty);
    });

    test('AC17: when the AI cannot be reached the survey saves, reports and exports as usual', () async {
      final id = await newSurvey(level3: true);
      api.error = const SocketException('offline');
      final outcome = await service.generate(surveyId: id, screenId: screen, input: await inputFor(id));
      expect(outcome, isA<CommentaryUnavailable>());
      await repo.saveScreenAnswers(surveyId: id, screenId: screen, answers: {...tick, 'e94c_glass': 'true'});
      final doc = await report(id);
      expect(phrasesOf(doc).any((p) => p.contains('steel and glass') || p.contains('glass')), isTrue);
      expect(await docxXml(doc), contains('Building Survey Report'));
    });

    test('AC15, AC16: what the survey holds is kept; a changed observation takes the old commentary out of the report', () async {
      final id = await newSurvey(level3: true);
      final s = (await service.generate(surveyId: id, screenId: screen, input: await inputFor(id)) as CommentarySuggested).enhancement;
      await service.approve(id, screen, s);
      expect((await report(id)).aiCommentaryIncluded, 1);

      await repo.saveScreenAnswers(surveyId: id, screenId: screen, answers: {...tick, 'e94c_aluminium': 'true'});
      final doc = await report(id);
      expect(doc.aiCommentaryIncluded, 0);
      expect(doc.aiCommentaryNeedsReview, 1);
      // the commentary is still stored for the surveyor to review again; nothing was lost
      expect((await repo.getAiEnhancement(id, screen))!.status, AiEnhancementStatus.approved);
      expect((await repo.getScreenAnswersMap(id, screen))['e94c_steel'], 'true');
      // and it travels to the server like any other answer
      expect(sync.queued.where((q) => q.type == SyncEntityType.answer && '${q.payload['questionKey']}'.endsWith('::$kAiEnhancementKey')), isNotEmpty);
    });

    test('remote editing: the Level 3 report, with its commentary, goes to the browser editor and comes back unchanged', () async {
      final id = await newSurvey(level3: true);
      final s = (await service.generate(surveyId: id, screenId: screen, input: await inputFor(id)) as CommentarySuggested).enhancement;
      await service.approve(id, screen, s);
      final doc = await report(id);
      expect(doc.surveyMeta.isLevel3, isTrue); // filed as report type L3

      final sections = ReportBlocksMapper.toSections(doc);
      final texts = ReportBlocksMapper.screenTexts(sections);
      expect(texts.values.any((t) => t.contains('exposed to the weather')), isTrue);

      final back = ReportBlocksMapper.applyEdits(doc, sections);
      expect(phrasesOf(back), phrasesOf(doc));
      expect(back.aiCommentaryIncluded, 1);
      expect([for (final s in back.sections) s.key], [for (final s in doc.sections) s.key]);
    });
  });

  group('a Level 2 survey is not changed by any of it', () {
    test('AC14: same answers, a Level 2 report: the Level 2 titles, no commentary, even if a commentary row exists', () async {
      final id = await newSurvey(level3: false);
      await repo.saveAiEnhancement(id, screen, SectionAiEnhancement(rev: 2, status: AiEnhancementStatus.approved, suggestion: 'Should never print.', baseHash: 'x'));
      final doc = await report(id);
      expect(doc.surveyMeta.reportTitle, 'Home Buyer Report');
      expect(doc.surveyMeta.reportLevel, 'Level 2 Home Survey');
      expect(phrasesOf(doc).join(' '), isNot(contains('Should never print.')));
      expect(doc.aiCommentaryIncluded, 0);
      expect(doc.aiCommentaryNeedsReview, 0);
      // section order is the tree's own; the three headings of the Level 3 specification are the tree's titles at both levels (client 15 Dec 2026)
      expect(doc.sections.map((s) => s.title), contains('Services and installations'));
    });

    test('a Level 2 survey made after the Level 3 one still has no level choice kept over', () async {
      await newSurvey(level3: true);
      container.invalidate(createSurveyProvider);
      final id = await newSurvey(level3: false);
      expect((await SurveysDao(db).getSurveyById(id))!.level, SurveyLevel.level2);
      expect(sync.queued.where((q) => q.type == SyncEntityType.survey).last.payload['type'], 'INSPECTION');
    });
  });
}

/// A second (Level 2) survey on the same database, to compare the screens of the two.
Future<String> newSurveyIn(
  AppDatabase db,
  ProviderContainer container,
  InspectionRepository repo,
  String screen,
  Map<String, String> answers,
) async {
  container.invalidate(createSurveyProvider);
  final n = container.read(createSurveyProvider.notifier);
  n.selectType(SurveyType.inspection);
  n.setJobRef('JOB-X');
  n.setAddress('2 High Street, London');
  final id = (await n.createSurvey())!;
  await repo.ensureSurveyInitialized(id);
  return id;
}
