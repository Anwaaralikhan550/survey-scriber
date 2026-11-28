import 'dart:async';
import 'dart:io';

import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';

/// Every test starts with the Valuation bank that ships with the app already read, as the app does at start-up, so a
/// `ValuationPhraseEngine()` built without a bank still has its wording.
Future<void> testExecutable(FutureOr<void> Function() testMain) async {
  final file = File('assets/property_valuation/phrase_texts.json');
  if (file.existsSync()) {
    ValuationPhraseCatalog.bundledCache = ValuationPhraseCatalog.fromRawJson(file.readAsStringSync());
  }
  await testMain();
}
