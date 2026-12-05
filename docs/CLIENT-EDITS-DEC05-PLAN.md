# Client "Valuation Edit Dec3 (2).docx" - 13 sawalon ke jawab (5 Dec 2026)

Naya file (`C:\Users\DELL\Downloads\Valuation Edit Dec3 (2).docx`, 16:33, 17 KB, koi picture nahi) = pichhle do reply docs ke 13 sawalon ke jawab.
Purane 11 points file mein ab nahi, wo jaise hain waise rahte hain. Pichhla kaam: `docs/CLIENT-EDITS-DEC04B-PLAN.md` (bank v347 Inspection, Valuation v32, APK v24).

## Jawab -> kaam
| # | Client ne kya kaha | Kaam |
|---|---|---|
| 1, 2, 5, 8, 12, 13 | YES / Leave / Inspection only / keep (s) | koi kaam nahi (pehle se waisa hi) |
| 3 | Wall Tie Corrosion: "No Remove" | Valuation Main Walls ka sub tree se hatao |
| 4 | "Remove the flashing" | Valuation Roof Covering ka Flashings sub tree se hatao |
| 6 | Valuation sentence: naya jumla "The valuation of £635,000 (Six Hundred and Thirty-Five Thousand Pounds) represents my professional opinion of the property's Market Value as at the valuation date and is supported by the comparable evidence considered." | `VB.valuation.PURCHASE_PRICE` ka text badlo; hyphen sirf is jumle mein |
| 10 | Priority line: "Immediate: Action required immediately to address an immediate danger or serious safety concern." | har value ki apni line (value + client ki table ki meaning), bina "Recommended Action / Priority:" prefix ke |
| 11 | "Repair Timescales then Priority", dono ek dusre ke baad | 15 screens par Priority ko Timescales ke bilkul baad lao (12 par hilana padega) |
| 7 | Ek property mein kai ho sakte hain | koi change nahi (ticked places ki ginti pehle se) |
| 9 | "I don't understand" | agle reply doc mein saaf alfaaz mein ya wapas lena |

## Faislay (user: "sab default pe", 5 Dec)
- Wall Tie / Flashings: tree-only hatao; engine + bank + purane surveys ka data safe (Heating boilers / 5 screens jaisa).
- Valuation sentence purane "agreed purchase price ... appears reasonable" ki jagah; "Valuation: " prefix bhi nahi (client ke jumle mein nahi).
- "Thirty-Five" hyphen sirf Valuation ke is jumle mein (Inspection ka formatPriceBracketed nahi chheda).
- Priority line: client ka likha hi, prefix nahi.

## Design
- Priority line: 6 naye bank keys `{RECOMMENDED_ACTION_PRIORITY::Immediate}` ... `::Investigate` (poori line, portal mein edit ho sakti); purana `{RECOMMENDED_ACTION_PRIORITY}` unknown value ke liye fallback.
  `isRecommendedPriorityLine` (3 dedupe exemptions, E8 rank, condense) ab 6 values + purana prefix pehchane.
- Order: `tool/inspection_tree/dec5_priority_order.py` (idempotent): Priority field "Repair Timescales" ke bilkul baad; Inspection bundledVersion 15 -> 16.
- Valuation tree bundledVersion 11 -> 12.

## Steps (har step: tests -> natija dekho -> commit; Done-when poora na ho to DONE nahi)
- **S0** plan + memory.
- **S1** Valuation: Wall Tie + Flashings tree se. *Done when:* script idempotent, ids tree mein nahi, purane saved answers ab bhi print, tests green.
- **S2** Valuation sentence + hyphen. *Done when:* `£635,000 (Six Hundred and Thirty-Five Thousand Pounds)` jumle mein, reinstatement ka words format waisa, golden diff sirf intended, audit 0.
- **S3** Priority line with meaning. *Done when:* 6 values ki line sahi, khali = kuch nahi, duplicate lines dedupe se bachi, permutation audit 0.
- **S4** Timescales then Priority. *Done when:* 15 screens par adjacent, ids unique, treeProblems clean.
- **S5** portal/sidecars/README + ek full gate.
- **S6** local e2e (web harness) + real PDF/Word pages; screenshots dekhna.
- **S7** release (har live qadam se pehle dump): push main; live Inspection bank = 6 keys add; live Valuation bank = PURCHASE_PRICE (agar client ne edit nahi kiya); portal deploy; APK v25.
- **S8** client reply doc + memory.

