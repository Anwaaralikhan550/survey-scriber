// A phone on schema 22 updates to 23: every survey keeps everything and is a Level 2 survey; a Level 3 survey saves and reloads.
import 'dart:io';

import 'package:drift/native.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/core/database/app_database.dart' hide Survey;
import 'package:survey_scriber/core/database/daos/surveys_dao.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

void main() {
  late Directory dir;
  late File file;

  setUp(() {
    dir = Directory.systemTemp.createTempSync('drift_23_');
    file = File('${dir.path}/app.db');
  });

  tearDown(() => dir.deleteSync(recursive: true));

  Future<void> makeSchema22WithOneSurvey() async {
    final db = AppDatabase.forTesting(NativeDatabase(file));
    await SurveysDao(db).upsertSurvey(Survey(
      id: 's1',
      title: 'Inspection - OLD',
      type: SurveyType.inspection,
      status: SurveyStatus.inProgress,
      createdAt: DateTime(2026, 1, 2),
      jobRef: 'OLD',
      clientName: 'Ann',
      address: '1 High St',
      progress: 0.5,
      totalSections: 10,
      completedSections: 5,
      inspectionDate: DateTime(2026, 12, 1),
    ));
    await db.customStatement('ALTER TABLE surveys DROP COLUMN level');
    await db.customStatement('PRAGMA user_version = 22');
    await db.close();
  }

  test('an old survey comes through whole, as a Level 2 survey', () async {
    await makeSchema22WithOneSurvey();

    final db = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(db.close);
    final survey = await SurveysDao(db).getSurveyById('s1');

    expect(survey, isNotNull);
    expect(survey!.title, 'Inspection - OLD');
    expect(survey.type, SurveyType.inspection);
    expect(survey.level, SurveyLevel.level2);
    expect(survey.isLevel3, isFalse);
    expect(survey.backendType, 'INSPECTION');
    expect(survey.status, SurveyStatus.inProgress);
    expect(survey.jobRef, 'OLD');
    expect(survey.clientName, 'Ann');
    expect(survey.address, '1 High St');
    expect(survey.progress, 0.5);
    expect(survey.totalSections, 10);
    expect(survey.completedSections, 5);
    expect(survey.createdAt, DateTime(2026, 1, 2));
    expect(survey.inspectionDate, DateTime(2026, 12, 1));
  });

  test('a Level 3 survey saves, reloads and keeps its level through an update', () async {
    await makeSchema22WithOneSurvey();

    final db = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(db.close);
    final dao = SurveysDao(db);
    await dao.upsertSurvey(Survey(
      id: 's3',
      title: 'Building Survey - 3',
      type: SurveyType.inspection,
      level: SurveyLevel.level3,
      status: SurveyStatus.draft,
      createdAt: DateTime(2026, 12, 18),
    ));

    final loaded = await dao.getSurveyById('s3');
    expect(loaded!.level, SurveyLevel.level3);
    expect(loaded.isLevel3, isTrue);
    expect(loaded.backendType, 'LEVEL_3');

    await dao.upsertSurvey(loaded.copyWith(title: 'Building Survey - renamed'));
    final again = await dao.getSurveyById('s3');
    expect(again!.title, 'Building Survey - renamed');
    expect(again.level, SurveyLevel.level3);

    expect((await dao.getSurveyById('s1'))!.level, SurveyLevel.level2);
    final version = await db.customSelect('PRAGMA user_version').getSingle();
    expect(version.read<int>('user_version'), db.schemaVersion);
  });

  test('a database that already has the column opens without trouble', () async {
    final first = AppDatabase.forTesting(NativeDatabase(file));
    await SurveysDao(first).upsertSurvey(Survey(
      id: 's3',
      title: 'New',
      type: SurveyType.inspection,
      level: SurveyLevel.level3,
      status: SurveyStatus.draft,
      createdAt: DateTime(2026, 12, 18),
    ));
    await first.close();

    final second = AppDatabase.forTesting(NativeDatabase(file));
    addTearDown(second.close);
    expect((await SurveysDao(second).getSurveyById('s3'))!.level, SurveyLevel.level3);
  });
}
