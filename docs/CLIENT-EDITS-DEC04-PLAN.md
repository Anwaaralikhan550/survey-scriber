# Client answers 3 Dec 2026 + Valuation Edit Dec3 (11 points) - plan (locked 4 Dec 2026)

## Context
Client ne 8 sawalon ke jawab diye (screenshot) aur `Valuation Edit Dec3.docx` (11 points, 14 marked pictures) bheji. User ka hukum: sab ka plan, sab fix, client ke markup ke mutabiq same banana, deploy + live test + APK, koi minor ghalti nahi, koi step skip/shortcut nahi.
Sirf Valuation tree/bank badalta hai (Inspection app untouched). Repo `E:\survey-scriber`. Tree `assets/property_valuation/valuation_tree.json` (bundledVersion 10 -> 11), bank `assets/property_valuation/phrase_texts.json`, engine `lib/features/property_valuation/domain/valuation_phrase_engine.dart`.

User ke faislay (is session): Chimney Breasts / Bathroom / Timber Defects (Inside) / Smoke Detectors / Site-Boundaries = literal hatao (tree-only, engine+bank+purana data safe, client reply mein likhna). Wall Tie Corrosion = Main Walls ka sub. "(300 words)" = sirf naam/label mein, koi limit nahi.

## Client ki list -> kaam (R = request)
| R | Client ne kya manga | Kaam |
|---|---|---|
| Q1 | Baqi valuation fields "remove completely" | `valuation` screen: Estimated Value, label Valuation Figures, Open Market Value, Value of Share, Share %, After Works, Retention, Suitable Security hatao |
| Doc1/2 | "Purchase Information" -> "Valuation", "Purchase Price" -> "Valuation amount"; sirf Reinstatement rakho | label+field rename (ids same), Reinstatement label/value/Higher checkbox rahe |
| Q7 | Price bina pence: `£635,000 (Six Hundred and Thirty Five Thousand Pounds)` | purchase price sentence se `.00` hatao (reinstatement jaisa strip) |
| Doc3 | "Inspection notes" -> "Valuation Analysis and Comments (300 words)" | node title + field label rename, koi limit nahi |
| Doc3 pic | Outside Limitations: "health and safety considerations", "Binoculars / nothing opened up" cancel | 2 fields hatao (`e0l_health_and_safety_considerations`, `cb_e0_binoculars`); Inside Limitations untouched |
| Doc4/5 | Chimney Stacks Condition Chimney Stacks mein (do fields: Condition, No repair needed) | condition fields Chimney Stacks mein, alag screen khatam |
| Doc6 | Pitched/Mansard/Other = Roof Types, ek Roof Covering section, Flat Roof data | ek Roof Covering screen (neeche) |
| Q6+Doc7 | Main Walls ek section, subs; ek list jisme cavity bhi; ek dropdown theek | ek Main Walls screen (neeche) |
| Doc8 | Flashings -> Roof Covering sub; DPC + Sub Floor Vents -> Floor subs | merge |
| Doc9+Q2 | Garage, Outbuildings Outside se cancel (Accommodation mein hain) | tree se hatao |
| Doc10 | Wood Boring + Timber Decay -> Roof Structure subs | merge |
| Doc11 | Internal Decorations + Damp -> Walls and Partitions | merge |
| Pic14 | Chimney Breasts, Bathroom, Timber Defects, Smoke Detectors cancel; Pic12 Site/Boundaries cancel | tree se hatao (user faisla) |
| Pic11 | Wall Tie Corrosion Main Walls ki taraf | Main Walls ka sub (user faisla) |
| Q5 | Heating: "sealed boiler system", "electrical boiler" hatao | 2 checkbox fields hatao (engine ke legacy ids rahen, purane surveys print karte rahen) |
| Q8 | "Meter" | Gas `actv_condition` par `optionLabels` {"Metre":"Meter","Metre not found":"Meter not found"}; stored value "Metre" nahi badalta (conditionalOn/rules/saved surveys safe). "Meter not found" ka label client ne nahi likha, same shabd, reply mein batana |
| Q3/Q4 | Other sirf jumla poora kare / weekly tally alag rahe | koi change; test pin (Q3 `valuation_other_text_test` pehle se) |
| Doc1 pic | "Where is the computer icon for remote edit link?" | Export-success dialog mein "Edit on a computer" button + client ko sahi raasta |

