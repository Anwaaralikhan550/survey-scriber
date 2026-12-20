// Main Walls, marked file "Valuation Edit Dec3.docx" and the client's answer to question 6 (3 Dec 2026): one screen, the wall
// type is a list on it, Cladding / EWS1 / Damp / Movements / Nearby Tree / Wall Tie Corrosion follow as subs.
// docs/CLIENT-EDITS-DEC04-PLAN.md, step D5.
import 'dart:io';

import 'package:drift/drift.dart' hide isNotNull;
import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/core/database/app_database.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/data/valuation_repository.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_merged_screens.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final engine = ValuationPhraseEngine();
  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final nodes = {for (final sec in tree.sections) for (final n in sec.nodes) n.id: n};
  List<String> fieldIds(String screen) => [for (final f in nodes[screen]!.fields) f.id];
  InspectionFieldDefinition field(String screen, String id) => nodes[screen]!.fields.firstWhere((f) => f.id == id);
  List<String> phrases(String screen, Map<String, String> a) => engine.buildPhrases(screen, a);

  const walls = kValuationWallsScreen;
  const solid = 'activity_outside_property_main_walls_about_wall';
  const brick = 'activity_outside_property_main_walls_about_wall__cavity_brick_wall';
  const block = 'activity_outside_property_main_walls_about_wall__cavity_block_wall';
  const stud = 'activity_outside_property_main_walls_about_wall__cavity_stud_wall';
  const other = 'activity_outside_property_main_walls_about_wall__other';

  group('D5 Main Walls: one screen, the wall type is a list on it', () {
    const subs = {
      'activity_outside_property_main_walls_cladding': {'e4c_timber_cladding': 'true'},
      'activity_outside_property_main_walls_ews1': {'actv_ews1': 'EWS1 form required'},
      'activity_outside_property_main_walls_damp': {'actv_status': 'Damp found', 'e4d_cause_roof_leak': 'true'},
      'activity_outside_property_main_walls_movements': {'mv_normal_defects': 'true'},
      'activity_outside_property_main_wall_repairs_near_by_tress': {'actv_trees': 'Tree defects noted', 'e4td_cracking': 'true'},
      'val_wall_tie_corrosion': {'cb_wall_tie_corrosion': 'true'},
    };
    String desc(String type) => 'Description: The external walls of the building are constructed of $type walls.';
    const cond = 'Condition: Where visible, the walls appear in good condition, consistent with their age and construction.';

    test('the tree has Main Walls only: none of the earlier wall screens', () {
      expect(nodes[walls]!.title, 'Main Walls');
      expect(nodes[walls]!.parentId, 'outside_property');
      for (final old in valuationAbsorbedScreens(walls)) {
        expect(nodes.containsKey(old), isFalse, reason: old);
      }
    });
    test('the wall type is the client list, in his order; Cavity blockwork is kept for surveys that chose it, not offered', () {
      final f = field(walls, 'actv_wall_type');
      expect(f.label, 'Construction type');
      expect(f.options, [
        'Solid brick', 'Solid masonry', 'Cavity brick', 'Cavity', 'Timber frame', 'Steel frame', 'Concrete',
        'Precast concrete panels', 'Other', 'Cavity blockwork',
      ]);
      expect(f.offeredOptions(''), f.options!.take(9));
      expect(f.offeredOptions('Cavity blockwork'), f.options);
      expect(field(walls, 'actv_wall_type_other_text').conditionalOn, 'actv_wall_type=Other');
      expect(fieldIds(walls).indexOf('actv_wall_type'), 0);
      expect(fieldIds(walls).indexOf('actv_wall_type_other_text'), 1);
    });
    test('Cladding, EWS1, Damp, Movements and Nearby Tree follow as subs, each under its heading', () {
      final ids = fieldIds(walls);
      const headings = ['label_wall_cladding', 'label_walls_ews1', 'label_walls_damp', 'label_movement_status', 'label_walls_trees'];
      var last = ids.indexOf('label_wall_finished');
      for (final h in headings) {
        expect(ids.indexOf(h), greaterThan(last), reason: h);
        last = ids.indexOf(h);
      }
      expect([for (final h in headings) field(walls, h).label], ['Cladding', 'EWS1', 'Damp', 'Movements', 'Nearby Tree']);
      expect(ids.toSet().length, ids.length, reason: 'no field id twice');
    });
    test('Wall Tie Corrosion is not on the form (client, 5 Dec 2026, answer 3: "No Remove"); a survey that has it still prints it', () {
      final ids = fieldIds(walls);
      for (final gone in const ['label_wall_tie', 'cb_wall_tie_corrosion', 'et_general_remarks_wall_tie']) {
        expect(ids, isNot(contains(gone)), reason: gone);
      }
      expect(ids.where((i) => i != 'et_screen_notes').last, 'e4td_other_text', reason: 'Nearby Tree is the last sub now (the Notes box of 15 Dec 2026 comes after it)');
      expect(phrases('val_wall_tie_corrosion', {'cb_wall_tie_corrosion': 'true'}), isNotEmpty);
    });

    test('every type of the list prints its words; the panels are not walls', () {
      expect(phrases(walls, {'actv_wall_type': 'Solid brick'}), [desc('solid brick')]);
      expect(phrases(walls, {'actv_wall_type': 'Cavity brick'}), [desc('cavity brick')]);
      expect(phrases(walls, {'actv_wall_type': 'Timber frame'}), [desc('timber frame')]);
      expect(phrases(walls, {'actv_wall_type': 'Cavity blockwork'}), [desc('cavity blockwork')]);
      for (final t in const ['Solid masonry', 'Cavity', 'Steel frame', 'Concrete']) {
        expect(phrases(walls, {'actv_wall_type': t}), [desc(t.toLowerCase())], reason: t);
      }
      expect(phrases(walls, {'actv_wall_type': 'Precast concrete panels'}),
          ['Description: The external walls of the building are constructed of precast concrete panels.']);
      expect(phrases(walls, {'actv_wall_type': 'Other', 'actv_wall_type_other_text': 'Glass curtain'}), [desc('glass curtain')]);
    });
    test('Other with no words prints no description', () {
      expect(phrases(walls, {'actv_wall_type': 'Other'}), isEmpty);
    });
    test('the condition prints with any type, and without one (the description needs the type)', () {
      for (final t in const ['Solid brick', 'Cavity brick', 'Timber frame', 'Cavity', 'Concrete']) {
        expect(phrases(walls, {'actv_wall_type': t, 'actv_condition': 'Good'}).last, cond, reason: t);
      }
      expect(phrases(walls, {'actv_condition': 'Good'}), [cond]);
      expect(phrases(walls, {}), isEmpty);
    });
    test('each sub prints what its own screen printed', () {
      for (final e in subs.entries) {
        final expected = phrases(e.key, e.value);
        expect(expected, isNotEmpty, reason: '${e.key} prints');
        expect(phrases(walls, e.value), expected, reason: e.key);
      }
    });
    test('type first, then the subs in the order of the form', () {
      final all = {for (final e in subs.values) ...e};
      final out = phrases(walls, {'actv_wall_type': 'Cavity brick', 'actv_condition': 'Good', ...all});
      expect(out.first, desc('cavity brick'));
      expect(out[1], cond);
      expect(out.sublist(2), [for (final e in subs.entries) ...phrases(e.key, e.value)]);
    });
  });

  group('D5 answers saved on the earlier wall screens', () {
    Map<String, String> read(Map<String, Map<String, String>> saved, [Map<String, String> own = const {}]) =>
        mergeValuationAnswers(walls, own, saved);

    test('the construction screen that held answers gives the wall type, and its fields', () {
      expect(read({solid: {'actv_condition': 'Good'}}), {'actv_condition': 'Good', 'actv_wall_type': 'Solid brick'});
      expect(read({brick: {'et_thickness': '270'}}), {'et_thickness': '270', 'actv_wall_type': 'Cavity brick'});
      expect(read({block: {'cb_painted': 'true'}}), {'cb_painted': 'true', 'actv_wall_type': 'Cavity blockwork'});
      expect(read({stud: {'cb_painted': 'true'}}), {'cb_painted': 'true', 'actv_wall_type': 'Timber frame'});
    });
    test('the Other screen keeps the type it had; its old "other" box (typed words) becomes Other', () {
      expect(read({other: {'actv_wall_type': 'Steel frame', 'actv_condition': 'Fair'}}), {'actv_wall_type': 'Steel frame', 'actv_condition': 'Fair'});
      expect(read({other: {'actv_condition': 'Fair'}}), {'actv_condition': 'Fair'}, reason: 'no type was ever chosen');
      final typed = read({other: {'other': 'rammed earth'}});
      expect(typed, {'actv_wall_type': 'Other', 'actv_wall_type_other_text': 'rammed earth'});
      expect(phrases(walls, typed), ['Description: The external walls of the building are constructed of rammed earth walls.']);
    });
    test('the first screen with answers wins; the fields of the others are not mixed in', () {
      expect(read({solid: {'actv_condition': 'Good'}, brick: {'actv_condition': 'Poor', 'et_thickness': '270'}}),
          {'actv_condition': 'Good', 'actv_wall_type': 'Solid brick'});
    });
    test('the subs are always taken over, each field once', () {
      expect(read({solid: {'actv_condition': 'Good'}, 'activity_outside_property_main_walls_cladding': {'e4c_timber_cladding': 'true'}}),
          {'actv_condition': 'Good', 'actv_wall_type': 'Solid brick', 'e4c_timber_cladding': 'true'});
    });
    test('once Main Walls has answers of its own, nothing of the construction screens is taken over', () {
      expect(read({solid: {'actv_condition': 'Good'}}, {'e4c_timber_cladding': 'true'}), {'e4c_timber_cladding': 'true'});
      expect(read({solid: {'actv_condition': 'Good'}}, {'actv_wall_type': ''}), {'actv_wall_type': ''});
    });
  });

  group('D5 a survey saved on the earlier tree (database)', () {
    const survey = 's1';

    Future<(AppDatabase, ValuationRepository)> open() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = ValuationRepository(db);
      expect(await repo.ensureSurveyInitialized(survey), isTrue);
      return (db, repo);
    }

    /// The survey as the earlier tree made it: no row for Main Walls yet.
    Future<void> asEarlierTree(AppDatabase db) =>
        (db.delete(db.inspectionV2Screens)..where((t) => t.surveyId.equals(survey) & t.screenId.equals(walls))).go();

    Future<void> addRow(AppDatabase db, String screen, {String? note, bool completed = false}) =>
        db.into(db.inspectionV2Screens).insert(InspectionV2ScreensCompanion.insert(
              id: '${survey}_val_$screen',
              surveyId: survey,
              sectionKey: 'property_inspection',
              screenId: screen,
              title: screen,
              displayOrder: 99,
              createdAt: DateTime(2026, 12, 1),
              nodeType: const Value('screen'),
              parentId: const Value('outside_property'),
              userNote: Value(note),
              isCompleted: Value(completed),
            ));

    test('answers saved on the Cavity brick screen and Cladding show on Main Walls, with the wall type', () async {
      final (_, repo) = await open();
      await repo.saveScreenAnswers(surveyId: survey, screenId: brick, answers: {'et_thickness': '270', 'actv_condition': 'Good'});
      await repo.saveScreenAnswers(
          surveyId: survey, screenId: 'activity_outside_property_main_walls_cladding', answers: {'e4c_timber_cladding': 'true'});
      final shown = await repo.getScreenAnswersMap(survey, walls);
      expect(shown, {
        'et_thickness': '270', 'actv_condition': 'Good', 'actv_wall_type': 'Cavity brick', 'e4c_timber_cladding': 'true',
      });
      expect((await repo.getAllAnswersForSurvey(survey))[walls], shown);
      final out = engine.buildPhrases(walls, shown);
      expect(out.first, 'Description: The external walls of the building are constructed of 270 mm cavity brick walls.');
    });

    test('saving Main Walls keeps the wall type that was read; the surveyor can change it', () async {
      final (_, repo) = await open();
      await repo.saveScreenAnswers(surveyId: survey, screenId: solid, answers: {'actv_condition': 'Good'});
      final loaded = await repo.getScreenAnswersMap(survey, walls);
      await repo.saveScreenAnswers(surveyId: survey, screenId: walls, answers: loaded);
      expect((await repo.getScreenAnswersMap(survey, walls))['actv_wall_type'], 'Solid brick');
      await repo.saveScreenAnswers(surveyId: survey, screenId: walls, answers: {...loaded, 'actv_wall_type': 'Concrete'});
      expect((await repo.getScreenAnswersMap(survey, walls))['actv_wall_type'], 'Concrete');
    });

    test('opening the survey on the new tree: Main Walls is completed when the Solid brick screen was, notes of all join', () async {
      final (db, repo) = await open();
      await asEarlierTree(db);
      await addRow(db, solid, note: 'solid note', completed: true);
      await addRow(db, 'activity_outside_property_main_walls_cladding', note: 'cladding note');
      expect(await repo.ensureSurveyInitialized(survey), isTrue);
      final row = await (db.select(db.inspectionV2Screens)..where((t) => t.surveyId.equals(survey) & t.screenId.equals(walls))).getSingle();
      expect(row.isCompleted, isTrue);
      expect(row.userNote, 'solid note\n\ncladding note');
      for (final held in valuationAbsorbedScreens(walls)) {
        final rows = await (db.select(db.inspectionV2Screens)..where((t) => t.surveyId.equals(survey) & t.screenId.equals(held))).get();
        expect(rows, isEmpty, reason: held);
      }
    });

    test('a survey whose Solid brick screen was not completed has Main Walls not completed', () async {
      final (db, repo) = await open();
      await asEarlierTree(db);
      await addRow(db, solid);
      expect(await repo.ensureSurveyInitialized(survey), isTrue);
      final row = await (db.select(db.inspectionV2Screens)..where((t) => t.surveyId.equals(survey) & t.screenId.equals(walls))).getSingle();
      expect(row.isCompleted, isFalse);
    });
  });
}
