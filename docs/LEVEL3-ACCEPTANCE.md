# Level 3: acceptance criteria and evidence (18 December 2026)

The 18 acceptance criteria of the client's specification (section 13), what shows each one, and what is not shown yet. "Shown" means an automated test or a rendered document that was looked at. Nothing below has been tried on a real phone, against the live server, or with the real Gemini model; those are listed at the end.

Evidence marked `workflow` is `test/features/level3_workflow_test.dart`: one Level 3 survey from creation to report, with the real tree, the real phrase bank and the real report builder.

| Ref | Requirement | State | What shows it | Not shown yet |
|---|---|---|---|---|
| AC01 | A surveyor can create and save a Level 3 survey | Shown | `create_level3_survey_test` (form, booking type, title, level kept after reload); `workflow` "AC01, AC02, AC03"; backend booking specs | a real phone |
| AC02 | Level 3 data is stored and synchronised through the existing architecture | Shown in tests | sync payload type `LEVEL_3` (`workflow`, `create_level3_survey_test`); the commentary is an answer of its screen and is queued and pulled like any answer (`section_ai_enhancement_test`); v22 to v23 migration (`survey_level_migration_test`) | the live server (not deployed) |
| AC03 | Existing sections reused, no duplication | Shown | `workflow`: a Level 3 and a Level 2 survey hold the same 100+ screens of the one tree | |
| AC04 | A Level 3 PDF report can be generated | Shown | a realistic 32-page Level 3 PDF rendered and looked at (cover, contents, headings); `level3_report_cover_test`; `level3_report_structure_test` | |
| AC05 | A Level 3 Word report can be generated | Shown | a 30-page Level 3 Word file converted and looked at; Word text tests in `level3_report_cover_test`, `level3_commentary_report_test`, `workflow` | |
| AC06 | Level 3 can give more analytical depth than Level 2 | **Not met yet** | the means exist (section structure, accepted AI commentary in the report) | needs Level 3 wording from the client for the sentences, and the real model run (A5) to show the depth the commentary gives |
| AC07 | AI uses recorded observations and does not invent findings | Shown for the checking code | the model's answer is checked in code before the surveyor sees it: 28 safeguard specs, 71 pack specs on 5 sample screens (each of 12 ways of inventing or overreaching is refused), service specs with a mocked model | what the real model writes (`section-enhance.live.spec.ts` is ready) |
| AC08 | AI content is editable and subject to surveyor approval | Shown | `section_commentary_card_test` (edit, accept, do not use, write again); `workflow`; only accepted text is printed (`level3_commentary_report_test`) | |
| AC09 | AI does not set or change condition ratings | Shown for the checking code | rating figures and proposals to change a rating are refused (safeguards, pack); a rating that only a free note holds does not count as recorded; `workflow` | the real model |
| AC10 | Related defects can be considered across sections | Mechanism shown | `level3_ai_relations.json` (the six relations of 5.5); related screens go to the AI as related items (`section_commentary_test`); a cross-reference must cite both screens (pack) | the real model; a survey with related screens filled in, on a phone |
| AC11 | The Completeness Assistant can be switched ON and OFF | Shown | `completeness_assistant_test` (switch off by default and remembered, card on the real screen, Hide, Level 2 and Level 3 variants, adds no answers) | the portal tab for editing its text; the client's reminder text beyond the specification's Roof Structure example |
| AC12 | The new action priority terms work consistently | Shown | live since 4 and 5 December (83 repair screens); `level3_priority_test`: all six terms print in a Level 3 report as in Level 2 | |
| AC13 | Singular/plural grammar works in generated reports | **Partly** | the resolver (`grammar_resolver_test`, 62 tests) and the engine path; 23 sentences (20 rules) already agree with the answers | 45 more sentences wait for the client's approval of `grammar-proposals-2026-12-18.md`; 31 sentences have no recorded count and stay "(s)" unless a number question is added |
| AC14 | Existing Level 2 reports still generate correctly | Shown | full gate: 6,627 Flutter tests pass (370 core, 7 phrase-audit, 6,250 features); the only failures are 3 "Nearby Trees" tests that already failed before this work; the permutation audit shows 0 smells, 0 leaks, 0 errors, 0 unapproved; `workflow` Level 2 test | |
| AC15 | Offline use and synchronisation still work | Shown in tests | local database and sync queue tests; commentary kept offline and queued like an answer; `workflow` | offline on a phone |
| AC16 | No existing survey data is lost or corrupted | Shown | migration keeps every survey as Level 2; a changed observation keeps the stored commentary (`workflow`); a screen saving its answers cannot overwrite the commentary; older copies cannot replace newer approved text | a migration of a real phone database |
| AC17 | AI failure does not stop a surveyor completing and saving | Shown | every failure is an outcome, not an exception (`section_commentary_test`); `workflow`: offline AI, then the survey saves and the report and Word file are made | |
| AC18 | The surveyor keeps control of the final report | Shown | nothing is printed until accepted; a changed observation takes old commentary out and the export says so; the AI never touches the surveyor's answers | |

Count: 13 shown (AC01, 02, 03, 04, 05, 08, 11, 12, 14, 15, 16, 17, 18; the phone and the live server are the exceptions noted per row), 3 shown for the checking code or the mechanism only (AC07, AC09, AC10: they need the real model run), 1 partly (AC13), 1 not met (AC06).

## The full gate (18 December, after the last code change)

| Suite | Result |
|---|---|
| Flutter app, core, domain, shared, tool | 370 passed |
| Flutter phrase audit and golden | 7 passed |
| Flutter features | 6,250 passed, 3 failed (the known Nearby Trees tests, unchanged since before this work) |
| Backend (Jest) | 767 passed, 6 skipped (the real-model tests); one suite's worker was killed by the machine during the full run and passed on its own |
| Phrase portal (node) | 43 passed |

## What has not been done, and by whom it is needed

| Item | Needed from |
|---|---|
| A Gemini key that Google accepts, in `backend/.env` for the test run and in the server's `.env` for live use (the key now on the server is refused with 403: the AI features there have been off since at least 29 November) | owner |
| Real Gemini run on the sample screens (`cd backend && RUN_LIVE_AI=1 npx jest src/modules/ai/section-enhance.live.spec.ts`, writes `docs/level3-ai-live-results.md`) | a Gemini key in `backend/.env` |
| Level 3 wording of the phrase-bank sentences, including three that name the Level 2 survey | client |
| Mapping of the other report headings (plan question 8), approval of the grammar sentences (question 9), reminder text, any Level 3-only fields | client |
| Professional (RICS) review of a sample Level 3 report before release (spec 4.3) | client |
| A trial on a real phone (create, fill, AI, PDF and Word, sync, offline) with APK v28 against the live server (backend and reminders bank are now live) | owner |