## Design (core)
1. **True merge, ek node = ek screen.** Merge hone wale screens ke fields primary node mein jaate hain, har purani screen ek `label` field (sub heading) ke peeche. Field ids NAHI badalte (collision audit script: sirf Roof pitched vs flat mein 5 ids takrate: `label_rc_material`, `cb_other_78`, `etRoofMaterialOther`, `actv_condition`, `cb_old_roof_covering` -> flat wale `_flat` suffix, migration map ke saath). Walls (115 fields), Floor, Roof Structure, Walls&Partitions, Chimney: zero collision (verified).
   Primary ids: `activity_outside_property_main_walls_about_wall`, `outside_property_about_roof_layout`, `val_floor_ext`, `activity_inside_property_about_roof_structure`, `activity_inside_property_wap_walls`, `activity_outside_property_stacks`.
2. **Bank keys zero change** merges ke liye: engine ek `kValuationMergedScreens` table (primary -> [purani screen ids]) se chalata hai: har source screen ka maujooda rule set merged answers par (`verbatimPhrasesWithTexts(origScreen, mergedAnswers, textFor)` / legacy `val_*` branch), output sub-tarteeb mein jodta hai. Purane screen ids engine mein entry point rahte hain (golden, legacy fixtures, purani phones ka bank behaviour same). Naye keys sirf: Roof "Other" type (`VB.outside_property_about_roof_layout__other.*`, wording Pitched jaisi, Inspection `__other` rules VSPEC ~656-736 se; verify). Hataye gaye screens ke keys `retired:true` (text rakha, `textOf` retired ignore karta hai -> purane surveys print karte rahen).
3. **Saved surveys (read-time migration):** `legacy_answer_migration.dart` `movedAnswers` ko multi-source banana (ek fromScreen -> list). Primary ke apne rows ko tarjeeh; migration sirf wo keys bharti hai jinki primary mein row nahi (warna user ka cleared field wapas aa jaye). Walls: 4 purani screens se type inference (solid -> "Solid brick", cbrick -> "Cavity brick", stud -> "Timber frame", cblock -> hidden legacy option "Cavity blockwork" via `hiddenOptions`, wording "cavity blockwork" same). Roof: mansard -> type "Mansard"; flat ids -> `_flat`. Screen rows: `ensureSurveyInitialized` (`base_survey_repository.dart:95-177`) merge pe notes + isCompleted absorbed screens se primary mein carry (concatenate / all-completed).
4. **Main Walls dropdown** `actv_wall_type` = client ki 9: Solid brick, Solid masonry, Cavity brick, Cavity, Timber frame, Steel frame, Concrete, Precast concrete panels, Other (+ typed text `actv_wall_type_other_text`); hidden legacy "Cavity blockwork". Engine routing: Solid brick -> solid rules; Cavity brick -> cbrick; Timber frame -> stud; legacy Cavity blockwork -> cblock; baqi -> `__other` rules + `_wallTypeAnswers`. Type khali = type/condition jumle print nahi (constant `{WALL_TYPE}` token bina gate ke print hota hai, solid default NAHI). Precast regex (`ENG:104`) rahe. Subs: Cladding, EWS1, Damp, Movements, Nearby Tree, Wall Tie Corrosion (sirf fields ki ordering/labels, jumle same keys).
5. **Roof Covering** = [Roof type: Pitched / Mansard / Other(+text) dropdown `actv_roof_type`] + pitched fields + [Flat roof sub: flat data, apne ids] + [Flashings sub]. "Other" type typed text se `{RC_TYPE}` poora karta hai (client Q3 rule). Type khali = pitched-sentence print nahi; flat/flashings apne fields par print. Meri tashreeh: Pitched/Mansard/Other = type, Flat = alag data (ek property mein pitched + flat dono ho sakti hain, pehle jaisa) -> client reply mein "kaise samjha" likhna.
6. **Report:** ek merged box, title = primary title (Main Walls / Roof Covering / Floor / Roof Structure / Walls and Partitions / Chimney Stacks). `_condenseIfNeeded` (`report_builder.dart:1656`, `outside_property_main_walls*` aur stacks ko ek paragraph banata hai) merged Main Walls ko ek bada paragraph na bana de: har sub ka apna paragraph pehle jaisa (composer paragraphs list deta hai; real PDF dekh kar tay). `OptionLabels` (admin dropdown renames) merged id se source ids par re-key karna (warna rename ignore).
7. **Compat/old phones:** bundledVersion 11 -> purani phones apna v10 tree + live bank chalati hain (bank keys same, sirf naye `__other` roof keys unko ignore). Bump se pehle server par valuation tree override (`v2_tree_versions`, `baseBundledVersion`) check; hai to naya tree usi base par republish.

