// Client edit list, 23 Nov 2026: Valuation Weather had the Inspection list. 1 Dec 2026: the client's own list replaces it
// (dry / wet / overcast / cloudy / windy / snowing / other); the Inspection list is still what the Inspection form has.
import 'dart:convert';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:survey_scriber/features/property_inspection/domain/legacy_answer_migration.dart';
import 'package:survey_scriber/features/property_valuation/data/valuation_repository.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_catalog.dart';
import 'package:survey_scriber/features/property_valuation/domain/valuation_phrase_engine.dart';

void main() {
  final engine = ValuationPhraseEngine();

  Map<String, dynamic>? findNode(dynamic n, String id) {
    if (n is Map<String, dynamic>) {
      if (n['id'] == id) return n;
      for (final v in n.values) {
        final r = findNode(v, id);
        if (r != null) return r;
      }
    } else if (n is List) {
      for (final v in n) {
        final r = findNode(v, id);
        if (r != null) return r;
      }
    }
    return null;
  }

  final valuation = jsonDecode(File('assets/property_valuation/valuation_tree.json').readAsStringSync());
  final inspection = jsonDecode(File('assets/property_inspection/inspection_tree.json').readAsStringSync());
  final inspectionWeather = [
    for (final f in findNode(inspection, 'activity_property_weather')!['fields'] as List)
      if ((f as Map)['id'] == 'android_material_design_spinner') ...(f['options'] as List).cast<String>(),
  ];

  const clientWeather = ['Dry', 'Wet', 'Overcast', 'Cloudy', 'Windy', 'Snowing'];

  group('3 Valuation Weather: the client list (1 Dec 2026)', () {
    test('the options are the client list plus Other; the Inspection list is unchanged', () {
      final f = findNode(valuation, 'actv_weather')!;
      expect(inspectionWeather, ['Dry', 'Wet', 'Overcast', 'Sunny', 'Cold', 'Windy', 'Rainy', 'Snowing']);
      expect((f['options'] as List).cast<String>(), [...clientWeather, 'Other']);
    });
    test('every option prints in the weather sentence', () {
      for (final w in clientWeather) {
        final out = engine.buildPhrases('general_details', {'actv_weather': w}).join(' ');
        expect(out, contains('Weather: At the time of my inspection, the weather was ${w.toLowerCase()}.'), reason: w);
      }
    });
    test('an older valuation that chose Snow now reads Snowing', () {
      final m = migrateLegacyAnswers('general_details', {'actv_weather': 'Snow'});
      expect(m['actv_weather'], 'Snowing');
      expect(engine.buildPhrases('general_details', m).join(' '), contains('the weather was snowing.'));
      expect(migrateLegacyAnswers('general_details', {'actv_weather': 'Dry'})['actv_weather'], 'Dry');
    });
    test('every weather sentence is an approved template in the valuation phrase bank', () {
      final catalog = ValuationPhraseCatalog.fromRawJson(File('assets/property_valuation/phrase_texts.json').readAsStringSync());
      for (final w in clientWeather) {
        final sentence = engine.buildPhrases('general_details', {'actv_weather': w}).single;
        expect(catalog.matchTemplateId(sentence), isNotNull, reason: w);
      }
    });
    test('the bundled valuation tree version moved on so phones take the new list', () {
      expect(ValuationRepository.bundledVersion, 13);
    });
  });
}
