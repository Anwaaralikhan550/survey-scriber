# Client message of 7 Dec 2026 (5 points + the long Valuation list): plan

Scope = what the client wrote, nothing else. Valuation form only for the list (Inspection form unchanged). Wording only from the Inspection bank
("see phrase from inspection", client). Earlier work: docs/CLIENT-EDITS-DEC05-PLAN.md (banks v348 / Valuation v33, portal 0e26781, APK v25, backend archive route live).

## Verification of every complaint (probe: test/_scratch_probe_dec7_test.dart -> tmp/client-edits-2026-12-07/probe_dec7_vs_inspection.md)
Almost all "no sentence for X" are rules of the Valuation bank whose text is empty (switched off: the 29 Nov client file named the option but gave no wording);
the Inspection engine prints a sentence for the same field. Fix = the Inspection wording into the Valuation bank (COPY_INSPECTION in tool/valuation_tree/client_sentences.py).

| # | Client | Exists? | Fix |
|---|---|---|---|
| 1 | Open Inspection: "could not be downloaded" (booking VL1456, valuation) | Not reproducible locally (both types open). Cause found in code: `_openInspection` waits ~10 s in a loop of `pullNow()`, which returns at once when a pull is already running (`isPulling`), and the valuation survey (newest, 5 sections) arrives in the last pages of a long pull | S1: wait for the running pull (no skip), progress dialog, one full re-pull (cursor reset) before giving up; (no extra prefetch: the phone already pulls on start and every 30 s) |
| 2 | Only valuation | same | same |
| 3 Chimney | no sentence for pots, numbers | yes (e1_stack_pots, e1l_number off) | switch on, Inspection wording |
| 3 Roof Covering | original / replacement separate options that complete the sentence | yes: "original clay tiles" / "replacement clay tiles" are two merged options | new field Original / Replacement (tick, one) before the cover types; cover types plain ("clay tiles"); sentence "...covered with original natural slate" |
| 3 Main Wall | thickness and finish not in the sentence | yes (client 29 Nov sentence had neither) | description gets "{thickness} mm" when typed, finish sentence on (e4_finish_*, Inspection wording) |
| 3 Window | one condition, remove condition for glazing | yes (actv_seals "Glazing seals condition") | remove the field |
| 3 Floor (outside) | remove condition for DPC and Sub Floor Vent | yes | remove both condition dropdowns and their notes |
| 3 Limitations (inside) | only "limited by" prints | yes (concealed, roof space, visual, roof available, roof not fully inspected, unsafe floor are off) | switch on, Inspection wording |
| 3 Walls and Partitions | no punctuation in the internal decoration sentence; remove damp condition; wrong "damp not found" sentence; remove "Inspection Limitations" | to verify each in S3 | see steps |
| 3 Floors | rename Floor Covering, finishes only, remove "Floors formed in", no sentence for finishes | yes | rename, remove construction group, sentence "The floor finishes comprise ... finishes." (second sentence of the Inspection wording) |
| 3 Built-in Fittings | remove everything from sink to the end | yes | remove 22 fields |
| 3 Electricity | no sentence meter not found, consumer unit not found; remove "consumer unit incorporates"; leave dated or old | yes | switch on 2, remove group, keep dated or old |
| 3 Gas | no sentence smell, capped, meter not found, dated or old | yes | switch on 4 |
| 3 Water | no sentence not found, lead rising | yes | switch on 2 |
| 3 Heating | no sentence no heating, not found, communal, room heaters; boiler one sentence for all types; remove all location; leave dated or old | yes | switch on 4 (+ old boiler, default), boiler sentence without place |
| 4 Water Heating | no sentence not found, communal, poor cylinder insulation | yes | switch on 3 |
| 4 Drainage | no sentence for chamber finding; remove the rest of the sections | yes | switch on g6_chamber; remove everything after the chamber finding |
| 4 | Valuation shows $ instead of £ | yes: attach_money icon on the Valuation tile (valuation_section_page.dart) | pound icon |
| 5 | booking property type Other has no text entry | yes (create_booking_page.dart) | text box for Other |

Defaults taken (listed for the client in the reply doc): Old boiler gets its Inspection sentence; Drainage "Not inspected" goes with the rest; Safety glass markings (Windows) and General maintenance ticks left as they are.

