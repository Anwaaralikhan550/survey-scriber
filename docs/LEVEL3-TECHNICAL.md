# Level 3 Building Survey: technical documentation and release notes

Branch `level3` (18 December 2026). Source: the client's "Level Upgrade Plan" (Level 3 Building Survey, practical development specification v1.0). Plan and progress: `docs/LEVEL3-PLAN.md`. Acceptance evidence: `docs/LEVEL3-ACCEPTANCE.md`.

The principle of the specification was followed: Level 3 is an extension of the existing platform. No new application, no new survey database, no second inspection tree. Level 2 is unchanged.

## What changed, by layer

### Survey type and level (spec 3.1, 10.1)
- `surveys.level` column in the local database (`LEVEL_2` default, `LEVEL_3`), schema 22 to 23, added with `_addColumnIfNotExists` and repaired by `_ensureColumnsExist`.
- `SurveyLevel` and `Survey.level / isLevel3 / backendType`. `SurveyType` stays `inspection` for both levels, so the 20 places that test `SurveyType.inspection` are untouched.
- Sync sends the backend type `LEVEL_3` for a Level 3 survey (5 push sites) and reads it back (`_mapServerSurvey`, search). The backend enum already had `LEVEL_3`; no backend change was needed for the survey type.
- A Level 3 survey is made from a booking of type `building_survey` (backend `booking-survey.ts` makes a `LEVEL_3` survey; the booking edit path does the same) or with the Level 2 / Level 3 choice in the create form.

### Inspection structure (spec 3.2)
- One shared inspection tree. All 100+ screens of Level 2 are reused for Level 3. Nothing was duplicated.
- A node or field level limit (plan step L1.5) was **not** built: the client named no Level 3-only field. Build it when the first one is named.

### Reporting (spec 4)
- Cover and running header follow the level: "Building Survey Report" over "Level 3 Building Survey" (Level 2 keeps "Home Buyer Report" / "Level 2 Home Survey").
- Order and headings of the report's sections come from a JSON file, `assets/property_inspection/level3_report_structure.json`, applied to Level 3 surveys only (`ReportStructure`). Three headings use the words of the specification (Services and installations, External grounds and structures, Legal and documentary enquiries). The remaining headings of the specification do not map one to one onto tree sections; the mapping is the client's decision (plan question 8).
- The report carries the AI commentary that the surveyor accepted and nothing else (see below).

### AI commentary (spec 5, 10.2, 11)
- Storage: the commentary of a screen is one more answer of that screen, field key `ai_enhancement`, a JSON value (`SectionAiEnhancement`: revision, status suggested/approved/rejected, the AI's text, the surveyor's edited text, a fingerprint of the observation, model, prompt version, times). It therefore uses the existing save, sync queue, pull, backup and archive. No new table.
  - the surveyor's own observation is never touched;
  - `saveScreenAnswers` ignores the key, so a screen opened before a decision cannot write an old copy back;
  - the pull keeps the copy with the higher revision (approved beats undecided at the same revision), so an older copy never replaces newer approved text;
  - an unreadable pulled value never replaces a readable local one.
- Backend: `POST /ai/section-enhance` (Level 3 only, 10 requests a minute per user) in the existing AI module, Gemini, existing cache, quota and usage log.
  - prompt `l3-1.1.0` (stored and versioned with the other prompts);
  - the model's answer is checked in code before the surveyor sees it (`section-enhance.safeguards.ts`): every paragraph cites recorded items, no invented figure, nothing implied as inspected, causes only as possibilities, concealed defects not as fact, no condition rating, no compliance claim without a recorded regulatory fact, no wholesale replacement unless recorded, limitations kept, length and format; a record that tells the AI what to say is refused before the model is called;
  - a broken answer is asked for once more with the findings; if it breaks a rule again it is refused: no text is returned and nothing is cached.