## Rules (lock)
1. Sirf client ki likhi baat; naya jumla invent nahi.
2. Koi step skip/weaker check nahi.
3. Har step ke baad commit (trailer Co-Authored-By: Claude Sonnet 5.5); force-push nahi.
4. Live: pehle dump; client Inspection bank portal mein edit karti hai: keys ek atomic SQL insert se, file merge kabhi nahi.

## Progress
| Step | Status |
|---|---|
| S0 | DONE (plan, memory; baseline = the 4 Dec state: 6131 pass, 3 known Nearby Trees fails) |
| S1 | DONE: tool/valuation_tree/dec5_edits.py (idempotent), 14 fields out of the Valuation tree (Wall Tie 3, Flashings 11), bundledVersion 12, option_rules sidecar regenerated, 7 tests updated (counts 18 to 17, headings, version pins); e39b72e. Valuation tests ran 582 pass; the only non-test failures were Dart VM out-of-memory compile crashes (box has 0.7 GB free): rerun alone, green |
| S2 | DONE: bank text of VB.valuation.PURCHASE_PRICE = the client sentence (no "Valuation:" label), engine hyphen (Thirty-Five) for this sentence only, golden baseline patched for the 71 cases of the valuation screen, 4 tests updated; eb63358 |
| S3 | DONE: 6 bank keys {RECOMMENDED_ACTION_PRIORITY}::{IMMEDIATE...INVESTIGATE} (the word and the client's meaning), old key = fallback, engine, approved_extras rows, RecommendedPriorityLines registry so the report never drops two equal lines (a renamed word or a portal edit still counts: found by option_labels_report_test); fb38083 |
| S4 | DONE: tool/inspection_tree/dec5_priority_order.py (idempotent), 12 of 15 screens moved, Inspection bundledVersion 16; 06840bd |
| S5 | DONE: portal node tests 43/43 (valuation dropdown count 46 to 45), permutation audit 0 findings on both trees, analyze 0 errors, Inspection + report + audit + tree-sync dirs: 4499 pass, 5 fail = 3 known Nearby Trees + 2 option_labels_report (fixed by the registry, rerun green) |
| S5b | DONE: the client's 46 live label edits of 4 Dec (live Inspection tree v22: "radiator(s)" to "radiator", ...) baked into the repo tree (tool/inspection_tree/dec5_client_labels.py + client_label_edits_2026-12-04.json), because bundledVersion 16 makes phones and portal ignore the published tree (base 15). Tests that pinned the PDF labels now expect her wording (verbatim-spec test loads the edit list; 29 Nov conservatory/porch labels; 1 Dec Valuation sentence pin). Chunked full gate (flutter test -j 1 per folder, 8 chunks): valuation, inspection, report_export, phrase_audit, tool, core/app/domain/shared and the other feature folders all green except the 3 known Nearby Trees fails of the baseline; portal node tests 43/43; 0e26781 |
| S6 | DONE: local web harness e2e (new Valuation survey: Main Walls without Wall Tie, Roof Covering without Flashings, price sentence; Inspection repair screens with the priority right after Repair Timescales, priority line in the report), real PDF + Word, proof pack tmp/client-edits-2026-12-05/Proof-Pack-Valuation-Edit-Dec3-answers.pdf, reply doc docs/Client-Reply-Valuation-2026-12-05.docx |
| S7 | DONE: pushed main (0e26781, portal dist c019b7d); live Inspection bank v347 to v348 (6 keys added, 1284 to 1290, her edits kept; backup ss-dec05-before-20261205_154556.dump), live Valuation bank v32 to v33 (only VB.valuation.PURCHASE_PRICE; backup ...154609); served banks equal the merged files; engine on the live banks prints like the bundled banks (live_bank_dec04_test on v33, live_bank_dec05_test on v348); portal BUILD 0e26781, meta inspection 16 / valuation 12, tree has her labels; APK v25 arm64 33.3 MB (tool/phrase_audit/output/SurveyScriber-v25-arm64.apk, not committed), contents checked (trees and banks identical to the repo, no Wall Tie / Flashings ids, 6 priority keys, new engine code in libapp) |
| S8 | reply doc + memory |
