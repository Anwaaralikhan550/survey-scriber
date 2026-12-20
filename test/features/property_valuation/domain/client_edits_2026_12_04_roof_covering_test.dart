// Roof Covering, marked file "Valuation Edit Dec3.docx" (3 Dec 2026): Pitched, Mansard and Other are roof types of one
// Roof Covering screen, Flat Roof and Flashings are subs of it. docs/CLIENT-EDITS-DEC04-PLAN.md, step D6.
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

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  final engine = ValuationPhraseEngine();
  final bankRaw = File('assets/property_valuation/phrase_texts.json').readAsStringSync();
  final templates = (jsonDecode(bankRaw) as Map<String, dynamic>)['templates'] as Map<String, dynamic>;
  final tree = InspectionTreePayload.fromJson(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final nodes = {for (final sec in tree.sections) for (final n in sec.nodes) n.id: n};
  List<String> fieldIds(String screen) => [for (final f in nodes[screen]!.fields) f.id];
  InspectionFieldDefinition field(String screen, String id) => nodes[screen]!.fields.firstWhere((f) => f.id == id);
  List<String> phrases(String screen, Map<String, String> a) => engine.buildPhrases(screen, a);

  const roof = kValuationRoofScreen;
  const pitched = 'outside_property_about_roof_layout';
  const mansard = 'outside_property_about_roof_layout__mansard';
  const flat = 'outside_property_about_roof_layout__flat';
  const otherRoof = 'outside_property_about_roof_layout__other';

  group('D6 Roof Covering: one screen, the roof type is a list on it', () {
    test('the tree has Roof Covering only: none of the earlier roof screens, no Flashings screen', () {
      expect(nodes[roof]!.title, 'Roof Covering');
      expect(nodes[roof]!.parentId, 'outside_property');
      for (final old in valuationAbsorbedScreens(roof)) {
        expect(nodes.containsKey(old), isFalse, reason: old);
      }
    });
    test('the roof type is Pitched, Mansard, Other (with its words); it comes first', () {
      final f = field(roof, 'actv_roof_type');
      expect(f.label, 'Roof type');
      expect(f.options, ['Pitched', 'Mansard', 'Other']);
      expect(field(roof, 'actv_roof_type_other_text').conditionalOn, 'actv_roof_type=Other');
      expect(fieldIds(roof).take(2), ['actv_roof_type', 'actv_roof_type_other_text']);
    });
    test('Location and Material, then the Flat Roof sub; the flat fields have ids of their own', () {
      final ids = fieldIds(roof);
      expect(ids.toSet().length, ids.length, reason: 'no field id twice');
      final labels = [for (final f in nodes[roof]!.fields) if (f.type == InspectionFieldType.label) f.label];
      expect(labels, ['Location', 'Material', 'Flat Roof']);
      for (final id in kValuationRoofFlatFields.values) {
        expect(ids.indexOf(id), greaterThanOrEqualTo(ids.indexOf('label_rc_material_flat')), reason: id);
      }
      expect(field(roof, 'etRoofMaterialOther_flat').conditionalOn, 'cb_other_78_flat');
      expect(field(roof, 'etRoofMaterialOther').conditionalOn, 'cb_other_78');
      expect(field(roof, 'actv_condition_flat').options, field(roof, 'actv_condition').options);
    });
    test('Flashings are not on the form (client, 5 Dec 2026, answer 4: "Remove the flashing"); a survey that has them still prints them', () {
      final ids = fieldIds(roof);
      for (final gone in const [
        'label_flashings', 'cb_lead_fl', 'cb_zinc_fl', 'cb_mortar_fl', 'cb_capped_fl', 'cb_vented_fl', 'cb_other_429',
        'et_other_222', 'actv_condition_flashings', 'et_notes_flashings', 'et_general_remarks_flashings',
      ]) {
        expect(ids, isNot(contains(gone)), reason: gone);
      }
      expect(ids.where((i) => i != 'et_screen_notes').last, 'cb_old_roof_covering_flat', reason: 'the Flat Roof sub is the last now (the Notes box of 15 Dec 2026 comes after it)');
      expect(phrases('val_flashings', {'cb_lead_fl': 'true', 'actv_condition_flashings': 'Good'}), isNotEmpty);
    });
  });

  group('D6 sentences', () {
    test('Pitched, Mansard and Other (its typed words) complete the same sentence', () {
      const place = {'cb_main_building': 'true', 'cb_natural': 'true'};
      expect(phrases(roof, {...place, 'actv_roof_type': 'Pitched'}),
          ['Description: The pitched roof covering to the main building is covered with natural slate.']);
      expect(phrases(roof, {...place, 'actv_roof_type': 'Mansard'}),
          ['Description: The mansard roof covering to the main building is covered with natural slate.']);
      expect(phrases(roof, {...place, 'actv_roof_type': 'Other', 'actv_roof_type_other_text': 'Dutch gable'}),
          ['Description: The dutch gable roof covering to the main building is covered with natural slate.']);
    });
    test('Other with no words prints no description; no type prints the condition and the rest, not the description', () {
      expect(phrases(roof, {'cb_main_building': 'true', 'cb_natural': 'true', 'actv_roof_type': 'Other'}), isEmpty);
      expect(phrases(roof, {'cb_main_building': 'true', 'cb_natural': 'true', 'actv_condition': 'Good'}),
          ['Condition: Where visible, the roof covering appears in good condition, consistent with its age and construction.']);
      expect(phrases(roof, {}), isEmpty);
    });
    test('the Other roof sentences have the Pitched wording in the bank', () {
      for (final pair in const [['E2_DESC_PITCHED', 'E2_DESC_OTHER'], ['E2_COND_PITCHED', 'E2_COND_OTHER'], ['E2_OLD_PITCHED', 'E2_OLD_OTHER']]) {
        expect(templates['VB.$otherRoof.${pair[1]}']['text'], templates['VB.$pitched.${pair[0]}']['text'], reason: pair[1]);
        expect(templates['VB.$otherRoof.${pair[1]}']['retired'], isNot(true));
      }
    });
    test('the condition of the flat roof and the condition of the pitched roof are two answers', () {
      final out = phrases(roof, {
        'actv_roof_type': 'Pitched',
        'cb_main_building': 'true',
        'cb_natural': 'true',
        'actv_condition': 'Good',
        'cb_mineral_felt': 'true',
        'actv_condition_flat': 'Poor',
      });
      expect(out.where((p) => p.startsWith('Condition: Where visible, the roof covering appears in good condition')), hasLength(1));
      expect(out.where((p) => p.startsWith('Condition: Where visible, the roof appears in poor condition')), hasLength(1));
      expect(out.where((p) => p.startsWith('Flat roof coverings:')), hasLength(1));
      // the pitched condition alone says nothing about the flat roof
      expect(phrases(roof, {'actv_roof_type': 'Pitched', 'actv_condition': 'Good'}).where((p) => p.contains('the roof appears')), isEmpty);
    });
    test('the flat roof prints on its own fields, with any roof type or none, with the words it had', () {
      final expected = phrases(flat, {'cb_mineral_felt': 'true', 'actv_condition': 'Fair', 'cb_old_roof_covering': 'true'});
      expect(expected, isNotEmpty);
      for (final type in const [null, 'Pitched', 'Mansard']) {
        expect(
          phrases(roof, {'cb_mineral_felt': 'true', 'actv_condition_flat': 'Fair', 'cb_old_roof_covering_flat': 'true', if (type != null) 'actv_roof_type': type}),
          expected,
          reason: '$type',
        );
      }
    });
    test('Flashings print what their own screen printed, after the roof and the flat roof', () {
      final a = {'cb_lead_fl': 'true', 'actv_condition_flashings': 'Good'};
      final expected = phrases('val_flashings', a);
      expect(expected, isNotEmpty);
      final out = phrases(roof, {
        ...a,
        'actv_roof_type': 'Pitched',
        'cb_main_building': 'true',
        'cb_natural': 'true',
        'cb_mineral_felt': 'true',
      });
      expect(out.sublist(out.length - expected.length), expected);
      expect(out.first, startsWith('Description: The pitched roof covering'));
    });
    test('an admin who renamed the flat roof condition words changes the flat sentence only', () {
      final raw = jsonDecode(bankRaw) as Map<String, dynamic>;
      final labelled = ValuationPhraseEngine.catalog(ValuationPhraseCatalog.fromJson(raw)).withLabelsFrom([
        InspectionSectionDefinition(
          key: 'k',
          title: 'k',
          description: '',
          nodes: [
            InspectionNodeDefinition(
              id: roof,
              title: 'Roof Covering',
              type: InspectionNodeType.screen,
              fields: [
                InspectionFieldDefinition(
                  id: 'actv_condition_flat',
                  label: 'Condition',
                  type: InspectionFieldType.dropdown,
                  options: const ['Good', 'Reasonable', 'Fair', 'Poor', 'Very poor'],
                  optionLabels: const {'Good': 'excellent'},
                ),
              ],
            ),
          ],
        ),
      ]);
      final out = labelled.buildPhrases(roof, {
        'actv_roof_type': 'Pitched',
        'actv_condition': 'Good',
        'cb_mineral_felt': 'true',
        'actv_condition_flat': 'Good',
      });
      expect(out.any((p) => p.contains('the roof covering appears in good condition')), isTrue, reason: 'the Pitched condition keeps its word');
      expect(out.any((p) => p.contains('the roof appears in excellent condition')), isTrue, reason: 'the flat condition shows the admin word');
    });
  });

  group('D6 answers saved on the earlier roof screens', () {
    Map<String, String> read(Map<String, Map<String, String>> saved, [Map<String, String> own = const {}]) =>
        mergeValuationAnswers(roof, own, saved);

    test('the Pitched or Mansard screen that held answers gives the roof type, and its fields', () {
      expect(read({pitched: {'cb_natural': 'true', 'actv_condition': 'Good'}}), {'cb_natural': 'true', 'actv_condition': 'Good', 'actv_roof_type': 'Pitched'});
      expect(read({mansard: {'cb_natural': 'true'}}), {'cb_natural': 'true', 'actv_roof_type': 'Mansard'});
      expect(read({pitched: {'actv_condition': 'Good'}, mansard: {'actv_condition': 'Poor', 'cb_concrete': 'true'}}),
          {'actv_condition': 'Good', 'actv_roof_type': 'Pitched'}, reason: 'the first screen with answers wins');
    });
    test('the Flat Roof fields come over, the ones that share an id with the Pitched ones under their new id', () {
      expect(
        read({flat: {'cb_mineral_felt': 'true', 'actv_condition': 'Fair', 'cb_other_78': 'true', 'etRoofMaterialOther': 'asphalt', 'cb_old_roof_covering': 'true'}}),
        {
          'cb_mineral_felt': 'true',
          'actv_condition_flat': 'Fair',
          'cb_other_78_flat': 'true',
          'etRoofMaterialOther_flat': 'asphalt',
          'cb_old_roof_covering_flat': 'true',
        },
      );
      final both = read({pitched: {'actv_condition': 'Good'}, flat: {'actv_condition': 'Poor', 'cb_mineral_felt': 'true'}});
      expect(both, {'actv_condition': 'Good', 'actv_roof_type': 'Pitched', 'actv_condition_flat': 'Poor', 'cb_mineral_felt': 'true'});
    });
    test('a survey with a pitched and a flat roof prints both, as the two screens did', () {
      final saved = {
        pitched: {'cb_main_building': 'true', 'cb_natural': 'true', 'actv_condition': 'Good'},
        flat: {'cb_mineral_felt': 'true', 'actv_condition': 'Poor'},
      };
      final before = [...phrases(pitched, saved[pitched]!), ...phrases(flat, saved[flat]!)];
      expect(phrases(roof, read(saved)), before);
    });
    test('Flashings come over as they are; once Roof Covering has answers of its own the roof screens give nothing but the subs', () {
      expect(read({'val_flashings': {'cb_lead_fl': 'true'}}), {'cb_lead_fl': 'true'});
      expect(read({pitched: {'actv_condition': 'Good'}, 'val_flashings': {'cb_lead_fl': 'true'}}, {'cb_natural': 'true'}),
          {'cb_natural': 'true', 'cb_lead_fl': 'true'});
    });
  });

  group('D6 a survey saved on the earlier tree (database)', () {
    const survey = 's1';

    Future<(AppDatabase, ValuationRepository)> open() async {
      final db = AppDatabase.forTesting(NativeDatabase.memory());
      addTearDown(db.close);
      final repo = ValuationRepository(db);
      expect(await repo.ensureSurveyInitialized(survey), isTrue);
      await (db.delete(db.inspectionV2Screens)..where((t) => t.surveyId.equals(survey) & t.screenId.equals(roof))).go();
      return (db, repo);
    }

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

    test('answers saved on the Mansard, Flat Roof and Flashings screens show on Roof Covering and print', () async {
      final (_, repo) = await open();
      await repo.saveScreenAnswers(surveyId: survey, screenId: mansard, answers: {'cb_main_building': 'true', 'cb_natural': 'true', 'actv_condition': 'Good'});
      await repo.saveScreenAnswers(surveyId: survey, screenId: flat, answers: {'cb_mineral_felt': 'true', 'actv_condition': 'Poor'});
      await repo.saveScreenAnswers(surveyId: survey, screenId: 'val_flashings', answers: {'cb_lead_fl': 'true'});
      final shown = await repo.getScreenAnswersMap(survey, roof);
      expect(shown, {
        'cb_main_building': 'true', 'cb_natural': 'true', 'actv_condition': 'Good', 'actv_roof_type': 'Mansard',
        'cb_mineral_felt': 'true', 'actv_condition_flat': 'Poor', 'cb_lead_fl': 'true',
      });
      expect((await repo.getAllAnswersForSurvey(survey))[roof], shown);
      final out = engine.buildPhrases(roof, shown);
      expect(out.first, startsWith('Description: The mansard roof covering to the main building'));
    });

    test('opening the survey on the new tree: Roof Covering is completed when the Pitched screen was, notes of all join', () async {
      final (db, repo) = await open();
      await addRow(db, pitched, note: 'pitched note', completed: true);
      await addRow(db, flat, note: 'flat note');
      expect(await repo.ensureSurveyInitialized(survey), isTrue);
      final row = await (db.select(db.inspectionV2Screens)..where((t) => t.surveyId.equals(survey) & t.screenId.equals(roof))).getSingle();
      expect(row.isCompleted, isTrue);
      expect(row.userNote, 'pitched note\n\nflat note');
    });
  });
}
