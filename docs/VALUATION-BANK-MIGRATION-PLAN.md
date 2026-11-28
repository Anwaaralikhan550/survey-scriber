# [CURRENT TASK, 28 Nov 2026] SurveyScriber: Valuation ko Inspection jaisa bank-driven banana + client ke issues fix

## Context
Client ne 3 shikayat ki (28 Nov):
1. Valuation mein har option ka alag poora jumla hai; wo chahta hai ek jumla jisme ticked options token ki tarah bharein (Inspection jaisa), taake edit aasaan ho.
2. Jo jumle lagoo nahi hote wo usne cancel kiye, build mein ab bhi aate hain.
3. Remote edit link generator build mein kahan hai.

Verified facts (code + live server):
- Valuation jumle `valuation_phrase_engine.dart` (2350 lines) mein hard-coded hain. Bank `assets/property_valuation/phrase_texts.json` (773 templates, sirf 31 mein `{TOKEN}`) sirf audit/label ke liye hai; portal se edit karne par report nahi badalti (`_cleanupPhrases` :836, `matchTemplateId`).
- Har Condition line mein 3 canned jumle hamesha (`_conditionPhrase` :958-1004, ~30 screens); Limitations ka standard paragraph hamesha; ~15 fixed boilerplate tails. Yahi "lagoo nahi hone wale jumle" lagte hain.
- Live server par koi valuation report ya client edit nahi (sirf meri test L2 report). Hath se kaate hue jumle APK mein kabhi nahi bachte (report jawabon se dobara banti hai).
- Edit link: survey overview options (⋮) > "Edit on a computer" > Generate link (`survey_overview_page.dart:476`); client ko naam nahi mila.
- Inspection framework reusable: `VerbatimToken`/`VerbatimRule`, `_verbatimTokenItems`, `_joinWithPrefixes`, `OptionLabels`, `fillMissingPhrasesRaw`, phrase sync `PhraseBank.valuation` ('valuation_phrases'), backend `POST /admin/config/phrase-bank/upload`, portal valuation tab. Valuation tree 47 screens/539 fields, same answer storage.

User ke faislay: (a) Condition ke 3 jumle bank mein alag keys (wording wohi, portal se edit/hatana); (b) wording = mojooda valuation (client ke 13/17/23 Nov typed jumle) token ke saath; inspection se import client khud portal se karega.

