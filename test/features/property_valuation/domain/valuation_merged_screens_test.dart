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

/// Answers saved on a held screen as the merged screen reads them (the wall type a construction screen stood for).
Map<String, String> _asMerged(String primary, String held, Map<String, String> answers) =>
    held == primary ? answers : mergeValuationAnswers(primary, const {}, {held: answers});

/// Merged screens that print one of the screens they hold (the wall type decides which): what the other held screens would
/// print for the same answers is not part of the sentences.
const _oneOfTheHeld = {kValuationWallsScreen, kValuationRoofScreen};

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
      expect(ids.sublist(ids.length - 4), ['android_material_design_spinner3', 'cb_e1l_norepair', 'et_screen_notes'].toList()..insert(0, 'e1l_rw_covered_over_with_roofing'),
          reason: 'own fields, Removed chimney or pots (15 Dec), the two Condition fields, the Notes box');
      final condition = nodes['activity_outside_property_stacks']!.fields.firstWhere((f) => f.id == 'android_material_design_spinner3');
      expect(condition.label, 'Condition');
      expect(condition.options, ['Good', 'Reasonable', 'Fair', 'Poor', 'Very poor']);
    });
  });

  group('the subs of the merged screens (client, 3 Dec 2026)', () {
    List<String> labels(String id) => [for (final f in nodes[id]!.fields) if (f.type == InspectionFieldType.label) f.label];
    test('Floor: its own heading, then DPC, then Sub Floor Vents', () {
      expect(labels('val_floor_ext'), ['Floor', 'Damp Proof Course', 'Sub Floor Vents']);
    });
    test('Roof Structure: Wood Boring and Timber Decay follow, each under its own heading', () {
      final l = labels('activity_inside_property_about_roof_structure');
      expect(l.indexOf('Wood Boring'), greaterThan(0));
      expect(l.indexOf('Timber Decay'), greaterThan(l.indexOf('Wood Boring')));
      final ids = [for (final f in nodes['activity_inside_property_about_roof_structure']!.fields) f.id];
      expect(ids.indexOf('label_wood_boring') + 1, ids.indexOf('actv_insect_infestation'));
      expect(nodes['activity_inside_property_about_roof_structure']!.fields.firstWhere((f) => f.id == 'label_timber_decay').label, 'Timber Decay');
    });
    test('the form hides a heading that is followed by another heading: every sub heading is followed by a field', () {
      const headings = {
        'val_floor_ext': ['label_dpc', 'label_sub_floor_vents'],
        'activity_inside_property_about_roof_structure': ['label_wood_boring', 'label_timber_decay'],
        'activity_inside_property_wap_walls': ['label_decorations_int', 'label_damp_meter'],
        kValuationWallsScreen: ['label_wall_cladding', 'label_walls_ews1', 'label_walls_damp', 'label_movement_status', 'label_walls_trees'],
        kValuationRoofScreen: ['label_rc_material_flat'],
      };
      for (final e in headings.entries) {
        final fields = nodes[e.key]!.fields;
        for (final h in e.value) {
          final i = fields.indexWhere((f) => f.id == h);
          expect(i, greaterThanOrEqualTo(0), reason: '${e.key} $h');
          expect(fields[i].type, InspectionFieldType.label, reason: h);
          expect(fields[i + 1].type, isNot(InspectionFieldType.label), reason: '$h is hidden when a heading follows it');
        }
      }
    });
    test('Walls and Partitions: Internal Decorations, then Damp', () {
      final l = labels('activity_inside_property_wap_walls');
      expect(l.indexOf('Internal Decorations'), greaterThan(l.indexOf('Wall finish comprises')));
      expect(l.indexOf('Damp'), greaterThan(l.indexOf('Internal Decorations')));
    });
    test('a merged screen prints the sentences of its parts one after the other, in the order of the form', () {
      final out = engine.buildPhrases('activity_inside_property_wap_walls', {
        'f3m_solid_masonry': 'true',
        'actv_condition_dec_int': 'Good',
        'actv_damp_meter': 'Damp Not Found',
      });
      expect(out.length, greaterThanOrEqualTo(3));
      expect(out.first, startsWith('Description: The walls are formed of solid masonry'));
      expect(out[out.length - 2].toLowerCase(), contains('internal decorations'));
      expect(out.last, 'No Damp: Random moisture readings were taken to accessible wall surfaces using a hand-held electronic moisture meter. No elevated moisture readings were recorded at the time of inspection.');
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
        // The screen itself is a held screen only when it existed before (Main Walls has a new id).
        for (final held in e.value.where(baseline.containsKey)) {
          final rows = baseline[held] as List?;
          expect(rows, isNotNull, reason: 'no baseline for $held');
          for (final row in rows!) {
            final saved = (row[0] as Map).map((k, v) => MapEntry('$k', '$v'));
            // Before, the Solid brick, Cavity brick, Cavity block and Timber frame screens printed their description with
            // nothing filled in. Main Walls prints it once a wall type is chosen (client list, 3 Dec 2026).
            if (saved.isEmpty && e.key == kValuationWallsScreen) continue;
            // The Pitched roof screen printed nothing for an empty one, but Roof Covering needs a type for its description.
            if (saved.isEmpty && e.key == kValuationRoofScreen) continue;
            final answers = _asMerged(e.key, held, saved);
            // The baseline holds the printed sentences of this screen; the screens it is merged with print what they
            // print for the same answers (answers saved by older builds can hold a tick of another of the screens).
            final expected = [
              for (final id in _oneOfTheHeld.contains(e.key) ? [held] : e.value)
                if (id == held) ...(row[1] as List).map((x) => '$x') else ...engine.buildPhrasesWithoutHeld(id, answers),
            ];
            final got = engine.buildPhrases(e.key, answers);
            checked++;
            if (jsonEncode(got) != jsonEncode(expected)) diffs.add('${e.key} <- $held $answers\n  was: $expected\n  now: $got');
          }
        }
      }
      final out = Platform.environment['MERGED_DIFF_OUT'];
      if (out != null) File(out).writeAsStringSync(diffs.join('\n'));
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

    test('every held screen: what a survey saved there shows and prints on the screen that holds it', () async {
      const saved = {
        'activity_outside_property_chimney_removed_pots': {'cb_Removed_pots': 'true', 'e1l_rm_front': 'true', 'e1l_rw_removed': 'true'},
        'activity_outside_property_condition': {'android_material_design_spinner3': 'Good'},
        'val_dpc': {'actv_condition_dpc': 'Good'},
        'val_sub_floor_vents': {'actv_condition_sub_floor': 'Fair'},
        'activity_inside_property_repair_insect_infestation': {'actv_insect_infestation': 'Wood boring noted'},
        'activity_inside_property_repair_timber_rot': {'f1r_wet_rot': 'true'},
        'val_decorations_int': {'actv_condition_dec_int': 'Good'},
        'val_damp_meter': {'actv_damp_meter': 'Damp Not Found'},
        'activity_outside_property_main_walls_about_wall': {'actv_condition': 'Good'},
        'activity_outside_property_main_walls_about_wall__cavity_brick_wall': {'et_thickness': '300'},
        'activity_outside_property_main_walls_about_wall__cavity_block_wall': {'cb_painted': 'true'},
        'activity_outside_property_main_walls_about_wall__cavity_stud_wall': {'cb_painted': 'true'},
        'activity_outside_property_main_walls_about_wall__other': {'actv_wall_type': 'Cavity', 'actv_condition': 'Fair'},
        'activity_outside_property_main_walls_cladding': {'e4c_timber_cladding': 'true'},
        'activity_outside_property_main_walls_ews1': {'actv_ews1': 'EWS1 form required'},
        'activity_outside_property_main_walls_damp': {'actv_status': 'Damp found'},
        'activity_outside_property_main_walls_movements': {'mv_normal_defects': 'true'},
        'activity_outside_property_main_wall_repairs_near_by_tress': {'actv_trees': 'Tree defects noted'},
        'val_wall_tie_corrosion': {'cb_wall_tie_corrosion': 'true'},
        'outside_property_about_roof_layout': {'actv_condition': 'Good'},
        'outside_property_about_roof_layout__mansard': {'actv_condition': 'Fair'},
        'outside_property_about_roof_layout__flat': {'actv_condition': 'Good', 'cb_mineral_felt': 'true', 'cb_old_roof_covering': 'true'},
        'val_flashings': {'actv_condition_flashings': 'Good'},
      };
      // The wall type the earlier construction screen stood for is read with the answers.
      const wallType = {
        'activity_outside_property_main_walls_about_wall': 'Solid brick',
        'activity_outside_property_main_walls_about_wall__cavity_brick_wall': 'Cavity brick',
        'activity_outside_property_main_walls_about_wall__cavity_block_wall': 'Cavity blockwork',
        'activity_outside_property_main_walls_about_wall__cavity_stud_wall': 'Timber frame',
        'outside_property_about_roof_layout': 'Pitched',
        'outside_property_about_roof_layout__mansard': 'Mansard',
      };
      // The Flat Roof fields that share an id with the Pitched ones are read under the id they have on Roof Covering.
      const flatRead = {'actv_condition': 'actv_condition_flat', 'cb_old_roof_covering': 'cb_old_roof_covering_flat'};
      expect(saved.keys.toSet(), kValuationHeldBy.keys.toSet(), reason: 'a held screen without a case');
      for (final e in saved.entries) {
        final (_, repo) = await open();
        await repo.saveScreenAnswers(surveyId: survey, screenId: e.key, answers: e.value);
        final primary = kValuationHeldBy[e.key]!;
        final shown = await repo.getScreenAnswersMap(survey, primary);
        final expectedShown = {
          for (final f in e.value.entries) (e.key == 'outside_property_about_roof_layout__flat' ? flatRead[f.key] ?? f.key : f.key): f.value,
          if (wallType.containsKey(e.key)) (e.key.contains('roof') ? 'actv_roof_type' : 'actv_wall_type'): wallType[e.key]!,
        };
        expect(shown, expectedShown, reason: e.key);
        expect((await repo.getAllAnswersForSurvey(survey))[primary], expectedShown, reason: e.key);
        expect(engine.buildPhrases(primary, shown), containsAll(engine.buildPhrases(e.key, e.value)), reason: e.key);
      }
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
