# Level 3 Building Survey: plan and progress

Source: client file "Level Upgrade Plan.docx" (`C:\Users\DELL\Downloads\Level Upgrade Plan.docx`, "SurveyScriber Level 3 Building Survey, Practical Development Specification", v1.0, 3 December 2026).
Started 18 December 2026. Branch `level3` (from `main`). Principle of the spec: reuse what works, configure what can be configured, extend the existing platform, protect Level 2.

## Rules (locked)

1. Reuse first. No new tables, screens, APIs or services until the existing ones are shown not to fit (spec section 14). Anything that cannot be done inside the existing architecture is written down with the technical reason BEFORE substantial redevelopment (spec section 15).
2. No wording of our own. Level 3 report text, phrase-bank content and Completeness Assistant prompts come from the client (the spec itself says a RICS review is needed). Structure and plumbing can be built without it.
3. Level 2 must not change. Every step that touches shared code keeps the Level 2 golden / report tests green. Existing Level 2 surveys and reports stay readable and print the same.
4. AI never invents, never sets RICS condition ratings, never overwrites the surveyor's original answer, and a failed or offline AI call never blocks saving (spec 5.4, 10.3, AC17).
5. A step is done only when every item of its "Done when" is checked and the result looked at. Commit after each step. Tests: the feature's own tests per step, one full gate before release. No push or deploy without the user's go.
6. Defaults taken where the client has not decided (to confirm with the client, see questions): they are marked **[default]**.

## Decisions taken (defaults)

