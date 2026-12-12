# Client file "Surveyscriber Edit 11 Dec.docx" (12 Dec 2026): plan

Source: `C:\Users\DELL\Downloads\Surveyscriber Edit 11 Dec.docx` (client, 11 Dec 2026; one picture = the FBS logo on a blue ground).
User order (12 Dec): look at the file, say whether each issue really exists, fix the real ones properly, with a plan.
Evidence: `tmp/client-edits-2026-12-11/` (probe_insp.md, probe_report.txt, probe_combo.txt, output_lint.txt, reach.json, edited_dead.json, live banks and live form dumps).

## Rules (same as the earlier plans)
1. Client wording only; where she gave no wording, a question goes in the reply doc and the default is the smallest change.
2. No step skipped, no weaker check. A step is DONE when its tests pass and the real output (report text, picture) was looked at.
3. Local commits only. Push, backend deploy, bank/form publish, portal deploy and APK need the user's yes.
4. Live data: dump before any live change. The client edits the Inspection bank (v646 on 11 Dec, 437 keys differ from the built-in bank) and the Inspection form (published v49, 88 labels differ) all day: never overwrite her keys; bake her form edits into the built-in tree before bumping `bundledVersion`; re-dump right before release.
5. Commit trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`.

## Findings (does it exist?)
| # | Her point | Exists? | What was found |
|---|---|---|---|
| 1 | Remove the blue banner on the report cover | YES | Cover is a blue box with white text (PDF `pdf_generator_service.dart` ~1364, Word `docx_generator_service.dart` ~626) |
| 2 | No Google Map link in the booking | YES | Booking has address + postcode but nothing opens a map; `url_launcher` is not in pubspec (6.3.1 is in the pub cache) |
| 3 | Send report by server: no DOCX, PDF never arrives | YES, two causes | (a) `surveys.service.sendSurveyReport` only knows the stored PDF; DOCX exports are never uploaded as the survey's report. (b) Live server has `SMTP_HOST=localhost`, no SMTP user/password, so `NotificationEmailService` has no transporter: every mail (4 report mails, 21 booking mails) is logged `DEV_SKIPPED` and the API still answers "sent". The sender is `noreply@surveyscriber.local` |
| 4 | Environment: no "No adverse features found" | YES | No tick, no bank key |
| 5 | Walls and Partitions: Alteration Location / Defect Location | YES | Removed Wall has one free-text "Opening location"; without it the whole "Defects noted" sentence is not printed; with "the lounge" it prints "in the the lounge"; no location ticks, no "The altered wall is in ..." line |
| 6 | Construction as one continuous paragraph | YES | Report prints 7 labelled lines (Type:, Roof type:, Roof cover:, External walls:, Internal walls:, Floors:, Windows:) |
| 7 | Other services: "No connected services" | YES | No tick, no bank key |
| 8 | Parking incomplete, no sentence | YES | Kinds ticked without Status "Available" print nothing; Available without a kind prints nothing; label is "Type:" (her sample says "Parking:") |
| 9 | Flat/Maisonette sentence not generated | YES | Prints only when the "Flat information" tick AND all four dropdowns are answered; any one missing = nothing; "Other" floor with no text = nothing |
| 10 | Grounds as one block like Construction; fence joined to the garden | YES | Topography, Front Garden, Rear Garden, Parking are separate screens with their own headings; fencing is its own line. Bug: Front garden sentence says "The rear garden is landscaped" |
| 11 | Chimney description order | YES | Prints "built of brick. ... fitted with clay pots. ... has one stack(s)." and has no location sentence |
| 12 | Water heating: general comment, service-report sentence | YES | No tick for them |
| 13 | Inside Property / Other: "Property is a flat" tick | YES | The tick exists on 7 Outside screens, not on F9 Other |
| 14 | Inside Property / Other: Condition missing | YES, wording unclear | F9 Other has Notes, Condition Rating (1/2/3), General maintenance only; her example sentence is the bathroom one |
| 15 | G5 Water Heating: Hot water availability | YES | Not in the form |
| 16 | Risks: J3 before J2 | YES | `report_builder.dart` ~2310 inserts derived J2 before J4, after the native J3: J1 > J3 > J2 > J4 (confirmed by probe) |
| 17 | Risks: her revised wording (J intro, J1-J4) | YES | Her sentences are not in the app anywhere; the form's J1 has different ticks (Structural movement, Water penetration, ...). Her items No Movement, Acceptable Movement, Subsidence, Dampness, Timber decay, Infestation, Trees, Contamination, Flooding, Noisy Location, Obtain Repair Quotations have no tick; Trip Hazards, Damaged Stairs, Electrical, Gas, Mould, EWS1, Asbestos, General Advice, Airport, Retaining Walls, Sloping Ground, Influencing trees exist with older wording |
| 18 | Editor asks for a new link after a couple of hours | YES | `EDITOR_SESSION_MINUTES=120` is a fixed 2 h session (`editor-session.service.ts` ~72), not extended by activity |
| 19 | After several edits the app stops syncing the DOCX but syncs the PDF | PROBABLE | PDF exports go to `uploadReportPdf` (survey report); DOCX goes only through `ReportDocumentUploader`, which returns without storing when the cloud copy was edited (`info.version != 1`) or a file of that cycle exists. To be proved by a test |
| 20 | Web admin: some edits record but the report prints old text; sentences wrong, spaces missing | YES | 97 of her 437 edited keys are unreachable (no screen, rule or code uses them: e.g. `{D_CONSTRUCTION}::{CONSTRUCTION_TYPE_AREA}`, `{D_GROUND}::{GROUND_FRONT_GARDEN}`), 7 more have a twin key still holding the old text. Output bugs: "concrete sections sections", "other garden garden", "shared shared", "a adopted", "a unmade", "a undercroft", "an pylons", "a entrance lobby", ".." (her edits), double spaces in 5 keys |

## Steps (order locked; each: tests, look at the real output, local commit)
| Step | Work | Done when |
|---|---|---|
| S0 | Plan, memory, baselines | files + probes saved |
| S1 | J2 before J3 (report_builder) | probe order J1 > J2 > J3 > J4, unit test |
| S2 | Output bugs: repeated words, a/an, "..", double spaces; Front garden "rear" -> "front" | output lint clean, tests |
| S3 | Parking (kinds imply available, "Parking:"), Flat (partial answers, Other), Removed Wall (location optional, no "the the") | probe_combo shows sentences; tests |
| S4 | Chimney description order + location | real report line = her sample |
| S5 | Construction as one paragraph (labels dropped) | real PDF/Word text = her sample |
| S6 | Grounds as one block; fence joined to its garden; "Parking:" | real report = her sample |
| S7 | Cover banner removed (PDF + Word) | pictures of both |
| S8 | Bake her live form edits (v49) into the built-in tree, `bundledVersion` 16 -> 17, portal sidecars, label tests | built-in == live except nothing; tests |
| S9 | New ticks and bank keys: No adverse features; No connected services; Alteration + Defect Location; Water Heating hot water availability + general comment + service reports; F9 Other flat tick + condition | each prints her sentence; permutation audit clean |
| S10 | Risks: her revised wording into the existing keys, J intro, her missing items as ticks, J2/J3 | real report Risks = her second block |
| S11 | Dead-edit remediation: twins, list for her; portal marks unused keys | report of 97 + 7 keys |
| S12 | Booking: open the property in Google Maps | widget test + picture |
| S13 | Server mail: honest failure without SMTP; store the DOCX; send PDF and/or DOCX | backend tests; needs SMTP login from the user for live |
| S14 | Editor session extends with activity (idle timeout), link expiry unchanged | backend test + Chrome proof |
| S15 | Gate: Inspection, report_export, audit, valuation, backend, portal suites; web-harness e2e; real PDF/Word pictures | all green, pictures looked at |
| S16 | Reply doc + proof pack for the client | files |
| S17 | Release (ask): push, backend migration + deploy, bank merge, form publish, portal, APK v27 | live checks |

## Questions for the client (defaults taken)
1. Grounds: lines as in your sample (Topology / Front garden / Rear garden / Parking) or one single paragraph?
2. Construction: the external and internal walls joined in one sentence as in your sample ("..., and the internal walls are ...")?
3. F9 Other "Condition": which wording (your example is the bathroom sentence)?
4. Risks: your J1 items that are not ticks today (No Movement ... Infestation): added as ticks, one per statement.
5. Front garden: "The rear garden is landscaped" changed to "The front garden ...".
6. Mail from the server needs a real sender and SMTP login (see S13).

## Progress (12 Dec 2026)
| Step | State |
|---|---|
| S0 | DONE: plan, memory, probes |
| S1 | DONE (code + tests): derived J2 goes before the native J3 |
| S2 | DONE (code + tests): `InspectionPhraseEngine.tidyWording` (repeated words, a/an, "..", "the the"); the Front garden "rear" is the client's own portal edit: patched on live (dec11_live_patches.json), not in the built-in bank |
| S3 | DONE (code + tests): Parking (kinds imply Available, "Parking:"), Flat information (partial answers, no tick needed), Removed wall (location optional, issues capitalised); new rule options `gateByChoices`, `unlessField`, `partial` |
| S4 | DONE (code + tests): chimney Description order |
| S5 | DONE (code + tests): Construction as one paragraph |
| S6 | DONE (code + tests): Grounds block with the fence joined to its garden |
| S7 | DONE (code): cover banner removed in PDF and Word (pictures at S15) |
| S8 | DONE: her 88 live label edits baked (client_label_edits_2026-12-11.json), `InspectionRepository.bundledVersion` 17; MUST be repeated from a fresh dump of the live form right before release |
| S9 | DONE (code + tests): No adverse features, No connected services, Alteration and Defect location, Hot water availability, Service reports not inspected, Property is a flat (F9 Other), Water Heating general comment printed (the group asked for a key the bank never had) |
| S10 | DONE (code + tests): Risks in her revised wording (dec11_risks.py): 13 J1 ticks, native J2 screen, cladding, noisy location other; Influencing trees moved to J1; her wording replaces the older sentences |
| S11 | DONE (code + tests): carry-over of her edits to the used key (dec11_merge_live.py, dry run on live v646: added 26, updated 13, overridden 4, patched 4, carried 3); portal flag "Not used by the app" + unused_keys.json (361 keys) + test/tool/unused_bank_keys_test.dart |
| S12 | DONE (code + tests): Open in Google Maps on the booking |
| S13 | DONE (tests): backend Word upload, send PDF/Word/both, honest answer without SMTP, local mail server without login; app uploads PDF and Word on export, e-mail sheet sends the format on screen (API mail proof 12 PASS) |
| S14 | DONE (backend unit tests): sliding editor session |
| S15 | DONE locally: browser proof 19 PASS (tmp/client-edits-2026-12-11/proof), real PDF + Word pages looked at (report/), API mail proof 12 PASS, backend jest 634 pass; Word cover logo enlarged to the PDF size (04da722) |
| S16 | client reply doc: to do |
| S17 | DONE + LIVE 12 Dec 2026 (owner said "haan release shuru karo"): pushed e4bca18 (normal push, 63fdf47..e4bca18). Backend: migration `20261212090000_survey_report_docx` applied by `surveyscriber-deploy` (its build failed EACCES as documented), the 8 changed compiled files swapped by hand (md5 of every live dist file now equals the local build), service restarted by `sudo -n systemctl restart surveyscriber-backend`, health ok, send-report unauthenticated = 401; DB dump `~/deploy-backups/ss-dec12-release-before-20261212_124913.dump`, old files `~/deploy-backups/ss-dec12-olddist`. Live form re-dumped (inspection_v2 v51, base 16): two new edits by her since v49 (title "Property Location density" to "Property Location", baked in 0462053; tick `a4_lenv_0_public_house` relabelled "Bus stop" at 08:57 UTC, before her file of 09:15 UTC that says remove Public house: removed with the six, so her Bus stop tick is gone from the form; a separate Bus stop tick needs her yes). The live form row stays (phones with APK v27 use the built-in tree 17, the portal starts from it). Inspection bank v649 to v650 (dec11_merge_live.py: 26 added, 13 updated, 4 replaced by her 11 Dec wording, 4 patched, 3 carried; 1,290 to 1,316 keys), Valuation bank v34 to v35 (3 empty G5 keys, 18 live edits kept); backups `ss-dec05-before-20261212_125134.dump` and `..._125147.dump`; served banks equal the merged files. Portal build 0462053 (meta inspection 17, valuation 13; backup `portal-before-20261212_125225.tgz`). APK v27 arm64 `tool/phrase_audit/output/SurveyScriber-v27-arm64.apk` (35.0 MB, not committed; assets equal the repo, bundledVersion 17, Open in Google Maps / Edit on a computer / Remove from list inside). Live engine check: the 34 tests of the 11 Dec Inspection test file on the served v650 bank: 31 pass, 3 differ only in her own edits ("three-storey", "in the lounge"). Not checked: a real phone; a live mail (no SMTP sender or login given: the server now says it cannot send instead of "sent"); a live login test (no production password). |

## Second copy of the file (12 Dec 2026, "Surveyscriber Edit 11 Dec (1).docx"): two more points
| # | Her point | Done |
|---|---|---|
| 21 | Facilities and Local Environment move to the bottom of About Property | DONE: `tool/inspection_tree/dec12_edits.py` moves Road, Noisy Area before Facilities, Local Environment (list position and `order`), report ranks in `report_builder.dart` (Road 100, Noisy Area 110, Facilities 120, Local Environment 130); browser proof N01 + real PDF page |
| 22 | Remove from Local Environment what Noisy Area already has (Railway line, Busy road, Commercial premises, Industrial premises, Public house, School) | DONE: six ticks off the form only; rule `a4_lenv` keeps the ids so saved surveys still print; T3 test allows them (`removedFromForm`); browser proof N02/N03 |

Question 7 for the client: Noisy Area has no "Public house" tick; add one there? (default: not added.)
Tests: `client_edits_2026_12_11_test.dart` (3 tree/engine tests), `client_edits_2026_12_11_report_test.dart` (report order). Gate after the change: valuation 549, inspection 4,423 (+ the 3 known Nearby Trees failures), report_export 229, phrase_audit 7, tool 5, app/core/shared 353, other features 855, portal node tests 43. `bundledVersion` stays 17 (not released yet).
