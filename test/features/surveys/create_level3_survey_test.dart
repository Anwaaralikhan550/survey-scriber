// Level 3 step L1.2: how a Level 3 Building Survey is started: the booking type and the choice in the create form.
import 'package:drift/native.dart';
import 'package:flutter/material.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:mocktail/mocktail.dart';
import 'package:survey_scriber/core/database/app_database.dart' hide Survey;
import 'package:survey_scriber/core/database/daos/surveys_dao.dart';
import 'package:survey_scriber/core/database/database_providers.dart';
import 'package:survey_scriber/core/sync/sync_manager.dart';
import 'package:survey_scriber/core/sync/sync_state.dart';
import 'package:survey_scriber/features/scheduling/domain/entities/booking.dart';
import 'package:survey_scriber/features/scheduling/presentation/pages/create_booking_page.dart';
import 'package:survey_scriber/features/surveys/presentation/pages/create_survey_page.dart';
import 'package:survey_scriber/features/surveys/presentation/providers/create_survey_provider.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

class _Sync extends StateNotifier<SyncState> with Mock implements SyncStateNotifier {
  _Sync() : super(const SyncState());

  final queued = <({SyncAction action, String id, Map<String, dynamic> payload})>[];

  @override
  Future<void> queueSync({
    required SyncEntityType entityType,
    required String entityId,
    required SyncAction action,
    required Map<String, dynamic> payload,
  }) async {
    queued.add((action: action, id: entityId, payload: payload));
  }
}