- App: a card at the end of each screen of a Level 3 survey; a sheet to read, edit, accept, turn down or ask again. The text is the surveyor's; accepting is the surveyor's decision. E-mail, phone and postcode are replaced before sending and restored in the text. Every failure (offline, switched off, server error, refused answer) is a message and never stops the screen being saved or left.
- Related screens (spec 5.5): `assets/property_inspection/level3_ai_relations.json` lists screens or groups that are looked at together (the six relations of the specification). The AI may point out a possible relationship; it may not conclude that one defect caused another.
- Report: accepted text is added after the sentences of its screen, only while what was recorded is still what the AI wrote for (fingerprint of the screen's answers, its note and the answers of the section's Limitations screens). A suggestion not yet decided, and an accepted text whose observation has since changed, are left out and counted; the export dialog says so. `ReportScreen.aiPhraseStart` keeps the commentary distinguishable in the data.

### Global improvements (spec 7)
- Action priority terms (7.1): already live since 4 and 5 December (Immediate, Urgent, Short-term, Planned, Monitor, Investigate, "Recommended Action / Priority"); checked in a Level 3 report.
- Grammar resolver (7.2): `grammar_resolver.dart` with placeholders `{item:door}`, `{verb:requires}`, `{pron:it}`, `{art:a}`; the number is taken from the answers; when it is not known the sentence reads as it always did. Existing "(s)" entries and the 20 rules that resolve them are untouched. Which further sentences to move over needs the client's approval of `docs/grammar-proposals-2026-12-18.md`.
- Phrase-bank quality (7.3): a client-led exercise; supported by the audit lists in `docs/`.

### Inspection Completeness Assistant (spec 6)
- Reminders are a third phrase-bank type, `completeness_prompts`: published, versioned and fetched like the phrase banks. Key = screen or group id, value = one reminder per line; `<id>@LEVEL_2` / `<id>@LEVEL_3` give a level its own; an empty level entry switches that level off.
- Settings > Survey Preferences > Inspection Reminders: OFF by default. A card "Inspection considerations" with the reminders and "Hide" (per survey, per group, on this phone). Nothing is written to answers or report; no AI call.
- Seeded with the one set the specification gives (Roof Structure).

### Remote (browser) editing
- A Level 3 report is filed as report type `L3` (the backend already accepted it). The accepted commentary goes to the editor as ordinary paragraphs and comes back unchanged.

## Database and configuration changes to deploy

| What | Where | Needed for |
|---|---|---|
| Local column `surveys.level` | app, automatic on first start (schema 23) | Level 3 identity on the phone |
| Prisma enum value `SECTION_ENHANCE` (migration `20261218120000_ai_section_enhance`) | backend, `prisma migrate deploy` | the AI commentary endpoint's cache and usage log |
| `PHRASE_BANK_TYPES` += `completeness_prompts` | backend code | publishing the reminders |
| Booking type `building_survey` | backend code (DTO + `booking-survey.ts`) | Level 3 from a booking |
| `POST /ai/section-enhance` | backend code | the commentary |
| `GEMINI_API_KEY` | backend environment | the commentary (already set on the live server for the existing AI features) |
| New app version | APK | everything on the phone |

No change to the phrase portal, to the phrase banks or to the inspection tree. The tree's `bundledVersion` is **not** bumped, so the client's edits to the live tree stay in force.

## Release status (18 December 2026)

| Step | State |
|---|---|
| 1. Database backup | done: `ss-dec18-level3-before-20261218_150107.dump` on the server (81 MB) |
| 2. Backend deploy and migration | **done and live**: migration `20261218120000_ai_section_enhance` applied by `surveyscriber-deploy` (its build step failed EACCES as documented); 53 compiled files copied into the live `dist` (old ones kept in `~/deploy-backups/ss-dec18-olddist`; the old schema in `~/deploy-backups/ss-dec18-schema.prisma.before`); every live file now equals the local build except 3 unneeded test-fixture files; service restarted 15:17 UTC, active, health ok with the database up, start-up log clean apart from the Gemini line below, the new AI prompt was seeded |
| 3. Publish the `completeness_prompts` bank | **done and live**: version 1, 1 key (`group_roof_structure_58`), 266 bytes, checksum `1fd590f8...efb6`; the served bank equals the bundled file; backup of the version tables `ss-dec18-banks-before-20261218_151934.dump`; the Inspection bank (v702) and Valuation bank (v37) are untouched |
| 4. APK v28 | built and checked, not yet installed anywhere: `tool/phrase_audit/output/SurveyScriber-v28-arm64.apk`, SHA256 `da5d6d1bc8aa132e06d764e76936cc21444e623d4aecc0e1459052fb43e0c5fe` |
| 5. Merge into `main` and push | done |
| 6. One real Level 3 survey on a phone | **not done** (skipped on purpose) |

