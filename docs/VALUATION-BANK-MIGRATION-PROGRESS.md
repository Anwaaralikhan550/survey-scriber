# Valuation bank migration: progress + handover (READ FIRST in a new context)

**Status: PLAN LOCKED 28 Nov 2026 (user approved, M0-M9 now; M10 live parts wait for the user).** Do not add, drop or shrink a step without the user's say-so. Full plan: `docs/VALUATION-BANK-MIGRATION-PLAN.md`.

## Why
Client (28 Nov): (1) valuation has a separate sentence per option instead of one sentence with the ticked options filled in (Inspection style), hard to edit; (2) sentences that do not apply were cancelled by the client but still print in the build; (3) client cannot find the remote edit link generator.
Facts found: valuation sentences are hard-coded in `lib/features/property_valuation/domain/valuation_phrase_engine.dart`; the bank `assets/property_valuation/phrase_texts.json` (773 templates, 31 with tokens) never drives the text. Portal edits to it do nothing. Live server has no valuation report and no client edit.
Edit link: survey overview options > "Edit on a computer" > Generate link.

## Rules (non-negotiable)
1. No step skipped, no weaker check. DONE only when tests pass and proof was looked at.
2. Wording stays the current valuation wording (13/17/23 Nov). Nothing invented.
3. Golden baseline (M0): after every step the engine output must be byte-identical to `tmp/valuation-bank-migration/baseline.json.gz` except differences the plan lists. Run `flutter test test/phrase_audit/valuation_golden_test.dart`.
4. Push, APK, live bank publish, server deploy ONLY when the user says so (user: hold live publish / deploy / APK v18 until they confirm; client may send an Inspection-import list).
5. Update this table BEFORE each commit. Commit trailer: `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.
6. User's 3 safeguards: (a) empty or whitespace-only bank text = sentence suppressed and filtered cleanly before joining (no double spaces, stray punctuation, blank lines in PDF/Word; tested); (b) check in code that `retired: true` and `text: ""` entries in the live valuation bank cannot break JSON parsing/sync on older APKs (v17 and earlier); (c) portal Valuation tab treats whitespace-only as empty and shows a "Hidden in report" badge.
7. Old surveys keep the old wording (legacy code in its own file with tests).

## Design (short)
Bank shape stays `{meta,templates:{KEY:{screenId,text,allowedTokens}}}`. New keys `VB.<screenId>.<SUB>`. New `valuation_verbatim_spec.dart` = `kValuationRules` + interpreter reusing `VerbatimToken` and the shared token helpers. Missing or empty key = no sentence. Condition wording = 7 wordings x 3 sentences as separate keys. Old `VAL_DRAFT_*` entries stay in the bank marked `retired` (backend refuses an upload that loses more than half the entries). Older APKs ignore new keys.

## Progress table
| Step | Status | Commit | Checks and proof |
|---|---|---|---|
| M0 baseline golden + docs | DONE 28 Nov | see git log | `test/phrase_audit/valuation_golden_test.dart` + `tmp/valuation-bank-migration/baseline.json.gz` (47 screens, 59,239 answer sets; compare run twice = 0 differ, ~5 min; `GOLDEN_UPDATE=1` rewrites). Valuation suite 161 tests green. Report baseline: `tmp/valuation-bank-migration/baseline_report_text.txt` (+ a17 PDF/Word PNGs in `tmp/client-edits-2026-11-17/out`) |
| M1 framework | DONE 28 Nov | see git log | `valuation_verbatim.dart` (`ValuationToken`, `ValuationRule`, `renderValuationRule`, `joinSentences`), `valuation_verbatim_spec.dart` (`kValuationRules`, engine asks by rule id so screen order and legacy gates stay in the engine), catalog `retired` + `textOf`, engine `_rule()`. Own interpreter, not shared with Inspection (Valuation prints Other in lower case, no uPVC rewrite: sharing would have changed Inspection). Test `valuation_verbatim_test.dart` (12): ticks order, Other, dropdown, text/fallback/cap/constant/computed, optional token, IS_ARE, missing/empty/whitespace/nbsp key = nothing, unknown token = nothing, 3-sentence block with cleared middle = single spaces (safeguard 1), retired/empty entries parse (safeguard 2, part 1). Test caught a bug: dropdown Other with no typed words printed 'other' (fixed). Golden still 0 differ |
| M2 condition blocks | DONE 28 Nov | see git log | 23 bank keys `VB.condition.*` (GOOD/SATISFACTORY/REASONABLE 3 each, POOR 2, FAIR 1, VERY_POOR 1, RATING1/2/3 3 each, OTHER 1) via `tool/valuation_bank/m2_condition.py`; 23 rules in `valuation_verbatim_spec.dart`; engine `_conditionPhrase` builds the paragraph from the rating's keys with `joinSentences` (~30 screens + overall condition). Golden 59,239 cases 0 differ. `valuation_bank_conditions_test.dart` (15): 7 wordings singular/plural, every one of the ~30 condition screens Good/Poor, clear middle sentence = single space, whitespace-only = cleared (3 places), clear all = no paragraph, edit one, empty-bank = nothing, unknown token = sentence dropped. Hazard found and fixed: an engine built before the published bank loaded would print no condition text (export and saved answers). Bundled bank is now read at start-up (`loadBundledValuationBank` in main) and `ValuationPhraseCatalog.bundledCache` backs `ValuationPhraseEngine()`; `test/flutter_test_config.dart` does the same for tests. Suites green: property_valuation, report_export, report_editing, phrase audit, property_inspection, tool (4709 pass) |
| M3-M5 (executed region by region C1-C4, same end state; order changed from class-by-class, reported to the user) | DONE 28 Nov | 0b1c2e7 (C1), 68ab0c8 (C2) | C1 = `_clientLead` + `_clientOverride` (15 screens, 50 keys incl. Limitations boilerplate, damp/water/overall-condition blocks split one key per sentence). C2 = `_standardPid` (descriptions per screen + `VB.common.PID_DESCRIPTION`), `_generalDetails` (31 keys incl. legacy), `_noOfRooms`, `_accommodationSummary` (43 keys). Each: golden 59,239 cases 0 differ (re-run by me, not only by the agent), valuation + report_export suites green (396). C3 (c74088c) = outside legacy builders + roof space/chimney breasts/joinery, 65 keys, dead `_internalFittings` removed. C4 = damp meter legacy, timber, electric, gas, water, heating, smoke detectors, overall condition, valuation (money/reinstatement via `{AMOUNT}`), scan floor plan, 54 keys. Bank now ~1,008 templates. GATE `valuation_no_hardcoded_text_test.dart` GREEN: with an EMPTY bank no screen prints any sentence of its own for any of the audit permutations, and every `VB.` key the engine asks for exists and every bank `VB.` key is used. Golden 0 differ, valuation + report_export + gates 398 pass (all re-run by me) |
| M6 legacy answers | TODO | | |
| M7 portal + backend | PART DONE 28 Nov (rest after M8) | 265fdc4 | Backend `validatePhraseBank`: valuation text may be empty (sentence off), `retired` must be boolean; spec test (+2) green. Portal: whitespace-only = hidden, 'Hidden in report' badge in list + editor, placeholders stay locked while hidden (allowedTokens), Restore app wording button, retired entries not listed (still counted for the server's shrink guard), keys new in the app merged into a published valuation bank (status line says so); portal tests 43 pass (+5). Still to do at the end: pins in test.js, README count, UI check in a real browser against the local backend |
| M8 gates | TODO | | |
| M9 client issues (cancel sentences, edit link) | PART DONE 28 Nov (edit link) | 72961c0 | Edit link: Reports list card has a computer button (tooltip 'Edit on a computer (remote editor link)') beside export; options menu subtitle says 'Remote editor: ...'; `ReportCard` public; test `test/features/reports/report_card_edit_link_test.dart` (4). Cancel-sentences proof (switch off in portal -> report) after M8 |
| M10 live publish / deploy / APK v18 | WAIT for user | | |

## NEXT ACTION
M6 (legacy answers: explicit tests per legacy branch), then M8 (remove canonicalising step F1 and re-baseline only the reviewed case differences, retire old VAL_* entries, audit test redefinition, re-run v17 compat with final bank), rest of M7/M9, M10 local end-to-end. Safeguard 2 part 2 (run the real v17 code against a bank with retired + empty entries) is done in M7 with a git worktree of 6746ead.

## Safeguard 2 proof (older APKs)
v17 code (git worktree `E:\sv-v17` at 6746ead, test `test/v17_compat_test.dart` there, copy of the golden test) run against the NEW bank file with 300 entries marked `retired:true`, every third VB sentence empty, every fifth whitespace-only, an unknown extra key and an unknown extra field, passed through the app's own `fillMissingPhrasesRaw`: JSON parses, no exception, 59,239 cases 0 differ from the baseline (28 Nov). Re-run with the FINAL bank before any publish: `NEW_BANK=<file> flutter test test/v17_compat_test.dart --no-pub` in that worktree. Remove the worktree at the end (`git worktree remove ../sv-v17 --force`).

## Findings (not in the client's list, found by the migration)
- F1: with the real bank the engine prints "Help to buy" instead of the client's "Help to Buy": `_cleanupPhrases` swaps a sentence for a bank template that matches case-insensitively (old whole-sentence entries). Tests hid it because they ran with an empty bank. Fix: remove that canonicalising step once the sentences are bank-driven (M4); the golden then shows the deliberate case differences, reviewed one by one. `client_edits_2026_11_13_valuation_test.dart` Purpose test is case-insensitive until then.

## Gotchas
- Mixed CRLF/LF files; use Write for scripts with backslashes; flutter tests: use `--no-pub` if pub is slow.
- Audit harness: `test/phrase_audit/phrase_permutation_audit_test.dart` (`buildPermutations` is top-level and reusable).
- Report fonts for report tests: `tmp/valuation_export_app_documents`.
- Web E2E harness notes: memory `surveyscriber-web-e2e-harness`.

## Log
- 28 Nov 2026: M2 done.
- 28 Nov 2026: M1 done.
- 28 Nov 2026: M0 done (golden baseline 59,239 cases deterministic; valuation suite green).
- 28 Nov 2026: plan locked, progress file created.