## Rules (lock)
1. Koi step skip nahi, koi weaker check nahi. Step DONE tab jab tests pass + proof dekha.
2. Wording sirf mojooda valuation wording; kuch invent nahi. Jo badalta hai (jaise cancel-able jumle) wo bank key + portal se control, text wohi.
3. Pehle baseline golden (M0), migration ke baad output byte-identical (sirf wo farq jo deliberately likhe hon).
4. Push / APK / live bank publish / server deploy sirf user se poochh kar.
5. Progress file `docs/VALUATION-BANK-MIGRATION-PROGRESS.md` + memory entry plan approve hote hi (pehla kaam); har step ke baad table update, phir commit (trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`).
6. Old surveys: purane jawab purani wording par print (legacy code alag file mein, tests ke saath).

## Design
- **Bank shape same** `{meta,templates:{KEY:{screenId,text,allowedTokens}}}` (backend/portal/old APK compatible). Naye stable keys: `VB.<screenId>.<SUB>` (jaise `VB.val_roof_space.LIMITED`), tokens `{LIST}`, `{COMPONENT}`, `{IS_ARE}`, `{OTHER}` etc.
- **Engine:** naya `lib/features/property_valuation/domain/valuation_verbatim_spec.dart` = `kValuationRules` (reuse `VerbatimToken`) + interpreter; token logic `_verbatimTokenItems` / `_joinWithPrefixes` / `_toWords` shared helper mein nikalna (inspection ka behaviour byte-identical, tests guard). `ValuationPhraseEngine.buildPhrases` pehle rules chalaye; `_buildPhrasesLegacy` + legacy id maps `valuation_legacy_phrases.dart` mein, sirf purane ticks par.
- **Missing/empty key = jumla print nahi** (Inspection jaisa) => client portal mein text khali kar ke jumla cancel kar sakta hai. Bundled keys sirf *missing* keys bharti hain (`fillMissingPhrasesRaw`), empty published text ko respect karna hai (check + test); backend `validatePhraseBank` abhi valuation mein non-empty text maangta hai: khali text allow karna (sirf valuation, test ke saath).
- **Condition:** `_conditionPhrase` ke 7 wordings = bank keys (good, reasonable, poor/unsatisfactory, fair, very poor, legacy 1/2/3), har rating ke 3 jumle alag keys (S1 considered..., S2 No immediate repair..., S3 Ongoing routine maintenance...), singular/plural `{IS_ARE}` + `{COMPONENT}`.
- **Old bank entries (VAL_DRAFT_*):** retired mark (`retired:true`), portal mein hidden; delete nahi (backend guard: >50% entries ghatne par upload refuse). Audit "UNAPPROVED" ka matlab badal ke "har emit hua jumla ek bank key se aaya" (provenance = key id).
- **Compatibility:** purane APK hard-coded engine chalate hain, naye keys ignore (safe). Naya engine publish ki hui bank se key nahi mile to bundled se bharta hai. Tree/`bundledVersion` sirf tab bump jab tree badle.

## Steps (tarteeb lock)
**M0 Tayyari + baseline.** Progress md + memory + plan copy repo mein. Golden dump: har valuation screen x har option/tick combination ka engine output (audit permutation harness se) `tmp/valuation-bank-migration/baseline.json` + ek poora valuation report PDF/Word PNG (sab sections filled). Existing valuation tests green (baseline). Done when: baseline files + green run.
**M1 Framework.** Shared token helper nikalna (inspection tests unchanged green), `ValuationRule` + interpreter, key scheme, catalog `retired`/empty handling, empty-bank test (naye path par engine khali bank se kuch print na kare). Done when: interpreter unit tests (token join, article, other text, optional token, empty text skip, missing key skip).
**M2 Condition blocks (c).** 30 screens ka `_addConditionNotes` rules/bank se; 7 wordings x 3 jumle alag keys. Done when: golden condition output identical, singular/plural tests, har rating x har screen test.
**M3 Boilerplate (d) + numeric (e).** ~15 fixed tails, Limitations standard paragraph, price/reinstatement sentences (`formatPriceBracketed`/`_formatMoney` code mein, sentence bank mein). Done when: golden identical, bank text khali kar do => jumla gayab (test).
**M4 List sentences (a) section-wise** (~35 patterns, 4 commits): general_details+accommodation; outside (roofs, flashings, rainwater, chimney, walls, joinery, floor, dpc, decorations, garage, outbuildings, site, drainage); inside+services (roof space... smoke detectors, gas, oil/lpg, water, heating, electric); restrictions+sv_* +valuation. Tick-id->word maps tree/bank mein (`options` of token). Done when: har section golden identical + naye exact-text tests + empty-bank test.
**M5 Per-option canned (b)** (~30 blocks: sub_floor_vents, damp, gas, water, building movement, wall tie, smoke detectors, chimney breasts, site, drainage...): ek jumla/block key + token ya dropdown-keyed key. Done when: golden identical, har option test.
**M6 Legacy.** Legacy answers (spots :65-72, :378-411, :431, :459-469, :1170-1286, :1597-2137) alag file, purane jawabon ke saved samples ka test (purani wording identical). Dead code `_internalFittings` hatana. Done when: legacy test set green.
**M7 Portal + backend.** Valuation tab keys group by screen, token help, empty = "jumla band", retired hidden; backend khali text allow + test; `tool/phrase_portal/test.js` pins update; README ka count sahi. Done when: portal tests + backend unit/e2e green, edit -> report mein badlav (test).
**M8 Gates.** Valuation ka generated rule test (T3/T5 jaisa: har option bank jumla emit, Other typed text, no `{TOKEN}` leak), no-hardcoded-sentence guard, permutation audit ka naya UNAPPROVED, client-edit tests (13/17/23 Nov) sab green. Done when: poora flutter suite + portal + backend suites green.
**M9 Client issues ka seedha hal.**
 - Issue 1 (ek jumla option token): M2-M5 se; bank ka MATCH table (purana per-option jumla -> naya token jumla) `tmp/valuation-bank-migration/MATCH.md`.
 - Issue 2 (cancel kiye jumle): portal se khali/edit => report; ek test jo kisi jumle ko khali kar ke poora report banata hai aur jumla nahi aata.
 - Issue 3 (edit link): survey overview aur Reports list mein "Edit on a computer" ke saath wazeh subtitle "Remote editor link"; Reports page par bhi shortcut; widget test + web screenshot; client ko likhit path.
**M10 End-to-end proof.**
 - Local: web harness (docker pg :15432, backend :3099, web build :4610, Playwright) — valuation survey shuru se aakhir, screenshots har badli screen; real PDF + Word render (PyMuPDF/Word COM) saare sections, har PNG dekhna; golden diff = zero (ya likhe hue farq).
 - Editor round trip: valuation report phone se upload -> browser mein jumla delete -> save -> app Synchronise -> export mein jumla nahi (harness `tmp/desktop-editing`).
 - Live (user ki ijazat): valuation bank server par publish (script `pub_bank.js` jaisa, version bump + audit log), live bank se report test (`live_bank_report_test.dart` tareeqa), portal deploy, editor update; APK v18 (release, arm64) + andar ka content check.
 - Client ke liye summary (Roman Urdu draft + English) aur MATCH table.

## Critical files
`lib/features/property_valuation/domain/valuation_phrase_engine.dart`, `valuation_phrase_catalog.dart`, new `valuation_verbatim_spec.dart` + `valuation_legacy_phrases.dart`, `lib/features/property_inspection/domain/inspection_verbatim_spec.dart` (shared helpers), `assets/property_valuation/phrase_texts.json`, `valuation_tree.json` (sirf agar options move), `lib/features/property_valuation/presentation/providers/valuation_providers.dart`, `lib/core/phrases/phrase_bank_fill.dart`, `lib/features/report_export/data/services/report_builder.dart` (:2829), `test/phrase_audit/phrase_permutation_audit_test.dart` + `valuation_phrase_catalog_generator.dart`, `test/features/property_valuation/**`, `backend/src/modules/config/config.service.ts` (:1609-1760 validate), `tool/phrase_portal/{public/bank-logic.js,app.js,test.js}`, `lib/features/survey_overview/presentation/pages/survey_overview_page.dart` (:476), `lib/features/reports/presentation/pages/reports_page.dart`.

## Verification (summary)
Golden byte-identical (M0 vs har step), `flutter test` valuation + report_export + property_inspection (helper refactor) + phrase_audit + tool, `node --test tool/phrase_portal/test.js`, backend unit + e2e config/phrase-bank + report-editing, `dart analyze` koi naya error nahi, web harness screenshots, real PDF+Word PNGs, editor round trip, live bank fetch + report, APK content check.

## Risks / client se poochna
- Fair/very poor condition wording placeholder hai (`:983-984`): client se confirm.
- Mere banaye 6 jumle (MATCH.md 17 Nov: Dated, extension year, flat/other roof, Limitations, reinstatement format) client se confirm baqi.
- Client ki marked copy ("cancelled sentences") mile to wo jumle exact pakadna; abhi andaza condition/boilerplate hai.
- Valuation ke liye koi PDF reference nahi => inspection jaisa ledger gate nahi ban sakta; uski jagah golden + generated tests.