## Steps (tarteeb lock; har step: tests -> natija dekho -> commit; Done-when poora na ho to step DONE nahi)
- **D0 Tayyari:** `docs/CLIENT-EDITS-DEC04-PLAN.md` (yeh plan + progress table), memory entry, baseline: golden + valuation/report_export/phrase_audit/tool/portal suites green abhi se; live valuation bank re-dump (v31+); tree override check. *Done when:* files + green baseline + dump.
- **D1 Chhote form edits (no merge):** valuation fields/labels, price pence, general_remarks rename, outside Limitations 2 fields, heating 2 fields, Gas Meter label. Tree script `tool/valuation_tree/dec4_edits.py` (idempotent, `treeedit.py`/`dec1_lists.py` style). *Done when:* har R ka naya test (`client_edits_2026_12_04_valuation_test.dart`): price `£635,000 (Six Hundred and Thirty Five Thousand Pounds)`; removed ids tree mein nahi; purane saved answers (heating sealed/electrical, retention etc.) ab bhi crash/print waisa; Gas label "Meter" dropdown + Live Preview + report mein, stored "Metre" par rules chalte; purane `.00` pins (11_13:615,617; 11_17:325; 11_29:223) naye format par; 11_13:621 / 11_17:301 / 11_29:49-53 update.
- **D2 Cancelled screens hatana:** Garage, Outbuildings, Site, Chimney Breasts, Bathroom, Timber Defects, Smoke Detectors tree se; keys retired; `import_inspection.py` OUTSIDE/INSIDE lists + `REPLACED` edit (re-run resurrect na kare); `kValuationInspectionScreens` ko "tree screens" vs "rule screens" mein todna (test 11_29:28-32 aur portal `option_rules` ke liye); portal sidecars. *Done when:* tests 11_13:409-428/479/495-502 naye, retired-key guard green, purane surveys ka data DB mein safe.
- **D3 Merge framework + Chimney:** `kValuationMergedScreens`, engine composer, OptionLabels re-key, `movedAnswers` multi-source, notes/completed carry, collision-audit script, Chimney condition merge. *Done when:* unit tests: composer output == purane per-screen outputs ka jod (golden baseline ke cases se), legacy answers migration (primary row precedence, cleared field wapas na aaye), chimney ek paragraph, notes carry test.
- **D4 Floor (+DPC, Sub Floor Vents), Roof Structure (+Wood Boring, Timber Decay), Walls and Partitions (+Internal Decorations, Damp):** tree + composer. `_clientOverride` early-return (`ENG:504-521`) ke baad dpc/vents append. *Done when:* har merged node ka equivalence test, purane `val_floor_ext`/`val_damp_meter` fixtures green.
- **D5 Main Walls:** dropdown 9 + hidden legacy, routing, gating, Wall Tie, subs, migration (4 screens), precast. *Done when:* har 9 type + legacy cblock sahi `{WALL_TYPE}`; no-type = no type sentence; golden cases of all absorbed screens (type inject kar ke) merged se identical; precast wording; 11_13/11_17/12_01 wall tests naye.
- **D6 Roof Covering:** type dropdown, flat sub (id rename), flashings sub, `__other` keys, migration (mansard/flat). *Done when:* pitched/mansard/other/flat/flashings har combo golden-equivalent; Other typed text sentence; tests 11_10:36-38, 11_17:154-158, nov13 report title pins (`valuation_report_nov13_test.dart:73-98`) naye.
- **D7 Remote editor:** `export_dialog.dart` `_SuccessDialog` mein "Edit on a computer" button (`Routes.surveyDesktopEditingPath(result.surveyId, valuation: reportType==ReportType.valuation, title: surveyTitle)`), `DesktopEditingPage._export` se khule dialog mein chhupa (flag via `ExportBottomSheet.show`). Widget test (success state `ExportResult`), existing `report_card_edit_link_test.dart` green. Client reply mein sahi raasta: Export dialog button / Reports card icon (sirf completed) / survey menu "Edit on a computer"; purani baat sahi karna: shart "survey synced" hai, "sent once" nahi.
- **D8 Portal + sidecars + backend:** `UPDATE_OPTION_RULES=1 flutter test test/tool/option_rules_file_test.dart` (pehle `_valuation` map :14-28 + absorbed->merged remap), `tool/phrase_portal/test.js` pins (dropdown count :107 recompute, word search :422-433 "other garages"/"cavity brick", report_nodes/option_rules ids), README counts, `config.v2-tree.spec.ts`. *Done when:* `node --test tool/phrase_portal/test.js` green.
- **D9 Gates:** `GOLDEN_DIFF_OUT` diff dekh kar hi `GOLDEN_UPDATE=1`; `gen_tests.py` regen (rule.screen -> merged id + type inject); permutation audit 0 GAP/LEAK/ERROR/GRAMMAR/UNAPPROVED; no-hardcoded guard; v17 compat (`NEW_BANK=... test/v17_compat_test.dart` agar worktree maujood); poora valuation + report_export + phrase_audit + tool + property_inspection (shared models) suites; `dart analyze` koi naya error nahi; bundledVersion 11 (2 test pins). *Done when:* sab green, ek full gate.
- **D10 Local end-to-end (deploy se pehle):** web harness (docker pg :15432, Nest :3099, `flutter build web` :4610, Playwright script; pane browser/playwright-MCP kharab hai to node Playwright) — naya valuation survey: har badli screen, merged Main Walls/Roof Covering subs, screenshots dekhna; purane-shape DB survey (v22 ids) kholna -> report pehle jaisa; real PDF + Word export (PyMuPDF/Word COM) ke saare badle sections, har PNG dekhna; desktop-editing round trip merged screen par; export dialog button.
- **D11 Release (plan approval = hukum; har live qadam se pehle dump):** push main; live valuation bank: re-dump, `merge.py` jaisa (sirf unedited keys update, retired flags, naye `__other` keys), `pub_val.sh`; portal deploy (BUILD id check); tree override check; live check: served bank + engine run + portal asset check + live report; APK v23 arm64 release build (build cwd repo root, `./gradlew --stop` pehle agar daemon masla) + content check (tree v11 strings, new engine strings in libapp); `.gitignore` APK rule. Sirf badle hue ko deploy (backend unchanged).
- **D12 Client reply doc:** har R ka "kya badla", kaise samjha (roof types, Item 5, strikes hataye, Wall Tie, 300 words, "Meter not found"), editor raasta, aur sawal: Water Heating mein bhi sealed/electrical (nahi chheda), "agreed purchase price" jumla rename ke baad. Memory + progress file update.