## Steps (each: tests, result looked at, commit; Done-when must hold)
- S0 plan + memory.
- S1 Open Inspection waits for the pull + prefetch. Done when: widget test with a fake sync (pull already running, survey arrives later; cursor reset path; real failure message), local e2e both types.
- S2 pound icon; booking "Other" text. Done when: tests + local screenshots.
- S3 Valuation tree edits (tool/valuation_tree/dec7_edits.py, idempotent, bundledVersion 13). Done when: ids gone, old surveys still print.
- S4 Bank sentences + engine (client_sentences.py + build_bank.py; engine for roof original/replacement, wall thickness, heating). Done when: probe shows every named field prints, golden diff only intended, permutation audit 0.
- S5 gate (per-folder flutter test, backend jest if touched, portal node test), local web e2e + real PDF/Word of the changed sections.
- S6 release only after the user's yes: Valuation bank merge (only keys not edited on live), portal, APK v26.
- S7 reply doc + memory.

## Progress
| Step | Status |
|---|---|
| S0 | DONE (probe, this plan) |
| S1 | DONE: `SyncStateNotifier.pullNow` waits for the running pull (one shared future; `pullEverything` resets the cursor), the booking page shows "Downloading the inspection…" (limit 150 s) and asks once for everything before giving up; tests: test/core/sync/pull_waits_test.dart (real notifier, mocked manager), test/features/scheduling/presentation/open_inspection_test.dart (6) |
| S2 | DONE: pound icon on the Valuation tile (valuation_section_page.dart); booking form: Other property type has a text box, the typed words are saved (50 characters), a saved typed type reopens as Other + words; 4 tests in create_booking_page_test.dart (icon is seen in the S5 browser run) |
| S3 | DONE: tool/valuation_tree/dec7_edits.py (idempotent): Windows glazing seals, Floor (outside) dpc + sub floor conditions, Walls and Partitions damp condition + option Inspection Limitations (hiddenOptions), Floors renamed Floor Covering without the construction group, Built In Fittings from sink to the end, Electricity consumer unit incorporates, Heating boiler locations, Drainage after the chamber finding, Roof Covering Original / Replacement + clay tiles; Valuation bundledVersion 13 |
| S4 | DONE: 26 Valuation bank rules switched on with the Inspection wording (COPY_INSPECTION), Meter not found in her spelling, Floor Covering and Main Walls sentences (thickness as "N mm", optional blank), wall finish, roof Original/Replacement (label overrides in the verbatim engine, additive), Boiler sentence without place (a boiler type is needed), damp not found = Inspection No Damp, internal decoration notes/remarks end with a full stop; golden baseline: 11,435 reviewed rows patched (all in the screens above), 0 differ; Valuation folder 546 pass; new test client_edits_2026_12_07_valuation_test.dart (72) |
| S5 | DONE: gate per folder: Valuation 546, Inspection 4255 (+3 known Nearby Trees fails of the baseline; option-labels exemption for the stopcock Not found), report_export 216, phrase_audit (audit 0 findings on both trees; the harness learned the thickness blank and the full-stop echo), tool, core/app/domain/shared, all other feature folders, golden 148,541 cases 0 differ, portal node 43; real app in a browser: tmp/client-edits-2026-12-05/proof_dec7.js (30 checks over every named screen, all PASS), booking Other (dec7_booking_other.js 4 PASS), Open Inspection for both types (dec7_open_inspection.js, the valuation survey page opened); real PDF + Word of a valuation with every screen filled: 26 sentences present in both, removed ones absent; proof pack tmp/client-edits-2026-12-07/Proof-Pack-Valuation-7-Dec.pdf (15 pages); reply doc docs/Client-Reply-Valuation-2026-12-07.docx |
| S6 | DONE + LIVE 8 Dec 2026. Pushed 6fc8bd3 (normal push). Valuation bank v33 to v34 (merge7.py: 1 key added, 37 updated, the 18 keys edited on live untouched; served bank == merged file; backup `~/deploy-backups/ss-dec05-before-20261208_051858.dump`, dump of v34 saved as tmp/client-edits-2026-12-07/live_bank_v34.json, live_bank_dec04_test runs on it: 3 pass). Portal build 6fc8bd3 (valuation tree 13, inspection 16). APK v26 arm64 `tool/phrase_audit/output/SurveyScriber-v26-arm64.apk` (33.3 MB, not committed; content check: tree v13 strings, new bank keys, download message, "Other property type", "Remove from list", "Edit on a computer" inside). Order note: the Main Walls description with the thickness blank is dropped by the APK v25 engine when no thickness is typed, so phones still on v25 lose that sentence until they install v26. Inspection bank untouched by this batch (live version moved to v503 by the client's own edits). Backend unchanged in this batch (archive backend was live on 7 Dec). Not tested: the app on a phone, no device here. |
