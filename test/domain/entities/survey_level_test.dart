// Level 3 is an inspection survey with report level 3: the type checks stay as they are, the backend sees LEVEL_3.
import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/shared/domain/entities/survey.dart';

Survey _survey(SurveyType type, [SurveyLevel level = SurveyLevel.level2]) => Survey(
      id: 'x',
      title: 'T',
      type: type,
      level: level,
      status: SurveyStatus.draft,
      createdAt: DateTime(2026, 12, 18),
    );

void main() {
  group('SurveyLevel', () {
    test('only LEVEL_3 is level 3; anything else, including nothing, is level 2', () {
      expect(SurveyLevel.fromBackendString('LEVEL_3'), SurveyLevel.level3);
      expect(SurveyLevel.fromBackendString('level_3'), SurveyLevel.level3);
      for (final v in ['LEVEL_2', 'INSPECTION', 'VALUATION', 'SNAGGING', 'OTHER', '', null]) {
        expect(SurveyLevel.fromBackendString(v), SurveyLevel.level2, reason: '$v');
      }
    });

    test('backend value round trips', () {
      for (final l in SurveyLevel.values) {
        expect(SurveyLevel.fromBackendString(l.backendValue), l);
      }
      expect(SurveyLevel.level3.backendValue, 'LEVEL_3');
      expect(SurveyLevel.level2.backendValue, 'LEVEL_2');
    });
  });

  group('Survey level', () {
    test('a Level 2 inspection goes to the backend as before', () {
      final s = _survey(SurveyType.inspection);
      expect(s.isLevel3, isFalse);
      expect(s.backendType, 'INSPECTION');
    });

    test('a Level 3 inspection goes to the backend as LEVEL_3 and is still an inspection here', () {
      final s = _survey(SurveyType.inspection, SurveyLevel.level3);
      expect(s.isLevel3, isTrue);
      expect(s.backendType, 'LEVEL_3');
      expect(s.type, SurveyType.inspection);
      expect(s.type.isInspection, isTrue);
    });

    test('the level means nothing for a valuation, a re-inspection or other', () {
      expect(_survey(SurveyType.valuation, SurveyLevel.level3).isLevel3, isFalse);
      expect(_survey(SurveyType.valuation, SurveyLevel.level3).backendType, 'VALUATION');
      expect(_survey(SurveyType.reinspection, SurveyLevel.level3).backendType, 'REINSPECTION');
      expect(_survey(SurveyType.other, SurveyLevel.level3).backendType, 'OTHER');
    });

    test('the backend LEVEL_3 still reads as an inspection type', () {
      expect(SurveyType.fromBackendString('LEVEL_3'), SurveyType.inspection);
      expect(SurveyType.fromBackendString('LEVEL_2'), SurveyType.inspection);
    });

    test('copyWith keeps and changes the level; equality sees it', () {
      final l2 = _survey(SurveyType.inspection);
      final l3 = l2.copyWith(level: SurveyLevel.level3);
      expect(l2.copyWith(title: 'U').level, SurveyLevel.level2);
      expect(l3.level, SurveyLevel.level3);
      expect(l2 == l3, isFalse);
      expect(l3.copyWith(title: 'U').level, SurveyLevel.level3);
    });
  });
}
