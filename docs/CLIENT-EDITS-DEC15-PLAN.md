# Client edits of 15 December 2026: plan and progress

Source: three client files in `C:\Users\DELL\Downloads\`: `Surveyscriber Edit 15 Dec.docx` (Level 2, Valuation and Web Admin list, 3 screenshots), `Surveyscriber L3 Edit 15 Dec.docx` (answers to the Level 3 progress report), `FBS_Level_2_3_Inspection_Completeness_Guide.docx` (reminder content).
Started 20 December 2026. Branch `dec15-edits` (from `main` 616601c). Live now: bank Inspection v650 / Valuation v35 plus the 18 Dec Level 3 backend; APK v28 built, not yet on a phone.

## Rules (locked)

1. Only what the client wrote. No wording of our own: a sentence the client did not give stays BLOCKED until she gives it.
2. Level 2 reports must not change by accident. Every step that touches shared code keeps the phrase_audit and property_inspection golden tests green; where the output is meant to change, the changed sentences are listed in the step's result.
3. A step is DONE only when every item of "Done when" is checked and the result looked at (not "tests green" alone). No weaker check taken silently. Commit after each step (trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`), progress table updated.
4. Tests: the step's own tests per step, one full gate before release. No push, deploy or APK without the owner's go. Live bank edits are never overwritten (publish only unedited keys).
5. Auto-continue to the next step after a commit. Client-facing claims need a real flow run, not phrase checks alone.

## Root causes found (20 Dec 2026, checked in code and in the live 12 Dec tree v51 / 14 Dec bank dump)

| # | Client line | Cause |
|---|---|---|
| R1 | Garage "a detached." / Ceilings "missing lath" / F3 "paint, plaster and paper lining" / "many instances" | A ticked box prints the word from a fixed map in `inspection_verbatim_spec.dart` (`VerbatimToken.options`), not the label the client sees and edits in the portal. Ceilings: portal labels plasterboard / lath and plaster / concrete sit on ids the code prints as plaster / plasterboard / lath and plaster. Garage: live bank text is "incorporates a {H1_GARAGE_TYPE}." and the code word is "a detached". Dropdown words already follow the portal (`OptionLabels`); checkbox words do not. |
| R2 | Wood boring "no sentence generated" | Rule `f7_wb` needs all four blanks including the typed Location (`et_wb_location`); an empty blank drops the whole sentence. The client's sentence has no location clause. |
| R3 | Survey duration 22m for 2.5 h | `SurveyDurationTimer` saves its seconds only when the app pauses or the page goes away; export reads that saved value (`export_service.dart:379`), so it is stale while the page is alive. Also stops on every `inactive` event. |
| R4 | Booking "Property Type / Other" has no text box | Booking page has it since 7 Dec; the create-survey form (`create_survey_page.dart:480`) does not. |
| R5 | Valuation items under the "Valuation" heading | Valuation has its own tree and bank: its own "Property Inspection" section (42 screens, 28 without a Note field), Main Walls type is a single dropdown plus `et_thickness`, Chimney Stacks has no "Removed chimney or pots". |

## Steps (Phase A: approved 20 Dec)

Status values: TODO, DOING, DONE, BLOCKED (reason).