## Critical files
`assets/property_valuation/valuation_tree.json`, `phrase_texts.json`; `lib/features/property_valuation/domain/valuation_phrase_engine.dart`, `valuation_inspection_screens.dart` (+ naya merged table), `data/valuation_repository.dart` (:15), `presentation/pages/valuation_screen_page.dart`; `lib/features/property_inspection/domain/legacy_answer_migration.dart`, `domain/models/inspection_models.dart` (optionLabels/hiddenOptions), `lib/core/database/base_survey_repository.dart`; `lib/features/report_export/data/services/report_builder.dart` (:316-392, :1656, :2224-2842), `presentation/widgets/export_dialog.dart`; `lib/core/utils/number_to_words.dart` (formatPriceBracketed untouched); `tool/valuation_tree/{dec1_lists,import_inspection,build_bank,gen_tests,client_sentences}.py`, `tool/inspection_tree/treeedit.py`; `tool/phrase_portal/{test.js,public/assets/trees/*.json}`, `test/tool/option_rules_file_test.dart`; tests under `test/features/property_valuation/domain/`, `test/phrase_audit/`, `test/features/report_export/data/services/`.

## Reuse (naya na banao)
`treeedit.Tree` (add_after/remove/set/replace), `dec1_lists.py` idempotent pattern, `_wallTypeAnswers` / `_joinStackSentences` / `_heatingSentence` hooks, existing `OptionLabels`, `hiddenOptions`+`optionLabels` model support, golden mechanism (`GOLDEN_UPDATE`, `GOLDEN_DIFF_OUT`), `merge.py` + `pub_val.sh` publish rule, harness `tmp/desktop-editing`, SurveyScriber web E2E harness (memory), `valuation_other_text_test.dart` sweep.

