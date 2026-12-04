// Screens the client folded into one (marked file "Valuation Edit Dec3.docx", 3 Dec 2026), docs/CLIENT-EDITS-DEC04-PLAN.md.
// A merged screen prints what the screens it holds printed, with the same bank keys; surveys saved before the merge keep
// their answers, notes and edited phrases on the screen that holds them now.
import 'dart:convert';
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/core/database/app_database.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/data/valuation_repository.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

const _baselinePath = 'tmp/valuation-bank-migration/baseline.json.gz';

/// Answers of a held screen as the merged screen holds them (a type a surveyor now chooses, ids that were renamed).
Map<String, String> _asMerged(String primary, String held, Map<String, String> answers) => answers;

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final engine = ValuationPhraseEngine.catalog(
    ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync()),
  );
  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final nodes = {for (final s in tree.sections) for (final n in s.nodes) n.id: n};

  group('the tree', () {
    test('a held screen is not a node, the screen that holds it is', () {
      for (final e in kValuationMergedScreens.entries) {
        expect(nodes.containsKey(e.key), isTrue, reason: e.key);
        for (final held in e.value.skip(1)) {
          expect(nodes.containsKey(held), isFalse, reason: held);
        }
      }
    });
    test('no field id is used twice on a merged screen', () {
      for (final primary in kValuationMergedScreens.keys) {
        final ids = [for (final f in nodes[primary]!.fields) f.id];
        expect(ids.toSet().length, ids.length, reason: primary);
      }
    });
    test('Chimney Stacks holds the two Condition fields after its own', () {
      final ids = [for (final f in nodes['activity_outside_property_stacks']!.fields) f.id];
      expect(ids.sublist(ids.length - 3), ['actv_stack_number', 'android_material_design_spinner3', 'cb_e1l_norepair']);
      final condition = nodes['activity_outside_property_stacks']!.fields.firstWhere((f) => f.id == 'android_material_design_spinner3');
      expect(condition.label, 'Condition');
      expect(condition.options, ['Good', 'Reasonable', 'Fair', 'Poor', 'Very poor']);
    });
  });

  group('sentences', () {
    test('every case the screens printed before the merge prints the same on the merged screen', () {
      final file = File(_baselinePath);
      expect(file.existsSync(), isTrue, reason: 'baseline missing');
      final baseline = jsonDecode(utf8.decode(gzip.decode(file.readAsBytesSync()))) as Map<String, dynamic>;
      var checked = 0;
      final diffs = <String>[];
      for (final e in kValuationMergedScreens.entries) {
        for (final held in e.value) {
          final rows = baseline[held] as List?;
          expect(rows, isNotNull, reason: 'no baseline for $held');
          for (final row in rows!) {
            final answers = _asMerged(e.key, held, (row[0] as Map).map((k, v) => MapEntry('$k', '$v')));
            final expected = (row[1] as List).map((x) => '$x').toList();
            final got = engine.buildPhrases(e.key, answers);
            checked++;
            if (jsonEncode(got) != jsonEncode(expected)) diffs.add('${e.key} <- $held $answers\n  was: $expected\n  now: $got');
          }
        }
      }
      // ignore: avoid_print
      print('merged screens: $checked cases checked, ${diffs.length} differ');
      expect(checked, greaterThan(0));
      expect(diffs, isEmpty, reason: diffs.take(8).join('\n'));
    });

    test('Chimney Stacks: stacks sentence first, then the condition, both from the same answers', () {
      const stacks = 'activity_outside_property_stacks';
      const condition = 'activity_outside_property_condition';
      final a = {
        'st_brick': 'true',
        'actv_stack_appearance': 'original',
        'android_material_design_spinner3': 'Good',
        'cb_e1l_norepair': 'true',
      };
      final merged = engine.buildPhrases(stacks, a);
      expect(merged, [...engine.buildPhrases(stacks, {'st_brick': 'true', 'actv_stack_appearance': 'original'}), ...engine.buildPhrases(condition, a)]);
      expect(merged.length, greaterThan(1));
      expect(merged.first, startsWith('Description: The chimney stack(s) are constructed of brick and some or all the stacks are original.'));
    });

    test('the held screen id still prints as before (surveys and tools that ask for it)', () {
      expect(engine.buildPhrases('activity_outside_property_condition', {'android_material_design_spinner3': 'Poor'}), isNotEmpty);
    });
  });

  group('answers saved before the merge', () {
    test('the merged screen adds what its held screens saved; its own answers win', () {
      const stacks = 'activity_outside_property_stacks';
      expect(
        mergeValuationAnswers(stacks, {'st_brick': 'true'}, {
          'activity_outside_property_condition': {'android_material_design_spinner3': 'Good', 'cb_e1l_norepair': 'true'},
        }),
        {'st_brick': 'true', 'android_material_design_spinner3': 'Good', 'cb_e1l_norepair': 'true'},
      );
      expect(
        mergeValuationAnswers(stacks, {'android_material_design_spinner3': 'Fair'}, {
          'activity_outside_property_condition': {'android_material_design_spinner3': 'Good'},
        }),
        {'android_material_design_spinner3': 'Fair'},
        reason: 'the surveyor changed it on the merged screen',
      );
      expect(
        mergeValuationAnswers(stacks, {'android_material_design_spinner3': ''}, {
          'activity_outside_property_condition': {'android_material_design_spinner3': 'Good'},
        }),
        {'android_material_design_spinner3': ''},
        reason: 'a box the surveyor cleared stays cleared',
      );
    });
    test('a screen that holds nothing, or a held screen, is read as it is', () {
      expect(mergeValuationAnswers('general_details', {'a': '1'}, {'x': {'b': '2'}}), {'a': '1'});
      expect(mergeValuationAnswers('activity_outside_property_condition', {'a': '1'}, {'x': {'b': '2'}}), {'a': '1'});
    });
  });

  group('a survey saved on the earlier tree (database)', () {
    const survey = 's1';
    const stacks = 'activity_outside_property_stacks';
    const held = 'activity_outside_property_condition';

    Future<(AppDatabase, ValuationRepository)> open() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = ValuationRepository(db);
      expect(await repo.ensureSurveyInitialized(survey), isTrue);
      return (db, repo);
    }

    /// The row the earlier tree had for the held screen.
    Future<void> addHeldRow(AppDatabase db, {String? note, String? phrases, bool manual = false}) async {
      await db.into(db.inspectionV2Screens).insert(InspectionV2ScreensCompanion.insert(
            id: '${survey}_val_$held',
            surveyId: survey,
            sectionKey: 'property_inspection',
            screenId: held,
            title: 'Chimney Stacks Condition',
            displayOrder: 99,
            createdAt: DateTime(2026, 12, 1),
            nodeType: const Value('screen'),
            parentId: const Value('outside_property'),
            userNote: Value(note),
            phraseOutput: Value(phrases),
            phraseEditedManually: Value(manual),
          ));
    }

    Future<InspectionV2Screen> row(AppDatabase db, String screen) => (db.select(db.inspectionV2Screens)
          ..where((t) => t.surveyId.equals(survey) & t.screenId.equals(screen)))
        .getSingle();

    test('its answers show on the merged screen and in the whole-survey read', () async {
      final (_, repo) = await open();
      await repo.saveScreenAnswers(surveyId: survey, screenId: held, answers: {'android_material_design_spinner3': 'Good', 'cb_e1l_norepair': 'true'});
      await repo.saveScreenAnswers(surveyId: survey, screenId: stacks, answers: {'st_brick': 'true'});
      final one = await repo.getScreenAnswersMap(survey, stacks);
      expect(one, {'st_brick': 'true', 'android_material_design_spinner3': 'Good', 'cb_e1l_norepair': 'true'});
      final all = await repo.getAllAnswersForSurvey(survey);
      expect(all[stacks], one);
    });

    test('saving the merged screen keeps what the surveyor cleared', () async {
      final (_, repo) = await open();
      await repo.saveScreenAnswers(surveyId: survey, screenId: held, answers: {'android_material_design_spinner3': 'Good'});
      final loaded = await repo.getScreenAnswersMap(survey, stacks);
      loaded['android_material_design_spinner3'] = '';
      await repo.saveScreenAnswers(surveyId: survey, screenId: stacks, answers: loaded);
      expect((await repo.getScreenAnswersMap(survey, stacks))['android_material_design_spinner3'], '');
      expect((await repo.getAllAnswersForSurvey(survey))[stacks]!['android_material_design_spinner3'], '');
    });

    test('opening the survey on the new tree keeps the notes of both screens and drops the held row', () async {
      final (db, repo) = await open();
      await repo.saveUserNote(surveyId: survey, screenId: stacks, note: 'stack note');
      await repo.setScreenCompleted(surveyId: survey, screenId: stacks, isCompleted: true);
      await addHeldRow(db, note: 'condition note');
      expect(await repo.ensureSurveyInitialized(survey), isTrue, reason: 'the earlier tree had one more screen');
      final after = await row(db, stacks);
      expect(after.userNote, 'stack note\n\ncondition note');
      expect(after.isCompleted, isTrue);
      expect(after.phraseEditedManually, isFalse);
      final held0 = await (db.select(db.inspectionV2Screens)..where((t) => t.surveyId.equals(survey) & t.screenId.equals(held))).get();
      expect(held0, isEmpty);
    });

    test('phrases edited by hand on either screen stay as printed, one after the other', () async {
      final (db, repo) = await open();
      await repo.savePhraseOutput(surveyId: survey, screenId: stacks, phraseJson: '["Stacks as written."]', phraseEditedManually: true);
      await addHeldRow(db, phrases: '["Condition as written."]', manual: true);
      expect(await repo.ensureSurveyInitialized(survey), isTrue);
      final after = await row(db, stacks);
      expect(after.phraseEditedManually, isTrue);
      expect(jsonDecode(after.phraseOutput!), ['Stacks as written.', 'Condition as written.']);
    });

    test('nothing edited by hand: the sentences are made again from the answers', () async {
      final (db, repo) = await open();
      await repo.savePhraseOutput(surveyId: survey, screenId: stacks, phraseJson: '["generated"]');
      await addHeldRow(db, phrases: '["generated too"]');
      expect(await repo.ensureSurveyInitialized(survey), isTrue);
      final after = await row(db, stacks);
      expect(after.phraseEditedManually, isFalse);
    });
  });
}
