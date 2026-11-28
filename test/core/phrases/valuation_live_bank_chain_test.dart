// The client's complaint on the REAL sync chain, against a running backend (the web build cannot show this: its phrase cache
// needs dart:io files): an admin publishes the Valuation bank with a sentence cleared -> a phone's own providers
// (PhraseBankSync -> cache -> valuationPhraseCatalogProvider -> engine) print the Kitchen "Good" paragraph without it.
// Skipped unless PHRASE_E2E_URL (e.g. http://localhost:3099/api/v1) and PHRASE_E2E_ADMIN_TOKEN are set.
import 'dart:convert';
import 'dart:io';

import 'package:dio/dio.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path_provider_platform_interface/path_provider_platform_interface.dart';
import 'package:survey_scriber/core/network/api_client.dart';
import 'package:survey_scriber/core/phrases/phrase_bank_sync.dart';
import 'package:survey_scriber/features/property_inspection/domain/models/inspection_models.dart';
import 'package:survey_scriber/features/property_valuation/presentation/providers/valuation_providers.dart';

/// The API allows 3 requests a second per address, so the test spaces its calls.
class _Spacer extends QueuedInterceptor {
  @override
  void onRequest(RequestOptions options, RequestInterceptorHandler handler) {
    Future<void>.delayed(const Duration(milliseconds: 500)).then((_) => handler.next(options));
  }
}

class _Paths extends PathProviderPlatform {
  _Paths(this.docs);
  final String docs;
  @override
  Future<String?> getApplicationDocumentsPath() async => docs;
  @override
  Future<String?> getTemporaryPath() async => docs;
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();
  HttpOverrides.global = null; // the test binding fakes every request with a 400; this test talks to a real backend
  final url = Platform.environment['PHRASE_E2E_URL'];
  final token = Platform.environment['PHRASE_E2E_ADMIN_TOKEN'];
  final skip = (url == null || token == null) ? 'set PHRASE_E2E_URL and PHRASE_E2E_ADMIN_TOKEN to run' : null;

  const noRepair = 'No immediate repair work is considered necessary at this stage.';
  const maint = 'Ongoing routine maintenance should be undertaken to preserve the current condition and prevent deterioration.';
  const first = 'The kitchen is considered good, commensurate with the age and type of construction.';

  PhraseBankSync make(Directory dir, {String? bearer}) {
    final dio = Dio(BaseOptions(baseUrl: url!, headers: {if (bearer != null) 'Authorization': 'Bearer $bearer'}))..interceptors.add(_Spacer());
    return PhraseBankSync(apiClient: ApiClient(dio), docsDir: () async => dir);
  }

  test('portal edit -> server -> the phone prints the new wording; a bank missing newer keys is filled from the app', () async {
    final tmp = await Directory.systemTemp.createTemp('val_chain_');
    addTearDown(() async {
      try {
        await tmp.delete(recursive: true);
      } on FileSystemException {/* the survey database may still hold its file */}
    });
    PathProviderPlatform.instance = _Paths(tmp.path);
    final admin = make(await Directory('${tmp.path}/admin').create(), bearer: token);
    final phoneDir = await Directory('${tmp.path}/phone').create();
    final bank = jsonDecode(await File('assets/property_valuation/phrase_texts.json').readAsString()) as Map<String, dynamic>;
    Map<String, dynamic> copy() => jsonDecode(jsonEncode(bank)) as Map<String, dynamic>;

    final container = ProviderContainer(overrides: [
      phraseBankSyncProvider.overrideWithValue(make(phoneDir)),
      // The survey database is not part of this check; the dropdown words are the stored values.
      valuationSectionsProvider.overrideWith((ref) async => <InspectionSectionDefinition>[]),
    ]);
    addTearDown(container.dispose);

    Future<List<String>> kitchenGood() async {
      container.invalidate(valuationPhraseCatalogProvider); // what the app does when it comes back to the front
      await container.read(valuationPhraseCatalogProvider.future);
      return container.read(valuationPhraseEngineProvider).buildPhrases('val_kitchen', {'actv_condition_kitchen': 'Good'});
    }

    Future<List<String>> waitFor(bool Function(List<String>) done) async {
      for (var i = 0; i < 25; i++) {
        final p = await kitchenGood();
        if (done(p)) return p;
        await Future<void>.delayed(const Duration(milliseconds: 900));
      }
      return kitchenGood();
    }

    // 1. everything published: the three sentences
    await admin.publish(PhraseBank.valuation, copy());
    var p = await waitFor((p) => p.join(' ').contains(noRepair));
    expect(p, ['$first $noRepair $maint']);

    // 2. the portal clears sentence 2
    final cleared = copy();
    ((cleared['templates'] as Map)['VB.condition.GOOD_2'] as Map)['text'] = '';
    await admin.publish(PhraseBank.valuation, cleared);
    p = await waitFor((p) => !p.join(' ').contains(noRepair));
    expect(p, ['$first $maint'], reason: 'the cleared sentence is gone from what the phone prints, one space between the others');

    // 3. whitespace-only counts the same
    final spaces = copy();
    ((spaces['templates'] as Map)['VB.condition.GOOD_2'] as Map)['text'] = '  \n ';
    await admin.publish(PhraseBank.valuation, spaces);
    p = await waitFor((p) => !p.join(' ').contains(noRepair) && p.isNotEmpty);
    expect(p, ['$first $maint']);

    // 4. the portal edits sentence 3 instead
    final edited = copy();
    ((edited['templates'] as Map)['VB.condition.GOOD_3'] as Map)['text'] = 'Keep it maintained.';
    await admin.publish(PhraseBank.valuation, edited);
    p = await waitFor((p) => p.join(' ').contains('Keep it maintained.'));
    expect(p, ['$first $noRepair Keep it maintained.']);

    // 5. a bank published before the app got a key (the key is missing from it): the app's own wording fills it
    final older = copy();
    (older['templates'] as Map).remove('VB.condition.GOOD_2');
    await admin.publish(PhraseBank.valuation, older);
    p = await waitFor((p) => p.join(' ').contains(maint) && !p.join(' ').contains('Keep it maintained.'));
    expect(p, ['$first $noRepair $maint'], reason: 'a missing key is filled from the app, never printed as nothing');

    // 6. back to the full bank
    await admin.publish(PhraseBank.valuation, copy());
    p = await waitFor((p) => p.join(' ').contains(noRepair));
    expect(p, ['$first $noRepair $maint']);
  }, skip: skip, timeout: const Timeout(Duration(minutes: 4)));
}