| Step | What | Status |
|---|---|---|
| C0 | Plan file, branch, memory entry | DONE |
| C1 | Wood boring sentence prints without a Location (R2) | DONE |
| C2 | Survey duration counted and saved correctly (R3) | DONE |
| C3 | Create-survey form: Property Type "Other" text box (R4) | DONE |
| C4 | Ticked-box words follow the portal labels (R1): Ceilings and Walls now, the rest per the client's answer | DONE |
| C5 | Valuation: Notes, Removed chimney or pots, Main Walls thickness removed: DONE. Not inspected and Main Walls multiple entry: BLOCKED on the client's answer (R5) | DONE |
| C6 | Gate, release notes (release itself waits for the owner's go) | DONE |
| C7 | Questions for the client as a Word file | DONE |

### C1: Wood boring without a Location
Files: `lib/features/property_inspection/domain/inspection_verbatim_spec.dart` (`VerbatimToken`, rule `f7_wb` ~8027, engine `_verbatimPhrases` ~14940), a test under `test/features/property_inspection/domain/`.
Change: a token can carry the words that belong to it (`before: ' in the '`); when the token is optional and empty, those words go too. `{WB_LOCATION}` becomes optional with `before: ' in the '`. Works on the live bank text as it is (no bank edit, so the client's edits are untouched).
Done when: severity + activity + parts ticked and no Location prints "...in parts of the staircase." with the rest of the sentence; with a Location it prints "...in parts of the staircase in the loft."; nothing ticked prints nothing; the existing f7 / verbatim / phrase_audit tests are green; the result sentence looked at.

### C2: Survey duration
Files: `lib/shared/presentation/widgets/survey_duration_timer.dart`, `export_service.dart:379` (read side), a widget test.
Rule (stated to the client): counts the time the survey is open on the phone with the app in front; a short `inactive` (camera, permission, notification shade) still counts; `paused` (locked, other app) does not. Saved every 30 s so an export reads a value at most 30 s old. Valuation uses the same widget.
Done when: fakeAsync test: 10 minutes of ticks leave a saved value within 30 s of 600 s without any pause event; an `inactive` then `resumed` does not lose time; `paused` stops counting; export reads the live value; looked at the number in the report meta.

### C3: Create-survey "Other"
Files: `lib/features/surveys/presentation/pages/create_survey_page.dart:466-485`, `create_survey_provider.dart`.
Change: same behaviour as the booking page (`create_booking_page.dart:537-545`, `_propertyTypeToSave`): "Other" shows a text box, the typed words are saved as the property type; empty text keeps "Other".
Done when: widget test: choose Other, box appears, typed text reaches the saved survey, switching away hides the box; booking page tests still green.

### C4: Ticked-box words follow the portal labels
Principle: what the client types as a label in the portal is what the report prints. Dropdowns already do this. Checkbox words come from `token.options`; the tree label wins when it says something different.
**Audit result (20 Dec, `docs/option-label-audit-2026-12-20.md`):** 1,953 rule options checked, 87 labels differ from the printed word in 32 rules; 80 of the 87 were changed in the tree after 25 Oct (the other 7 options are newer than that tree). The live bank (14 Dec) was edited to match those labels (for example Garage walls "constructed of {H1_WALLS}." with the label "single skin brick walls"; Decay "was noted {DECAY_LOCATIONS}." with "to floor timbers"), so the client wrote labels and bank sentences together expecting the label to print. Today those sentences print broken ("Decay was noted floor timbers."). Decision (revised after the first full test run): the label cannot win everywhere. In the live bank the client edited the sentence together with the label for most rules, but not always for the same reason: Garage walls "constructed of {H1_WALLS}." fits the label "single skin brick walls", while Windows "{A3_GLAZING} glazed units." needs the word "double" (the label "double glazing" is the form text) and Garage doors "fitted with {H1_DOOR_TYPE} door" breaks with either word. So label-follow is a per-token switch (`VerbatimToken.followLabel`, `FieldWords` in `field_words.dart`, Inspection engine only): ON for the three tokens of the client's complaints (Ceilings materials, Walls construction, Walls finish). Every other token keeps the rule's word until the client says which labels are sentence words; her list is `docs/option-label-audit-2026-12-20.md` (87 options, 32 rules) and goes into C7. A label that differs only in case, punctuation or a trailing "(s)" is the same words and never replaces the rule's word.
Sub-steps:
- C4a Audit (test `test/tool/option_label_audit_test.dart`, writes `docs/option-label-audit-2026-12-20.md`): every rule token option id, code word, tree label (bundled tree), "same after ignoring case, trailing "(s)" and punctuation" yes/no. Result decides C4b details; the count is written here.
- C4b Mechanism: `FieldLabels` read from the sections (like `OptionLabels.fromSections`); `InspectionPhraseEngine.withLabelsFrom` passes it; `_verbatimTokenItems` uses the label for an option id when it differs from the code word after normalising; Valuation `labelOverrides` still win; "Other" boxes untouched. Without labels (tests that build the engine bare) nothing changes.
- C4c Wire it where the app builds the engine for reports, desktop editing and Live Preview.
- C4d List of every sentence whose output changed (from the audit) for the client to approve; goldens updated only from a diff looked at.
Done when: Ceilings with "plasterboard" + "lath and plaster" ticked prints those words; Garage "a detached garage" label prints it; F3 "painted, rendered" print; a label equal to the code word prints as before; the audit list is in the repo; golden diff of Level 2 sentences looked at and every change is a label the client typed.

### C5: Valuation (own tree and bank)
Files: `assets/property_valuation/valuation_tree.json` (bundledVersion bump), `assets/property_valuation/phrase_texts.json`, `valuation_phrase_engine.dart`, tree script under `tool/valuation_tree/`, tests under `test/features/property_valuation/`.
- C5a Notes: a Note field on every Property Inspection screen that has none (28 of 42), same field as the screens that have one.
- C5b "Not inspected" on every Property Inspection screen: look first at how the screens that already have it print; if the client has given no sentence for the rest, the checkbox is built to print the existing Not inspected wording of that kind or the step is BLOCKED and the question goes to the client (no invented sentence).
- C5c Main Walls: construction type becomes multiple entry (checkboxes, "Other" with text), `et_thickness` removed; old saved single answers still print; sentence joins several types with "and".
- C5d Chimney Stacks: "Removed chimney or pots" with locations (front / rear / side / centre) and work (removed / altered / covered over with roofing), as the Inspection screen has it; wording of the first sentence from the client; the legal-adviser sentence only if the client says so (question).
Done when: per sub-step a test that fails before and passes after; old saved Valuation answers still print as before (golden of the valuation phrase tests green); real PDF of a Valuation survey with the new fields looked at page by page.

**C5 progress (20 Dec).** C5a Notes: `tool/valuation_tree/dec15_edits.py` adds one Notes box (`et_screen_notes`) to the 19 Property Inspection screens that had none (22 of 22 now have one); `ValuationPhraseEngine` prints it after the screen's sentences (the surveyor's own words, capital letter, full stop; a screen that holds others prints it once, last). C5d: the three fields of the Inspection "Removed pots" screen are on Chimney Stacks, held screen `activity_outside_property_chimney_removed_pots`, bank key `VB.activity_outside_property_chimney_removed_pots.E1L_REMOVED` with the client's first sentence only (no legal-adviser sentence: she did not write one). Valuation tree `bundledVersion` 13 -> 14 (before release: check the server for a published Valuation tree and republish it on base 14). Tests: `client_edits_2026_12_15_valuation_test.dart`, six older tests adapted (Notes is now the last field; Limitations has 12 fields; held-screen table has the new screen), all 557 valuation tests pass; real PDF looked at (`tmp/client-edits-2026-12-20/val_report/proof_notes_and_removed_pots.png`). C5b Not inspected: BLOCKED, the Valuation bank has no generic Not inspected sentence and the client gave none; question in C7. C5c: the Thickness box is removed from Main Walls (tree only: the description already drops an empty thickness; a survey with one typed still prints it). "Multiple entry" is BLOCKED: the form has no multi-select list and the sentences are built on one wall type; it is unclear whether she means several types on one entry or a second Main Walls entry, so it is a question in C7 and nothing is built.

### C6: Gate and release notes (20 Dec 2026)
Gate result (script `gate_c6.ps1`, Flutter `-j 1`, no backend part: backend untouched): core 376 pass; phrase_audit 7 pass (permutation audit: no new gaps); features 6,271 pass, 3 fail: the three Nearby Trees tests of `client_edits_2026_11_12_test.dart`, the same three that failed before this work; portal node tests 43 pass. The Valuation suite alone: 557 pass.
What ships (app v29, from branch `dec15-edits`): C1 to C5 above. Nothing in the backend.
Release order, each step only on the owner's go:
1. Valuation tree on the server: look for a published Valuation tree (`v2_tree_versions`, type valuation_v2). The bundled version is now 14; a published tree on base 13 is ignored by app v29. If the client has live tree edits there, republish them on base 14 from the new bundled tree (merge, do not overwrite her edits).
2. Valuation bank: one new key `VB.activity_outside_property_chimney_removed_pots.E1L_REMOVED` (text in `assets/property_valuation/phrase_texts.json`). Dump the live Valuation bank first, add only this key (unedited keys only; never overwrite the client's edits), publish.
3. Inspection bank: no change needed (C1 and C4 work on the live text as it is).
4. Push `dec15-edits`, merge to main, APK v29, one real phone test of: wood boring without a Location, a survey of more than 30 minutes (duration in the report), the create form "Other" box, Ceilings and Walls report words, a Valuation with Notes and Removed chimney or pots.
Known edge: a phone with no cached live bank (first start, offline) uses the bundled Inspection bank, which is older than the client's live edits of 28 sentences; label words and bundled sentences can then read doubled for the Ceilings and Walls descriptions. Phones cache the live bank after the first synchronisation.

### B9: Phase B gate and release notes (20 Dec 2026)
Gate (script `gate_b9.ps1`, whole Flutter suite with `-j 1`, backend jest, portal): core 378 pass; phrase_audit 7 pass; features 6,333 pass and 4 fail: the three known Nearby Trees tests and one test of this work (Level 2 titles in `level3_workflow_test.dart`, now expects the three shared headings), fixed and passing; backend jest 778 pass (6 skipped as before); portal 43 pass. Migration checked on a real Postgres 16.
Release order for everything of 20 Dec (Phase A and B), each step only on the owner's go:
1. Backup the live database (as on 18 Dec), then backend: scp `prisma/schema.prisma` and the migration `20261220120000_booking_override`, `surveyscriber-deploy` (applies it), swap the compiled `dist` files, md5 compare, restart. The app part of the booking override needs this; the old app works with the new server.
2. Inspection tree: fetch the live tree (v51 on 12 Dec, maybe newer), merge the client's portal edits since into the bundled tree, republish on base 18 (the Phase B fields and screens are in the bundled tree).
3. Inspection bank: the new keys only (F8_FAN_NONE, F8_CONDENSATION_NONE / NOTED, F6_NO_EXTRACTOR_FAN, F6_CONDENSATION_NONE / NOTED, G6_CHAMBER_NOT_FOUND, G6_SVP_NOT_INSPECTED, F3_NO_CONDENSATION), nothing existing is overwritten.
4. Valuation tree: base 14 republish if a published one exists; Valuation bank: the one new Removed pots key and five empty keys, new keys only.
5. `completeness_prompts` bank v2 (the guide).
6. Push `dec15-edits`, merge to main, APK v29. Phone test: booking outside working hours (Book anyway), signature name, a Level 2 report with the three headings, Kitchen and Bathroom No Fan Installed, Drainage and Condensation options, Fireplaces tiles, Ceilings and Walls words, wood boring without a Location, survey duration over 30 minutes, the reminder card with the guide text, a Valuation with Notes and Removed chimney or pots.
Known edge: a first start with no internet uses the bundled banks (older than the client's live edits of 28 sentences).

### C7: Questions for the client
One Word file (`docs/client-edits-dec15/SurveyScriber_Dec15_Done_and_Questions_20Dec2026.docx`, built by `tmp/docx-build/make_dec15_questions.js`, 7 pages: done list, 10 questions, Appendix of the 87 labels), short, from the "not clear" list of 20 Dec: Valuation "Add concrete to type" (which field), Internal alterations final wording, Garage (which of the two screens stays, where single/double goes), offline-open (which button), the unanswered lines of the Level 3 answers (Keep / "." / RICS review / sign-off), the three "Home Survey" sentences in a Level 3 report, cause wording of AI versus "no invented causes", the structured limitation record of the guide, the survey-duration rule of C2, the Valuation "Not inspected" wording, the legal-adviser sentence of C5d.

## Phase B (started 20 Dec 2026 on the owner's go: "phase B shuru karo")

Same rules as Phase A. The Inspection tree changes in B1 to B3, so `InspectionRepository.bundledVersion` goes 17 -> 18 once (B1). Before release: fetch the live Inspection tree (v51 on 12 Dec, maybe newer), merge the client's portal edits since then into the bundled tree, republish on base 18 (a published tree on base 17 is ignored by app v29).

| Step | What | Status |
|---|---|---|
| B0 | Phase B steps in this file, facts below | DONE |
| B1 | Extractor fan, Kitchen and Bathroom: "No Fan Installed" option and sentence, Condensation noted / No condensation noted (client wording) | DONE |
| B2 | Drainage "Inspection chamber not found" (before Not inspected), Soil and vent pipe "S/V not inspected", Walls and Partitions "No condensation found" | DONE |
| B3 | Fireplaces: Blocked Fireplace, Removed CB, Boiler Flue back under the Fireplaces group | DONE |
| B4 | Signature line "Unknown (Surveyor) - date - Role": default name from the profile, roles Surveyor / Inspector / Other | DONE |
| B5 | Booking: override of double booking and of outside working hours | DONE |
| B6 | Level 3: the three renamed headings on Level 2 as well, headings from the report tree (not the bundled Level 3 file) | DONE (headings; Level 3 order question open) |
| B7 | FBS guide as `completeness_prompts` content (bank data) | DONE (screens mapped by us) |
| B8 | Open risers sentence: NOT built, question (below) | BLOCKED |
| B9 | Gate, release notes | DONE |

Facts found (20 Dec): 
- B1: Bathroom `actv_status` has Working extractor fan / Fan not working (rules f8_fan_ok, f8_fan_bad); Kitchen is `actv_extractor` Operating / Not operating on Built In Fittings (rule f6_extractor, sentence "The kitchen extractor fan was {EXTRACTOR_STATE}"), so the new option needs `unlessField` on that rule. The Built In Fittings rules also run in Valuation: each new rule needs a Valuation bank key (empty text = off; the Valuation form has no extractor).
- B2: Drainage `activity_services_drainage` has `cb_dr_not_inspected` (sentence "Inspection chamber not inspected: ...") and `cb_dr_svp` with its location and type fields; Condensation `activity_in_side_property_wap_repair_condensation` has rooms and a priority dropdown only.
- B3: in the 25 Oct tree the three screens sat directly under F5; since 20 Nov under the Repairs group (`group_repairs_71`). Tree only (parentId): bank keys follow the screen ids.
- B4: the line is the signature block of the report (`report_data_service.dart:293` prints `Unknown` when the signer has no name); the role list today is Surveyor, Client, Witness, Inspector, Property Owner, Tenant, Contractor.
- B4 done: the signature page starts with the logged-in user's name (profile) and role Surveyor; the role list is Surveyor, Inspector, Other, then Client, Witness, Property Owner, Tenant, Contractor (the others stay: the client wrote only the first three). Older signatures with no name still print `Unknown`.
- B5: `scheduling.service.ts:640-690` throws 400 for working hours and for overlap; the database has a partial unique index on (surveyor, date, start time) for live bookings (migration 20260108000000 and 20261105090000).
- B5 done (20 Dec): the server still refuses a booking outside working hours or over another booking, now with `error: BOOKING_OVERRIDABLE` and the reasons (`details.reasons` WORKING_HOURS, OVERLAP) in one message; the same booking sent with `allowOverride: true` is made and marked `bookings.overridden`. Migration `20261220120000_booking_override` (column + the partial unique index now leaves marked bookings out); verified on a real Postgres 16: a normal second booking at the same start is rejected, marked ones are allowed. The day marked not available, a past date and an end before the start stay refused. Update (moving a booking onto another one) has the same override. App: `ValidationException.code` carries the server's `error`; the booking form asks "Book anyway?" (Change the time / Book anyway). Mixed fleet: old app + new server shows the same message as before; new app + old server gets no code, so no question. DEPLOY: backend + migration (needs the owner's go); the app part alone does nothing until then.
- B6 done (20 Dec): the three headings are now titles of the Inspection tree sections (G "Services and installations", H "External grounds and structures", I "Legal and documentary enquiries"), so Level 2 and Level 3 print the same words and the web admin can change them; `level3_report_structure.json` no longer renames, it only orders. The Level 3 section ORDER is still its own (A D E H F G R I J K O): her answer says both levels keep the same structure, so whether Level 3 should use the Level 2 order is a question for the client (added to the questions list); the whole-survey related-defects summary (her AC10 wording) is not built: it is a new AI feature and needs her answers on causes first.
- B7 done (20 Dec): `tool/completeness/build_prompts.py` builds `assets/property_inspection/completeness_prompts.json` from the client's guide: 34 tree ids x Level 2 and Level 3 (68 keys), her words only split (one reminder per item or sentence); Level 3 holds the Level 2 reminders plus the additional depth (the bank replaces, not adds, per level). The old example of the specification (Roof Structure) is replaced by the guide's E1. The map guide section -> tree group or screen is OUR choice (`docs/completeness-prompts-mapping.md`): A Construction, B Ground, C the three Limitations screens, D1-D8 Outside groups E1-E8, E1-E8 Inside groups F1-F8, F -> J1 Risk To Building, G1-G6 Services groups, H -> H2 Other, I -> H1 Garage and the Large Outbuilding group, J -> the two Communal Area screens and G7 Common Services. Not mapped: guide sections 4 (cross-element prompts), 5 (limitation record) and 6 (Level 3 depth prompts): they are not per element. RELEASE: publish the new bank as completeness_prompts v2 (the live v1 is the old example; there is no portal tab, so nothing of hers is overwritten).
- B8: the open risers sentence already exists: screen "Open Threads" (`cb_open_threads`, "Open risers (no handrails)") sits beside "Rocking Handrails" under Woodwork, with the sentence the client pasted (bundled bank; her live bank has her later rewording "Open Risers: The staircase incorporates open risers..."). It is unclear what she asks us to add, so nothing is built; question for her.

## Phase C (21 Dec 2026, owner: "do everything that needs no client answer, and make an evidence document")

Rule: only items where the client has already given the instruction or the work needs no wording of ours. Everything else stays a question in the client document.

| Step | What | Status |
|---|---|---|
| E0 | Sort every line of the three files: done / already existed / built now / needs her answer | DONE (table in the evidence document) |
| E1 | Level 3 report uses the Level 2 section order (her words: "Both survey levels must retain the same report structure, report tree") | DONE: it already did (`_inspectionSectionOrder` of Level 2 and `level3_report_structure.json` are both A D E H F G R I J K O); now pinned by a test, so the earlier "order question" is closed |
| E2 | Portal tab "Inspection reminders" (her answer: "YES, add to WebAdmin") | DONE locally: page + logic + 24 new node tests (67 pass); DOM run only against a fake DOM, not in a browser; deploy.sh copies the seed; not deployed |
| E3 | Offline queue for the Level 3 AI commentary (her answer: "YES - build an offline queue") | DONE locally: queue kept on the phone, sent when the connection returns, result waits for review; 17 new tests + 2 card tests |
| E4 | Open risers: show that the sentence already exists beside Rocking Handrails (evidence from the engine, nothing built) | DONE: screen "Open Threads" (tick "Open risers (no handrails)") prints her sentence word for word after the heading; heading "No handrails:" vs her "No handrail:" is a question |
| E5 | Evidence document (Word): done now / done before / what we understood / what she did not explain | DONE (29 pages): `docs/client-edits-dec15/SurveyScriber_Dec15_Status_and_Evidence_21Dec2026.docx`; all 48 lines of her three files with status and proof, 17 questions, appendices A to D; her sentences compared word for word by a program (9 identical, risers differs in heading, wood boring identical from "The extent"); replaces the 20 Dec list |
| E6 | Own tests per step, then one full gate | gate result in the commit that adds the document |

Not buildable without her: the 45 plural sentences (wording is ours until she approves), the 31 with no count (she said "in some of these"), Garage, Internal alterations, Valuation concrete / Not inspected, Main Walls multiple entry, Valuation hidden items, the guide's sections 4 to 6, the related-defects AI summary (needs her causes answer). The create form's Property Type is not stored anywhere (the survey has no such field and the database has no column): adding one is a schema change and a product decision, so it is a question.

## RELEASED 21 December 2026 (owner: "release shuru karo")

Everything of Phase A, B and C, in this order (server date 07:05 to 07:25 UTC):
1. Full database backup: `~/deploy-backups/ss-dec21-release-before-20261221_070708.dump` (81.6 MB, 402 entries; 48 surveys, 27 bookings). Old schema in `ss-dec21-schema.prisma.before`, old compiled files in `ss-dec21-olddist`, portal in `portal-before-20261221.tgz`; every bank/tree publish took its own `v2_tree_versions` + `config_versions` dump (`ss-dec05-before-20261221_07*.dump`).
2. Backend: schema + migration `20261220120000_booking_override` copied by scp, `surveyscriber-deploy` applied it (build step EACCES as before, dist left intact: verified by md5), then the two changed compiled files (`scheduling.service.js`, `dto/booking.dto.js`, line endings made LF) swapped by hand. Every live dist file now equals the local build (CR ignored) except `section-enhance.fixtures.js`, which is a test fixture and was never deployed. Restart, health ok, `POST /scheduling/bookings` without login 401. Database: column `bookings.overridden`, partial unique index `... WHERE status <> 'CANCELLED' AND NOT overridden`, 27 bookings, 0 overridden.
3. Banks (merge = live + only the keys the live bank lacks; her edits untouched): Inspection v702 -> v703 (+9 keys, 1,325), Valuation v37 -> v38 (+6 keys: 5 empty, 1 Removed pots), `completeness_prompts` v1 -> v2 (68 keys, the guide). Served banks equal the published files.
4. Trees (our change applied to her live tree by `tmp/client-edits-2026-12-21-release/treemerge.py`, checked both ways: live -> merged = exactly our change; our built-in tree -> merged = exactly her edits): Inspection v70 (base 17) -> v71 (base 18), Valuation v1 (base 13) -> v2 (base 14). Her edits since 12 Dec (titles, labels, the removed `et_wb_location` box, two Valuation labels) are kept. Served trees equal the merged files.
5. Portal: `deploy.sh`, build 7186bc5 (page "Inspection reminders", tree meta 18 / 14).
6. Pushed: origin main 616601c..7186bc5 (fast-forward, 21 commits). APK v29: `tool/phrase_audit/output/SurveyScriber-v29-arm64.apk`, 35,189,385 bytes, sha256 `f252fc909e2c02b3d49971bdfe28cca5fa652218ff287f055a24a86bf2f25e93`, debug-signed like v27/v28; its assets equal the repo and its code holds the new strings (checked).
Not done: a real phone test (booking Book anyway, signature, headings, No Fan Installed, Fireplaces, Ceilings and Walls words, wood boring, duration over 30 minutes, reminders card, Valuation Notes / Removed pots, offline queue). Gemini key still refused (AI off).
**Gap to know:** a published tree is used only by the app whose built-in version equals its base. Phones on v27 or v28 (Inspection 17, Valuation 13) now use their built-in forms, without her portal edits since 12 Dec, until v29 is installed. v29 uses her merged tree.
Rollback: backend `cp ~/deploy-backups/ss-dec21-olddist/...` back + restart (the new column and index are harmless to the old code; the old unique index would need the old migration reversed by hand); banks and trees: publish the previous version again as the next version (the dumps above hold them); portal: untar `portal-before-20261221.tgz`.

## Not ours

Gemini key on the server is refused by Google (403): the desktop editor "Suggest wording" and every AI feature stay off until the owner puts a working key in the server `.env` and restarts.