void main() {
  group('booking survey type', () {
    test('the three types keep their wire values and labels', () {
      expect(BookingSurveyType.homeSurvey.wireValue, 'home_survey');
      expect(BookingSurveyType.valuation.wireValue, 'valuation');
      expect(BookingSurveyType.buildingSurvey.wireValue, 'building_survey');
      expect(BookingSurveyType.buildingSurvey.label, 'Building Survey');
      for (final t in BookingSurveyType.values) {
        expect(BookingSurveyType.fromWire(t.wireValue), t);
      }
      expect(BookingSurveyType.fromWire(null), BookingSurveyType.homeSurvey);
      expect(BookingSurveyType.fromWire('something else'), BookingSurveyType.homeSurvey);
    });
  });

  group('creating a survey from the form', () {
    late AppDatabase db;
    late _Sync sync;
    late ProviderContainer container;

    setUp(() {
      db = AppDatabase.forTesting(NativeDatabase.memory());
      sync = _Sync();
      container = ProviderContainer(overrides: [
        appDatabaseProvider.overrideWithValue(db),
        syncStateProvider.overrideWith((ref) => sync),
      ]);
      container.listen(createSurveyProvider, (_, __) {});
    });

    tearDown(() async {
      container.dispose();
      await db.close();
    });

    Future<Survey> create(SurveyType type, {SurveyLevel? level}) async {
      final n = container.read(createSurveyProvider.notifier);
      n.selectType(type);
      if (level != null) n.setLevel(level);
      n.setJobRef('R1');
      n.setAddress('1 High St');
      final id = await n.createSurvey();
      expect(id, isNotNull);
      return (await SurveysDao(db).getSurveyById(id!))!;
    }

    test('an inspection is Level 2 unless Level 3 is chosen', () async {
      final s = await create(SurveyType.inspection);
      expect(s.level, SurveyLevel.level2);
      expect(s.title, 'Inspection - R1');
      expect(sync.queued.single.payload['type'], 'INSPECTION');
    });

    test('a Level 3 inspection is saved as Level 3, titled Building Survey, and sent as LEVEL_3', () async {
      final s = await create(SurveyType.inspection, level: SurveyLevel.level3);
      expect(s.type, SurveyType.inspection);
      expect(s.level, SurveyLevel.level3);
      expect(s.isLevel3, isTrue);
      expect(s.title, 'Building Survey - R1');
      expect(sync.queued.single.action, SyncAction.create);
      expect(sync.queued.single.payload['type'], 'LEVEL_3');
    });

    test('Level 3 chosen and then a valuation: the level is dropped', () async {
      final n = container.read(createSurveyProvider.notifier);
      n.selectType(SurveyType.inspection);
      n.setLevel(SurveyLevel.level3);
      final s = await create(SurveyType.valuation);
      expect(s.level, SurveyLevel.level2);
      expect(s.title, 'Valuation - R1');
      expect(sync.queued.single.payload['type'], 'VALUATION');
    });
  });

  group('the create form', () {
    testWidgets('an inspection form offers Level 2 and Level 3; Level 3 is remembered', (t) async {
      late WidgetRef captured;
      await t.pumpWidget(ProviderScope(
        child: MaterialApp(
          home: Consumer(builder: (c, ref, _) {
            captured = ref;
            return const CreateSurveyPage();
          }),
        ),
      ));
      await t.pumpAndSettle();

      expect(find.byKey(const ValueKey('survey-level')), findsOneWidget);
      expect(find.text('Report: Level 2 Home Survey'), findsOneWidget);
      expect(captured.read(createSurveyProvider).level, SurveyLevel.level2);

      await t.tap(find.text('Level 3'));
      await t.pumpAndSettle();

      expect(find.text('Report: Level 3 Building Survey'), findsOneWidget);
      expect(captured.read(createSurveyProvider).level, SurveyLevel.level3);
    });

    testWidgets('a valuation form has no level choice', (t) async {
      await t.pumpWidget(const ProviderScope(
        child: MaterialApp(home: CreateSurveyPage(initialType: SurveyType.valuation)),
      ));
      await t.pumpAndSettle();
      expect(find.byKey(const ValueKey('survey-level')), findsNothing);
    });
  });

  group('the booking form', () {
    /// Opens the form on a 360 dp phone and returns every layout error it reported.
    Future<List<FlutterErrorDetails>> openOnNarrowPhone(WidgetTester t, {double textScale = 1}) async {
      final errors = <FlutterErrorDetails>[];
      final old = FlutterError.onError;
      FlutterError.onError = errors.add;
      await t.binding.setSurfaceSize(const Size(360, 800));
      t.platformDispatcher.textScaleFactorTestValue = textScale;
      addTearDown(() {
        FlutterError.onError = old;
        t.binding.setSurfaceSize(null);
        t.platformDispatcher.clearTextScaleFactorTestValue();
      });
      await t.pumpWidget(const ProviderScope(child: MaterialApp(home: CreateBookingPage())));
      await t.pumpAndSettle();
      return errors;
    }

    // The date row of this form overflows on a 360 dp phone for a long date (not part of this step), so the
    // check is on the survey type selector only: no layout error may come from the segmented button.
    bool fromSelector(FlutterErrorDetails d) =>
        d.toString(minLevel: DiagnosticLevel.info).contains('segmented_button');

    /// The three labels sit inside the selector, side by side, none over another.
    void expectLabelsFit(WidgetTester t) {
      final box = t.getRect(find.byType(SegmentedButton<BookingSurveyType>));
      final labels = ['Home Survey', 'Building', 'Valuation'].map((l) => t.getRect(find.text(l))).toList();
      for (final r in labels) {
        expect(r.left, greaterThanOrEqualTo(box.left));
        expect(r.right, lessThanOrEqualTo(box.right));
      }
      for (var i = 0; i < labels.length - 1; i++) {
        expect(labels[i].right, lessThanOrEqualTo(labels[i + 1].left), reason: 'label ${i + 1} overlaps label ${i + 2}');
      }
      expect(box.right, lessThanOrEqualTo(360));
    }

    testWidgets('offers Building Survey beside Home Survey and Valuation on a narrow phone', (t) async {
      final errors = await openOnNarrowPhone(t);

      expect(find.text('Home Survey'), findsOneWidget);
      expect(find.text('Building'), findsOneWidget);
      expect(find.text('Valuation'), findsOneWidget);

      await t.tap(find.text('Building'));
      await t.pumpAndSettle();
      final button = t.widget<SegmentedButton<BookingSurveyType>>(find.byType(SegmentedButton<BookingSurveyType>));
      expect(button.selected, {BookingSurveyType.buildingSurvey});
      expect(errors.where(fromSelector), isEmpty);
      expectLabelsFit(t);
    });

    testWidgets('the selector still fits with the phone text 15% larger', (t) async {
      final errors = await openOnNarrowPhone(t, textScale: 1.15);
      expect(find.text('Building'), findsOneWidget);
      expect(errors.where(fromSelector), isEmpty);
      expectLabelsFit(t);
    });
  });
}