## Verification (summary)
Golden/equivalence (merged == purane screens ka jod), generated per-rule tests, permutation audit, legacy-answers fixtures (+ naye: old mansard/flat/cblock/dpc/decorations/damp/wall-tie surveys), portal node tests, backend tree spec, analyze, web-harness screenshots, real PDF+Word PNGs, editor round trip, live bank/portal/report check, APK content check. Har step ka natija actual dekha jaye, sirf "green" nahi.

## Rules (lock)
1. Client ki likhi baat ke ilawa kuch nahi (water heating, weekly tally, Inspection app, history purge: nahi chheda).
2. Wording sirf maujooda client-approved; naya jumla invent nahi.
3. Koi step skip nahi, koi weaker check nahi; step DONE tab jab uske Done-when poore + natija dekha.
4. Har step ke baad commit (trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`), progress table update; steps ke beech sirf apne tests, release se pehle ek full gate.
5. Live: pehle dump, sirf unedited keys update, client ke portal edits safe; APK v21/v22 purani client ko mat do; force-push nahi.

## Risks
- Merge se purane surveys: read-time migration + carry tests + purane-shape DB survey e2e (D10).
- Ek bada Main Walls paragraph / ordering: PDF dekh kar sub paragraphs.
- Hidden legacy option, cleared-field edge, OptionLabels re-key: tests mein pin.
- Client ki tashreeh (roof types, Item 5, strikes) galat ho sakti hai: reply doc mein "kaise samjha" taake wo sahi kar de; hatai hui screens wapas laana tree-only hone se asaan.
- Mixed fleet (purani phone merged-id survey pull kare): unknown screen skip (documented behaviour), client ek hi build chalata hai.

## Progress
| Step | State |
|---|---|
| D0 | DONE (live: no valuation tree override published, only valuation_phrases v31 + inspection trees; baseline = last full gate at 1cd1b7a/63ae0a2) |
| D1 | DONE (tree: Valuation 5 fields + Valuation amount, Valuation Analysis and Comments, outside Limitations -2, Heating -2, Gas label Meter via optionLabels; engine: no pence; tests 627 pass incl. golden, portal 43) |
| D2 | DONE (7 screens off the tree, keys retired, sidecars regenerated, portal pins 50 dropdowns; also fixed the Dec-1 gap in option_labels_report_test: 9 fixed-sentence options allow-listed; 633 flutter + 43 portal pass) |
| D3 | DONE (framework: kValuationMergedScreens + engine composer + OptionLabels.alsoFor + repository merge of answers/notes/edited phrases; Chimney Condition inside Chimney Stacks; tree bundledVersion 11; 4691 baseline cases identical; 5030 flutter tests pass; 3 Inspection Nearby Trees tests in client_edits_2026_11_12_test.dart fail at HEAD already, unrelated, not touched) |
| D4 | DONE (Floor + DPC + Sub Floor Vents, Roof Structure + Wood Boring + Timber Decay, Walls and Partitions + Internal Decorations + Damp; 25480 baseline cases identical; fixed getAllAnswersForSurvey for held-only surveys; 668 tests pass, portal 43) |
| D5 | DONE (Main Walls = new id activity_outside_property_main_walls: wall type list of 9 + hidden Cavity blockwork, subs Cladding/EWS1/Damp/Movements/Nearby Tree/Wall Tie; 52594 baseline cases identical (only the empty Solid-brick screen no longer prints its description); report keeps each part's paragraphs; old surveys read via type inference; 688 tests pass, portal 43) |
| D6 | pending |
| D7 | pending |
| D8 | pending |
| D9 | pending |
| D10 | pending |
| D11 | pending |
| D12 | pending |