### What was checked live after the deploy (unauthenticated requests only)

- `GET /health`: ok, database up.
- `POST /ai/section-enhance`: 401 (the route exists and wants a login; before it was 404).
- `GET /config/phrase-bank/completeness_prompts`: version 1, equal to the bundled file (before: 400, then 404 with nothing published).
- `GET /config/phrase-bank/inspection_phrases` v702 and `valuation_phrases` v37: unchanged.
- Not checked live: a login, a booking of type Building, the commentary endpoint with a real request (there is no production login on this machine, and see the key below).

### Known gaps now

- **The server's Gemini key is rejected by Google** (`403 PERMISSION_DENIED / ACCESS_DENIED` on `generativelanguage.googleapis.com` at every start-up; the log shows `AI service disabled` on every restart since at least 29 November). So every AI feature on the live server is off, the older ones (summaries, risk, recommendations) and the new Level 3 commentary. The app shows that commentary is not available and the inspection is untouched. It starts working when a key with access is put in the server's `.env` (`GEMINI_API_KEY`) and the service is restarted.
- APK v28 is not installed on any phone yet. An older app (version 27 or earlier) that updates a Level 3 survey makes it a Level 2 survey on the server: use Level 3 only on phones with v28.
- The reminders text beyond the specification's Roof Structure example, the Level 3 phrase wording and the report heading mapping are the client's to supply.

## Release order (as followed; only step 6 is still open)
1. Full database backup (as for every release).
2. Backend: deploy the compiled files and apply the migration; check health and that Level 2 endpoints answer as before.
3. Publish the `completeness_prompts` bank (the bundled seed) through the existing upload route.
4. Build the APK (version 28), check its contents (new screens and assets present), install on one phone.
5. Merge `level3` into `main` (fast-forward) and push.
6. One real Level 3 survey on a phone: booking or create form, a few screens, AI commentary (needs a key on the server), PDF and Word, sync.

Rollback: the migration only adds an enum value (harmless if left). The app column has a default. Old app versions are unaffected by the new backend. Remove the new endpoint by redeploying the previous backend files.

## Things to know
- Mixed fleet: an app older than this release that updates a Level 3 survey sends the type `INSPECTION`, and the server then stores it as Level 2. Level 3 must be used only on phones that have this version.
- The AI commentary needs a connection when it is asked for. Offline, the card says so and the inspection is untouched. A request queued for later was not built.
- The Level 3 sentences of the phrase bank, the report headings beyond the three above, the grammar approvals and the reminders text are the client's to supply (plan questions 1 to 9).
- Three Inspection phrase-bank sentences name the Level 2 survey (`{G_LIMITATIONS_STANDARD_TEXT}`, `{J_INTRO}`, `{F3_INTRO}`) and read wrongly in a Level 3 report until they have Level 3 wording.
- Specification 15: requirements that cannot be met by configuration alone are listed in `docs/LEVEL3-PLAN.md` (risks and notes) and above: moving a single screen between report headings, the phrase portal tab for the reminders bank, and a request queue for offline AI.
- Not verified on this machine: a real phone, the live server, the real Gemini model (the run is ready: `RUN_LIVE_AI=1`, see the plan, step A5), and the RICS professional review of a sample Level 3 report (spec 4.3, required before release).
