import 'valuation_verbatim.dart';

const List<ValuationToken> _conditionTokens = [
  ValuationToken('{SUBJECT}', computed: true),
  ValuationToken('{IS_ARE}', computed: true),
  ValuationToken('{HAS_HAVE}', computed: true),
];
const List<ValuationToken> _conditionTokensWithRating = [
  ..._conditionTokens,
  ValuationToken('{RATING}', computed: true),
];

/// Every valuation sentence that comes from the bank, by rule id. The engine asks for a rule by id at the point where
/// the sentence belongs, so the order of a screen and the handling of older answers stay in the engine.
const Map<String, ValuationRule> kValuationRules = <String, ValuationRule>{
  // Condition wording: one key per sentence, so the portal can edit or switch off any one of them.
  'cond_good_1': ValuationRule('cond_good_1', 'condition', 'GOOD_1', _conditionTokens),
  'cond_good_2': ValuationRule('cond_good_2', 'condition', 'GOOD_2', _conditionTokens),
  'cond_good_3': ValuationRule('cond_good_3', 'condition', 'GOOD_3', _conditionTokens),
  'cond_satisfactory_1': ValuationRule('cond_satisfactory_1', 'condition', 'SATISFACTORY_1', _conditionTokens),
  'cond_satisfactory_2': ValuationRule('cond_satisfactory_2', 'condition', 'SATISFACTORY_2', _conditionTokens),
  'cond_satisfactory_3': ValuationRule('cond_satisfactory_3', 'condition', 'SATISFACTORY_3', _conditionTokens),
  'cond_reasonable_1': ValuationRule('cond_reasonable_1', 'condition', 'REASONABLE_1', _conditionTokens),
  'cond_reasonable_2': ValuationRule('cond_reasonable_2', 'condition', 'REASONABLE_2', _conditionTokens),
  'cond_reasonable_3': ValuationRule('cond_reasonable_3', 'condition', 'REASONABLE_3', _conditionTokens),
  'cond_poor_1': ValuationRule('cond_poor_1', 'condition', 'POOR_1', _conditionTokens),
  'cond_poor_2': ValuationRule('cond_poor_2', 'condition', 'POOR_2', _conditionTokens),
  'cond_fair_1': ValuationRule('cond_fair_1', 'condition', 'FAIR_1', _conditionTokens),
  'cond_very_poor_1': ValuationRule('cond_very_poor_1', 'condition', 'VERY_POOR_1', _conditionTokens),
  'cond_rating1_1': ValuationRule('cond_rating1_1', 'condition', 'RATING1_1', _conditionTokens),
  'cond_rating1_2': ValuationRule('cond_rating1_2', 'condition', 'RATING1_2', _conditionTokens),
  'cond_rating1_3': ValuationRule('cond_rating1_3', 'condition', 'RATING1_3', _conditionTokens),
  'cond_rating2_1': ValuationRule('cond_rating2_1', 'condition', 'RATING2_1', _conditionTokens),
  'cond_rating2_2': ValuationRule('cond_rating2_2', 'condition', 'RATING2_2', _conditionTokens),
  'cond_rating2_3': ValuationRule('cond_rating2_3', 'condition', 'RATING2_3', _conditionTokens),
  'cond_rating3_1': ValuationRule('cond_rating3_1', 'condition', 'RATING3_1', _conditionTokens),
  'cond_rating3_2': ValuationRule('cond_rating3_2', 'condition', 'RATING3_2', _conditionTokens),
  'cond_rating3_3': ValuationRule('cond_rating3_3', 'condition', 'RATING3_3', _conditionTokens),
  'cond_other_1': ValuationRule('cond_other_1', 'condition', 'OTHER_1', _conditionTokensWithRating),
};
