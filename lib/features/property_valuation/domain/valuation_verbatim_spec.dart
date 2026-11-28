import 'valuation_verbatim.dart';

/// Every valuation sentence that comes from the bank, by rule id. The engine asks for a rule by id at the point where
/// the sentence belongs, so the order of a screen and the handling of older answers stay in the engine.
const Map<String, ValuationRule> kValuationRules = <String, ValuationRule>{};
