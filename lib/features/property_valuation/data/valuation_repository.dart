import '../../../core/database/base_survey_repository.dart';
import '../../../core/survey_tree/tree_sync.dart';
import '../domain/valuation_merged_screens.dart';

class ValuationRepository extends BaseSurveyRepository {
  ValuationRepository(super.db, {TreeSync? treeSync})
      : super(
          treeAsset: 'assets/property_valuation/valuation_tree.json',
          idPrefix: 'val_',
          treeSync: treeSync,
          treeType: 'valuation_v2',
          bundledTreeVersion: bundledVersion,
        );

  @override
  Map<String, List<String>> get mergedScreens => kValuationMergedScreens;

  @override
  Map<String, String> mergeAbsorbedAnswers(
    String screenId,
    Map<String, String> own,
    Map<String, Map<String, String>> absorbed,
  ) =>
      mergeValuationAnswers(screenId, own, absorbed);

  /// Bump this when the bundled JSON changes (see InspectionRepository).
  static const int bundledVersion = 13;
}