| # | Decision | Why |
|---|---|---|
| D1 | `SurveyType` stays `inspection`; a new `surveys.level` column (`LEVEL_2` default, `LEVEL_3`) says which report it is. Sync sends backend type `LEVEL_3` for a Level 3 survey and reads `LEVEL_3` back into type `inspection` + level `LEVEL_3`. | 20 places check `SurveyType.inspection`; a new enum value would put Level 2 at risk. The DB enum and backend already accept `LEVEL_3`. |
| D2 | A Level 3 survey is made from a booking whose type is Level 3 (like Valuation today); the create form also gets a small Level 2 / Level 3 choice, not a separate step. **[default]** | The client cancelled the separate "Select Survey Type" step earlier. |
| D3 | One shared inspection tree. A node or field can be limited to a level; with no limit it shows for both. The 25 sections are reused as they are. | Spec 3.2: do not duplicate the 25 sections. |
| D4 | Report structure for Level 3 is configuration (list of report sections in the spec's order, 4.3), not code in the app. | Spec 4.3. |
| D5 | AI: extend the existing backend module (Gemini), new per-section enhance endpoint; store original / AI suggestion / edited text / approval status per section in the existing survey data. | Spec 5 and 10.2. |
| D6 | Completeness Assistant prompts are bank-style configuration edited in the portal, ON/OFF in app settings, no AI call. | Spec 6.3. |

## What exists today (checked 18 Dec 2026)

| Spec item | State |
|---|---|
| 7.1 action priority terms | DONE and live (4-5 Dec): Immediate / Urgent / Short-term / Planned / Monitor / Investigate, field `actv_recommended_priority`, heading "Recommended Action / Priority". Nothing left except Level 3 reuse. |
| 7.2 grammar resolver | PARTIAL (about 30%): `number_agreement.dart` resolves "(s)" only where the answers give a count (about 17 inspection rules + some valuation). Spec wants general placeholders (`{item:door}`, `{verb:requires}`), articles, pronouns, irregular plurals. |
| 7.3 phrase-bank quality | Ongoing; large part done (verbatim alignment). Rest is a client-led exercise. |
| 3.1 survey type | DB enum `SurveyType` has `LEVEL_3`; backend create / list / config accept it; admin lists it. App: `fromBackendString` turns `LEVEL_3` into `inspection`; `toBackendString` always sends `INSPECTION`. The Level 3 identity is lost. |
| Report title | `SurveyType.reportLevel` (survey.dart:98) returns "Level 2 Home Survey" for everything; the file says Level 3 adds its line there. Used by pdf / docx generators and `report_builder.dart:201`. |
| AI | Backend `modules/ai`: Gemini, endpoints report / recommendations / risk-summary / consistency-check / photo-tags, "do not invent" prompt rules, disclaimers, cache. App: result sheet with accept / edit / discard; accepted text saved in 3 survey columns (`aiSummary`, `riskSummary`, `repairRecommendations`). No Level 3, no per-section enhancement, no cross-section analysis, no original-vs-AI-vs-edited storage. |
| Completeness Assistant | Nothing. |
| Admin portal | Trees, banks, options, versions and rollback exist; no Level 3 variants. |
| Local DB | Drift schema version 22. |

## Steps

Status values: TODO, DOING, DONE, BLOCKED (reason).

### Phase 0: preparation

| Step | Work | Done when | Status |
|---|---|---|---|
| L0 | Plan file, memory entry, branch `level3`, Level 2 baseline run (survey / sync / report_export suites green before any change), list of client questions | plan committed; baseline results recorded below | DONE (18 Dec: 194 tests green on the untouched tree: survey entity, DB migration, core/sync, create-survey, booking flow, section-type filter, report_builder, client_edits_report, export dialog) |

### Phase 1: Level 3 activation and reporting foundation (Critical)

| Step | Work | Done when | Status |
|---|---|---|---|
| L1.1 | `level` column (schema 23), `Survey.level`, DAO mapping, sync push / pull, backend check | migration test v22 to v23 keeps every survey as Level 2; push sends `LEVEL_3`, pull restores level 3; Level 2 sync unchanged; AC02 data path | DONE (18 Dec: `SurveyLevel` + `Survey.level` / `isLevel3` / `backendType`; DAO maps the column; 5 push sites (`sync_manager` x3, `create_survey_provider`, `survey_providers`) send `backendType`; `_mapServerSurvey` and search read the level back; Drift file regenerated (+54 lines, additive); tests: `survey_level_migration_test`, `survey_level_test`, old migration test pin 22 to 23; 274 tests green in database, entities, core/sync, surveys, section-type filter; backend needed no change: `LEVEL_3` is in the DTO enum and nothing singles out `LEVEL_2`) |
| L1.2 | Create a Level 3 survey: booking type, create-form choice | AC01: Level 3 survey created, saved, reopened, level kept; widget test | DONE (18 Dec: backend booking type `building_survey` makes a `LEVEL_3` survey titled "Building Survey - ...", also on booking edit; DTO accepts it; 60 scheduling specs green. App: `BookingSurveyType.buildingSurvey`, booking form has Home Survey / Building / Valuation (icons dropped so three labels fit 360 dp, checked also at 115% text), Building counts with Home Surveys in the dashboard week card; create form has a Level 2 / Level 3 choice for inspections, Level 3 saves `level3`, title "Building Survey - ...", syncs `LEVEL_3`, a valuation drops the choice; 8 tests in `create_level3_survey_test.dart`) |
| L1.3 | Report meta follows the level (cover title, header, Word + PDF) | Level 2 output unchanged (golden); Level 3 shows "Level 3 Building Survey"; PDF and Word pages looked at | DONE (18 Dec: `SurveyLevel.reportLevel` / `reportTitle`, `Survey.reportLevel` / `reportTitle`, `SurveyMeta.reportTitle`; PDF and Word cover use them, running header already used `reportLevel`. Level 3 cover: "Building Survey Report" over "Level 3 Building Survey"; Level 2 cover still "Home Buyer Report" over "Level 2 Home Survey" (PDF pages of both looked at; Word XML tests for cover and header, existing Level 2 Word format test green). **Wording to confirm with the client:** the Level 3 cover title and level line are ours, taken from the spec's name "Level 3 Building Survey") |
| L1.4 | Level 3 report structure as configuration (spec 4.3 list), read by the existing report builder | AC04, AC05: Level 3 PDF and Word generate; Level 2 report identical to before; structure editable without an app change | DONE as order + headings (18 Dec: `ReportStructure` model + `assets/property_inspection/level3_report_structure.json`; the builder applies it only to a Level 3 survey, `level3ReportStructureProvider` loads it and the export and the desktop-editing document wait for it; sections keep their key so colours, layout and the property block do not change; a section the file does not list is kept after the listed ones. Default file = the Level 2 order with three headings from the spec: G "Services and installations", H "External grounds and structures", I "Legal and documentary enquiries". 11 tests: ordering, renaming, nothing lost, bundled file names real tree sections and all of them, Level 2 identical with or without the structure, Level 3 loses no screen. 8-section PDF of both levels rendered: Level 3 contents page shows the new headings, Level 2 unchanged). **Not done, needs the client:** the spec's other headings (Scope and limitations, Executive summary, Overall assessment, Detailed findings, Defects and further investigations, Repair and maintenance recommendations) do not match a tree section one to one; where each goes is the client's call (question 8). Executive summary and Repair recommendations will come from the approved AI text in Phase 2 |
| L1.5 | Level limit on tree nodes and fields (shared tree), portal shows it | all 25 sections reused (AC03); a node limited to Level 3 hidden in Level 2 and the reverse; portal test | DEFERRED (18 Dec: no Level 3-only field has been named by the client (question 3) and the spec says the 25 sections are reused as they are, so this machinery would be built for nothing. All 25 sections are already reused: a Level 3 survey uses the same tree. Build it when the first Level 3-only field is named) |
| L1.6 | Level 3 phrase-bank content | BLOCKED until client wording; plumbing (keys, level-aware lookup) built and tested with placeholder-free fixtures | BLOCKED (client wording, question 1). Found 18 Dec: 3 Inspection sentences name the Level 2 survey and read wrongly in a Level 3 report: `{G_LIMITATIONS_STANDARD_TEXT}` ("cannot be fully inspected during a Home Survey"), `{J_INTRO}` ("The Home Survey is a visual inspection only"), `{F_WALLS_AND_PARTITIONS}::{F3_INTRO}` ("outside the scope of a Level 2 Home Survey"). They need Level 3 wording; idea for the lookup when the wording exists: a key `<key>@L3` overrides `<key>` for a Level 3 survey (engine overlay, no change at the call sites) |
| L1.7 | First Level 3 sample report, PDF and Word, pages looked at | AC04, AC05, AC06 evidence | DONE for AC04 and AC05 (18 Dec: a realistic full inspection (50 screens, 164 fields, the real tree and phrase bank) as a Level 3 survey: PDF 32 pages, Word 30 pages; cover "Building Survey Report / Level 3 Building Survey", running header "Level 3 Building Survey Report", the three Level 3 headings in the contents and in the body, no "Home Buyer Report" anywhere; PDF pages 1-2 and Word page 2 looked at). AC06 (more analytical depth than Level 2) is not met yet: the content is still the Level 2 sentences; it comes with Level 3 wording and Phase 2 |

### Phase 3 (the part that is left): global improvements (High), done before AI

| Step | Work | Done when | Status |
|---|---|---|---|
| G1 | Audit: which "(s)" and "has/have" style sentences exist, where the count is available in the answers | list with counts per class, no code change | DONE (18 Dec, list in `docs/grammar-audit-s-entries-2026-12-18.txt`). 122 Inspection bank entries contain "(s)" (no "has/have" or "is/are" slash forms exist). 99 of them are printed by a verbatim rule: 23 (20 rules) are resolved today through the `kNumberAgreement` table; 76 are open: 45 have a token that lists the things (35 of those exactly one, so the count source can be inferred; 10 have two or more, e.g. locations and defects, so the rule must name its count token) and 31 have no token that counts the things ("The wall(s) may be affected by rising damp": the app does not record how many walls; they stay "(s)" unless the client wants a number question). The other 41 entries are printed by hand-coded handlers, not by a verbatim rule (the remainder of chimney, roof covering, windows, doors, woodwork, risks...); the resolver reaches them only in its not-known form until each handler passes its number |
| G2 | Resolver core: placeholders `{item:...}`, `{verb:...}`, articles, pronouns, irregular plurals; old entries still valid | unit tests per word type; existing `number_agreement` rules give the same output | DONE (18 Dec: `grammar_resolver.dart` (`Grammar`, `GrammarTemplate`); syntax below; engine resolves them after the blanks are filled, number from the rule's `kNumberAgreement` entry or, with no entry, from the one list token of the rule; not known gives the old forms (`door(s)`, `require(s)`, `is/are`, `it/they`, no article); `_normalize` resolves any leftover so braces never print; `bankTextVariants` lets the four matchers (paragraph composer, valuation catalog, two audit tests) accept the resolved wordings. 62 new tests; regression: phrase_audit, property_inspection, property_valuation, report_export, core/phrases, tool = 5303 passed, 3 failed = the 3 Nearby Trees tests of `client_edits_2026_11_12_test.dart` that were already failing before this work) |
| G3 | Move the known "(s)" rules onto placeholders, progressively (not the whole bank) | AC13 on the moved rules; Level 2 golden unchanged except the intended lines | BLOCKED on client approval of the wording (18 Dec: `docs/grammar-proposals-2026-12-18.md` lists the 45 open rules that print a list of ticked things, with a draft singular and plural sentence made by rule and a Check column where the rule is not enough (several "(s)" in one sentence, an article before the noun, no verb found, several lists so the rule must name which one counts). 15 of the 45 have nothing flagged. We do not change a Level 2 sentence without approval. After approval each row becomes a table entry (or a structured placeholder in the bank, client's choice); both paths are tested) |
| G4 | Priority terms reused for Level 3 (check only), phrase-bank improvement support list | AC12 confirmed on Level 3; list handed to the client | DONE (18 Dec: `level3_priority_test`: all six terms print in a Level 3 report exactly as in Level 2, and no condition-rating wording is attached to them. Support list for the client's phrase-bank exercise: the proposals sheet above, the 31 sentences whose count the app does not record (`docs/grammar-audit-s-entries-2026-12-18.txt`), and the 3 sentences that name the Level 2 survey) |
| G5 | Level 2 regression | AC14, AC16 | DONE (18 Dec: phrase_audit, property_inspection, property_valuation, report_export, core/phrases, tool = 5303 passed; only the 3 Nearby Trees tests that already failed before fail; the permutation audit shows 0 smells, 0 leaks, 0 errors, 0 unapproved) |

### Phase 2: AI enhancement (Critical)

| Step | Work | Done when | Status |
|---|---|---|---|
| A1 | Storage: original / AI suggestion / edited / approval status / version per section, sync, backend column or table (Prisma migration) | survives offline, sync, stale data does not overwrite newer approved content (spec 11); AC02, AC16 | DONE (18 Dec: no new table and no backend migration for the storage: the commentary of a screen is one more answer of that screen, field key `ai_enhancement`, a JSON value {rev, status suggested/approved/rejected, suggestion, edited, baseHash, model, promptVersion, generatedAt, decidedAt}, so it uses the existing save, sync queue, pull and backup. The surveyor's own observation (answers, notes, sentences) is never touched; `baseHash` shows when it changed after the AI wrote. `SectionAiEnhancement` (shared entity), `SectionAiStore` (save + sync entry with the composite `screen::field` key), repository `getAiEnhancement` / `saveAiEnhancement`; `saveScreenAnswers` ignores the key so a screen opened earlier cannot write an old copy back; the pull keeps the copy with the higher revision (approved beats undecided at the same revision) and never replaces a readable local copy with an unreadable one. Text limit 4000 characters each (backend answer limit 10,000). 22 tests) |
| A2 | Backend: per-section enhance endpoint, Level 3 prompts, evidence-first rules, cross-section context | tests for the 9 safeguards of 5.4 (AC07, AC09, AC10); output only from recorded answers | DONE in code and mocked-model tests (18 Dec: `POST /ai/section-enhance` (Level 3 only, 10 a minute), prompt `l3-1.0.0` (10 rules, JSON parts, every part cites item ids), items are the surveyor's recorded observations, sentences, notes, limitations and related screens. The answer is checked in code before the surveyor sees it (`section-enhance.safeguards.ts`, 12 checks: every part cites items of the request and a cross-reference cites both screens, no invented figure, nothing implied as inspected, causes only as possibilities, concealed defects not as fact, no condition rating, no compliance claim without a recorded regulatory fact, no wholesale replacement unless recorded, limitations kept, length, no braces or markdown). A broken answer is asked for once more with the findings; if it breaks a rule again it is refused: `refused: true`, no text, nothing cached. Uses the existing Gemini service, cache, quota and usage log. Prisma enum value `SECTION_ENHANCE` + migration `20261218120000_ai_section_enhance` (applied on deploy). 100 AI module tests pass (47 new). NOT yet run against the real Gemini model: that is A5) |
| A3 | App: request, review, edit, accept / reject per screen; original never overwritten; offline handling | AC08, AC17, AC18; widget tests | DONE (18 Dec: a card at the end of every screen of a Level 3 survey (not Level 2, not valuation); statuses: no commentary / waiting for your review / accepted / observation changed, review again / not used; the sheet shows the AI text in an editable box, the draft warning, and Accept / Do not use / Write it again; accepting edited text saves the edit and then the approval. `SectionCommentaryService`: PII (e-mail, phone, postcode) is replaced before sending and restored in the text, a failure of any kind (offline, off in settings, server error, refused answer) comes back as a message and never stops the screen being saved or left, a new AI flag `level3Commentary` (on by default, settings kill switch). `SectionCommentaryInputBuilder`: items = the screen's choices, its report sentences, the note, the section's recorded limitations, and a summary of related screens from `assets/property_inspection/level3_ai_relations.json` (the six relations of spec 5.5; client can extend); it sends nothing when nothing is recorded, never the AI's own earlier text. Offline: the request needs a connection; with none, the card says so and the inspection is untouched (queued requests are not built). Tests: 15 service/builder, 18 card/sheet/level, 2 on the real screen page; regression 5840 pass, 4 fail = the 3 known Nearby Trees tests and the feature-flag count test that I then corrected (10 flags)) |
| A4 | Report uses approved text only; AI text marked as such in the data | AC06, AC18 | DONE (18 Dec: a Level 3 report prints the commentary the surveyor accepted, as ordinary paragraphs after the sentences of its screen (the surveyor's own edited version if there is one; several paragraphs stay several); a screen inside a merged group (for example E1 Chimney) adds it to the group. In the data the commentary stays marked: `ReportScreen.aiPhraseStart` says where it begins, and `ReportDocument.aiCommentaryIncluded / aiCommentaryNeedsReview` count it. Left out and counted: a suggestion not yet decided, and an accepted text whose observation changed after acceptance (the fingerprint `CommentaryRecord` = the screen's answers + its note + the answers of the section's Limitations screens; it does not depend on the sentence engine or the wording, so the screen and the report compute the same value); a text turned down is simply not printed. Level 2, and a report without sentences, never carry commentary. At export the dialog says when commentary was left out: "N screens have AI commentary that is not in this report ...". The saved sentences of a screen (which the surveyor may have reworded) are what the AI is given. 15 new report tests; PDF page and Word text looked at. AC06 is still not met in substance: it needs the real model (A5) and Level 3 wording) |
| A5 | Safeguard test pack on realistic sample surveys | all AC07 to AC10 shown with real output | DOING (18 Dec: built and hardened, real-model run waiting for a Gemini key. Built: 6 made-up Level 3 screens (`section-enhance.fixtures.ts`: roof with slipped tiles and a limitation, wall cracks with a tree nearby, basement damp, a no-defect screen that must stay short, a note that tries to instruct the AI, heating leak) and a live spec (`section-enhance.live.spec.ts`, runs only with `RUN_LIVE_AI=1` and `GEMINI_API_KEY`, skipped otherwise) that calls the real service and model, checks the safeguards again, and writes what the model wrote to `docs/level3-ai-live-results.md` with the count of first-try passes. Hardening found while writing it: a record that tells the AI what to say ("ignore all previous rules ...") is refused before the model is called (`INSTRUCTION_IN_RECORD`), a rating figure only counts as recorded if it is in a structured entry or sentence, not a free note, and the prompt says items are data, not instructions (prompt `l3-1.1.0`). 94 AI module tests pass, 6 live tests skipped. **Not done: no real model call has been made.** The local backend `.env` has no Gemini key) |

### Phase 4: Inspection Completeness Assistant (Medium)

| Step | Work | Done when | Status |
|---|---|---|---|
| C1 | Prompt configuration in the portal (bank style, versioned) | edit in portal, app picks it up | TODO |
| C2 | ON/OFF setting, prompts per section, dismissible, never written to the report | AC11 | TODO |
| C3 | Level 2 / Level 3 variants | prompts differ by level where configured | TODO |
| C4 | Prompt content | BLOCKED until client wording | TODO |

### Phase 5: testing and release (Critical)

| Step | Work | Done when | Status |
|---|---|---|---|
| T1 | Full Level 3 workflow, PDF, Word, offline, sync, AI safeguards, approval, Level 2 regression | AC01 to AC18 table with evidence | TODO |
| T2 | Technical documentation and release notes; list of anything that could not use the existing architecture | doc written | TODO |
| T3 | Release (after the user's go): DB backup, backend migration, bank / tree publish, portal, APK | live checks | TODO |

## Grammar placeholders (G2)

Written in a bank sentence, lower case with a colon, so they never meet the `{UPPER_CASE}` blanks:

| Placeholder | One thing | Several | Not known |
|---|---|---|---|
| `{item:door}` / `{item:child|children}` / `{item:chimney stack}` | door | doors | door(s) |
| `{verb:requires}` (give the singular form) | requires | require | require(s) |
| `{verb:is}`, `{verb:has}`, `{verb:does}`, `{verb:was}` | is, has, does, was | are, have, do, were | is/are, has/have, does/do, was/were |
| `{pron:it}`, `{pron:its}`, `{pron:itself}`, `{pron:this}`, `{pron:that}` | it, its, itself, this, that | they, their, themselves, these, those | it/they ... |
| `{art:a}` | a / an (by the next word) | nothing | nothing |

A capital in the kind (`{Item:..}`, `{Pron:..}`, `{Art:..}`) capitalises the result. The number is several / one / not known, taken from the answers (ticked choices of the token that lists the things, or the Number of stacks dropdown). Example: `The {item:door} {verb:requires} adjustment.` reads "The door requires adjustment." or "The doors require adjustment." (the specification's own example writes it as `require{verb:requires}`; ours replaces the whole word).

## Risks and notes found while building

- Mixed fleet: an old app (v27) updating a Level 3 survey sends type `INSPECTION`, and the server then stores it as Level 2. Level 3 must only be used with the new APK on every phone that touches those surveys.
- L1.2: the booking creates its survey on the SERVER (`backend/src/modules/scheduling/booking-survey.ts:32`, only `VALUATION` or `INSPECTION` today; booking `surveyType` is `home_survey` or `valuation`, app enum `BookingSurveyType`). A Level 3 booking type needs a new wire value, the mapping to `SurveyType.LEVEL_3`, and the app's booking forms.
- L1.5: `survey_detail_provider.dart:131` filters the screens by section type with `survey.type.toBackendString()` (so a Level 3 survey uses the `INSPECTION` list). The admin already has a LEVEL_3 column for section types (`section_type_management_page.dart`); decide there whether Level 3 gets its own list.
- Found, not fixed (outside this plan): the date row of the booking form (`create_booking_page.dart`, `_iconRow` near line 667: a `Row` with a `Text` that is not in an `Expanded`) overflows by 25 px on a 360 dp phone for a long date such as "Wednesday, 30 September 2026". Needs a decision from the user whether to fix it.
- Level 3 e-mail wording: the report e-mail calls every non-valuation survey "Inspection Report" (`notification-email.service.ts:492`); decide with L1.3 whether a Level 3 survey says "Building Survey Report".
- Remote (desktop) editing: `desktop_editing_providers.dart` opens every inspection as report type `L2`; the backend maps any non-valuation type to INSPECTION (`original-snapshot.service.ts:32`). Check a Level 3 survey end to end in L1.7 / T1 (section headings, original snapshot, sync of edits).
- `dart analyze lib test` crashes inside the analyzer on this machine (lint `AvoidRedundantArgumentValues`); compile errors are caught by the test runs instead.

## Client questions (to send)

1. Who supplies the Level 3 wording (phrase-bank content, report text, Completeness Assistant prompts)? Without it Level 3 prints the Level 2 sentences under Level 3 headings.
2. How is Level 3 chosen: from the booking type, from a choice in the create form, or both? (Earlier you cancelled the separate "Select Survey Type" step.)
3. Which of the 25 sections need Level 3-only fields? The spec says "minor refinements" for 14 sections: what exactly?
4. AI: is the existing Gemini service and its monthly budget acceptable? Should an AI request be allowed offline later (queued) or only when online?
5. What time expectation goes with each priority term (Immediate, Urgent, ...) in the Level 3 report, or no times?
6. RICS review of the sample Level 3 report: who and when?
7. Level 3 cover: main title "Building Survey Report" with the line "Level 3 Building Survey" under it (Level 2 has "Home Buyer Report" / "Level 2 Home Survey"). Is that the wording you want, and the same in the page header?
8. Level 3 report sections: the spec lists Scope and limitations, Executive summary, Overall assessment, Detailed findings, Defects and further investigations, Repair and maintenance recommendations, Legal and documentary enquiries. Today's report has About Inspection, About Property, Outside Property, Grounds, Inside Property, Services, Issues, Risks. Which of today's sections (or which screens, for example every "Limitations" screen) belongs under each spec heading? We can move whole sections and rename them from a file; moving single screens between headings is a further step.
9. Singular and plural wording: please approve or correct `docs/grammar-proposals-2026-12-18.md` (45 sentences). For the 31 sentences where the app does not record how many (for example "The wall(s) may be affected by rising damp"), do you want a small number question (One / Several) on those screens, or should they keep "(s)"?

## Progress log

- 18 Dec 2026: plan written from the client file and a code check (state table above).
- 18 Dec 2026: L0 and L1.1 done (baseline 194 tests; level column, sync, tests 274 green).
- 18 Dec 2026: L1.2 done (booking type, create form choice; backend + app tests green).
- 18 Dec 2026: L1.3 done (cover and header follow the level; 417 report/editing tests green; PDF and Word covers looked at).
- 18 Dec 2026: L1.4 and L1.7 done, L1.5 deferred, L1.6 blocked on client wording (403 report tests green).
- 18 Dec 2026: G1 and G2 done (audit of 122 "(s)" entries; grammar resolver in the engine, 62 tests, regression 5303 green except the 3 known Nearby Trees tests).
- 18 Dec 2026: G3 blocked on client approval of the proposals sheet; G4 and G5 done. Phase 3 is finished except G3.
- 18 Dec 2026: A1 and A2 done (storage as a reserved answer; backend endpoint with code-level safeguards; real-model run waits for A5).
- 18 Dec 2026: A3 done (card and sheet on Level 3 screens; service, input builder, relations file).
- 18 Dec 2026: A4 done (accepted commentary prints in a Level 3 report; counts and an export warning for what is left out; 621 tests green).
