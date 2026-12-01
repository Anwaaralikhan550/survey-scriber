# Client edits of 29 Nov 2026 (received 30 Nov) - PLAN (LOCKED) + PROGRESS

Sources (copies in `tmp/client-edits-2026-11-30/`):
- `Survey Scriber Edit Nov 29 2026.docx` -> `edits_list.txt` (1 valuation item + 18 inspection items + 1 e-mail item)
- `Inspection for Valuationn.docx` -> `valuation_client.txt` (the client's own edited Valuation report: the Inspection wording picked for Valuation = the "Inspection-import list" we were waiting for)

User order (30 Nov): look at both files, fix the issues, test (local + live server), deploy.
Standing rules: no step skipped, every sub-item opened and checked, real proof (reports rendered, screens driven), golden/gate tests stay green, commit per step with trailer `Co-Authored-By: Claude Sonnet 5.5 <noreply@anthropic.com>`, never type the admin password (publishing the bank / tree to the live server uses the server-side scripts), reply in Roman Urdu caveman style.

## A. The three groups of work

### A1. Weekly tally (Valuation) - 1 item
"The weekly job list does not update valuation jobs to the tally, only inspections are added." Reproduce first (backend booking with surveyType valuation -> dashboard week card, jobs list "This week", Valuations segment), then fix. Do NOT guess: write a failing test first.

### A2. Inspection edits - 18 items (inspection tree + bank + engine + report)
1. Dummy Chimney: remove from Not Inspected, move to main Chimney/Stacks screen (Appearance).
2. Roof Covering Summary: no sentence for "Roof fit for purpose" and "End of useful life" -> generate.
3. About Wall: remove the rendered/pebble-dash masonry section completely.
4. Repair window, "have other defect": no text capture -> add.
5. Conservatory and porch roof: add single glazed / double glazed options.
6. Conservatory/Porch wall and door: remove the "and" connector between glazing and frame (same for doors and windows).
7. Repair Conservatory or Porch has a toggle Conservatory/Porch -> separate sections, each standalone.
8. Other Joinery and Finishes: move "decorations" to after "condition".
9. Defective Joinery: remove "minor impact damage" option.
10. Garden finishes and structures / Repair / Nearby trees: no sentence for nearby trees; add text capture to "Other".
11. Other Area / Other Elements / Knotweed / Found: should have four options (client list is not in the file: ASK the client or use the 4 knotweed wordings already in the bank - decide in step I11).
12. Inside Property / Limitation: remove Moisture Reading.
13. Roof / Heavy roof: amend to "too heavy".
14. Roof timber structure: remove "notching".
15. Walls and Partitions / Dampness: separate options No damp / Penetrating damp / Suspected rising damp (penetrating and rising can both be chosen).
16. Remove "has been formed" from the options everywhere.
17. Walls and Partitions: missing Repair section.
18. Issues for Legal Advice / Guarantee: no text capture for "Other".
19. E-mail template for report delivery not connected - subject "Inspection Report - FBSHB1234" (investigate: backend e-mail template / app share e-mail).

### A3. Valuation = the client's report (`valuation_client.txt`)
The client's Word file is the target Valuation report. Sections in the file (in order): Cover (Valuation Report / job details), General Details (Party Disclosure, Weather, Property Type, Property Built, Construction, Year Extended, Property Status, Finishes, Tenure, Purpose of Valuation, Listed Building), Accommodation (table), Ground/Other Structures (Parking, Garage, Outbuilding, Garden), Outside Property (Limitations [two fixed sentences], Chimney Stacks, Roof Covering [pitched, old roof covering, flat roof, condition], Rainwater Goods, Main Walls [description, condition, concrete/precast, cladding, EWS1, moisture meter readings, damp found, penetrating damp cause, No structural movement, normal/recent/recurring defects, differential thermal, restraint rods, minor/significant subsidence, tree defects], Windows [description, glazing, condition]), Inside Property (Limitations, Roof Structure [loft converted, description, condition, spray foam, wood boring, timber decay], Ceilings, Walls and partitions, Floors, Built in fittings [worktops, fittings, condition]), Services (Electricity [meter, consumer unit, dated or old], Gas and Oil [gas meter, oil tank], Water [stopcock], Heating [boiler], Water Heating, Drainage [septic tank]), Condition and Restrictions (client notes: delete restrictions from header; remove Limitation; keep Overall Condition but replace the restrictions text box with notes; keep Valuation Consideration), Valuation and Completions (ONLY 3 sentences: valuation figures/words, reinstatement cost figures/words, higher reinstatement cost; remove General Remarks and replace with ONE text box "Inspection notes").

Reading of the file (decision, recorded 30 Nov): every sentence in the file is the wording the client wants, written as one sentence with slash-separated options (= one sentence with the ticked options filled in, exactly the bank design built on 28 Nov). Sections/screens that are NOT in the file are not wanted in the Valuation report any more. Screens are taken out of the form (old saved answers stay in the database, the report no longer prints them).

## B. Steps (order locked)
| Step | What | Done when |
|---|---|---|
| P0 | This plan + progress + memory; copies of the two files; full parse of both files into tables (`tmp/client-edits-2026-11-30/`) | files exist, committed |
| V0 | Valuation gap table: every sentence/section in `valuation_client.txt` vs current valuation tree + bank + engine (exists as-is / wording differs / new field needed / new screen / removed) -> `tmp/client-edits-2026-11-30/VALUATION-GAP.md` | every line of the file classified |
| V1 | Tree: new valuation tree (screens/fields/options per the file), `bundledVersion` bump, old answers still load | tree tests, tree JSON validates, version bumped |
| V2 | Bank + engine: new `VB.*` keys with the client's wording and tokens (slash lists = option tokens), retire replaced keys, prefixes ("Description:", "Condition:") exactly as the file | golden for unchanged screens, new exact-text tests per screen from the file |
| V3 | Report layout: sections/order as the file (cover, accommodation table, Ground/Other Structures, Condition and Restrictions without restrictions header, Valuation and Completions 3 sentences + one Inspection notes box) in PDF + Word | PDF/Word rendered and every page looked at; text compared with the file line by line |
| V4 | Portal: new keys appear, retired hidden; bank + tree publish tooling | portal tests + Chrome run |
| I1..I19 | Inspection items above, one by one, each with a test and a rendered proof | per item: test + rendered sentence |
| A1 | Weekly tally fix (reproduce, failing test, fix) | test |
| T | Full gates: flutter suite, backend, portal, golden, audits; reports rendered from the client's own sample answers and compared to the client's Word text | all green |
| L | Live: backend (if changed), tree publish, bank publish (server-side script, dump first, keep client edits), portal deploy, live checks (fetch + full report from the live bank), APK v19 | live proof |

## C. Progress (update after each step)
Order changed on 30 Nov: Inspection items first (small, certain), then the Valuation rebuild (large, needs the spec below), weekly tally needs a repro.

| Step | Status | Notes |
|---|---|---|
| P0 | DONE 30 Nov | plan, copies of both files in `tmp/client-edits-2026-11-30/` |
| I1 | DONE | Dummy chimney is an option of Appearance on the stacks screen; old tick on Not Inspected still prints. Tests group 1 |
| I2 | DONE (wording open) | End of useful life prints the existing Old roof covering paragraph; Roof fit for purpose had NO wording anywhere: sentence worded by us ("Roof fit for purpose: Based on my visual inspection...") - client to confirm or edit in the portal |
| I3 | DONE | `__rendered_masonry` wall type screen removed (rules, legacy merge removed; Nov 23 test updated) |
| I4 | DONE | Repair window: "Other" has a text box (old answers print "have other defects"). Repair doors has the same gap, not asked, not changed |
| I5 | DONE | Conservatory + Porch roof: single glazed, double glazed options |
| I6 | DONE | walls, doors and windows of Conservatory/Porch: glazing then frame without "and" ("double-glazed uPVC framed wall sections") |
| I7 | DONE | Repair conservatory / Repair porch separate screens, old toggle answers migrate |
| I8 | DONE | Other Joinery: Decorations after Condition (form + report) |
| I9 | DONE | Defective joinery: minor impact damage removed (old answers still print) |
| I10 | DONE | Nearby trees: the effects/defects sentence was NEVER printed unless both lists had a tick (that was the missing sentence and why typed Other text never showed); now each is optional; Other defect added with text. New bank key (old phones keep old key) |
| I11 | DONE (guess) | Knotweed: client list of "four options" not in the file; the four existing management options (A-D) are now asked only under Found. Client to confirm |
| I12 | DONE | Inside Limitations: Moisture readings removed (old answers still print) |
| I13 | DONE (guess) | Heavy roof: tick and heading say "Too heavy" |
| I14 | DONE | Roof timber structure: notching removed (old answers still print) |
| I15 | DONE | Dampness: three ticks (No damp / Penetrating damp / Suspected rising damp), both damp types can be chosen, each with its own wall location; old list answers migrate |
| I16 | DONE | "has been formed" only existed in Internal alterations; removed (old answers still print) |
| I17 | DONE | Walls and Partitions: new Repairs group with Repair Walls (soon/now, rooms, defects, Other text) using the old bank sentences |
| I18 | DONE | Guarantees: Others has a text box; new bank key (old phones keep old key) |
| I19 | DONE | Report e-mail: subject "Inspection Report - FBSHB1234" (Valuation Report - job ref for valuations; title when there is no job ref), attachment name likewise; the compose sheet shows the same; backend template placeholders reportName + jobRef |
| A1 | OPEN | cannot reproduce by reading code: week card counts bookings by surveyType for both segments; needs the client's exact steps (booking vs new valuation) |
| V0-V4 | NOT STARTED | Valuation = client's report; see spec questions in section A3 |

## D. Deploy log
- 30 Nov, stage 1 (inspection + e-mail), user said "push, backend, portal, bank, APK":
  - pushed f7462e8 to origin/main
  - backend: email-template.defaults, notification-email.service, surveys.service (js + ts) swapped on the server, backup `~/deploy-backups/mail-20261130_153804`, service restarted, active; no stored e-mail template edits on the server, so the new default subject applies
  - inspection bank v196 -> v197 (1,283 keys): 5 new keys added, F1_HEAVY_TILES heading changed (live equalled repo), client portal edits untouched; DB dump taken first
  - portal deployed, BUILD a060ef4, trees meta inspection 14 / valuation 8
  - report built from the LIVE bank: every new sentence present
  - APK v19 (arm64, release, 33.2 MB) `tool/phrase_audit/output/SurveyScriber-v19-arm64.apk`; its bundled tree has the new screens

## E. Decisions for the Valuation rebuild (user, 30 Nov)
1. Valuation uses the Inspection screens directly (same fields, same bank, same engine for those screens).
2. Valuation screens the client's file does not mention stay as they are; only what the file says changes (Condition and Restrictions: no restrictions header, no Limitation, Overall Condition keeps a notes box instead of the restrictions box, Valuation Consideration stays; Valuation and Completions: only the 3 sentences + one Inspection notes box, General Remarks removed).
Mapping of every client paragraph to its Inspection screen: `tmp/client-edits-2026-11-30/IMPORT_MAP.txt`.

## F. Valuation rebuild: finding and state (30 Nov, evening)
- Branch `valuation-import-wip` (NOT on main, not deployed): `tool/valuation_tree/import_inspection.py` copies 41 Inspection screens into the Valuation tree (same ids and fields) and removes the 18 Valuation screens they replace; `lib/features/property_valuation/domain/valuation_inspection_screens.dart` lists them; `report_builder.dart` words them with the Inspection engine.
- FINDING: that wording is NOT the client's. The client's file has the short template sentences with option lists ("Condition: Where visible, the chimney stack(s) appear in good/reasonable/fair/poor condition, consistent with their age and construction."). The Inspection engine prints those PLUS extra advisory sentences ("No repair: ...", weather tail, asbestos, ...), and a few client sentences are worded differently (chimney Description merges the appearance clause, Tenure, Purpose, Finishes, Parking/Garage/Outbuilding/Garden are Valuation-only).
- Therefore: keep the imported Inspection SCREENS (fields, options), but print the client's sentences: one Valuation bank key per client sentence (`VB.<inspection screen id>.<SUB>`), tokens from the Inspection field options, text exactly as in `valuation_client.txt` with the slash lists as tokens. ~55 sentences. Generated from a table + a generated test per sentence (every option prints the exact sentence).
- Still to do: sentence table + generator, general_details pruning (weather, type, built, construction, extension, listed, status move to the imported screens), Condition and Restrictions (remove restrictions header + Limitation, notes box), Valuation and Completions (3 sentences + Inspection notes box), accommodation per floor, tree version 9, tests, deploy.
## G. Valuation rebuild (1 Dec 2026, branch valuation-import-wip) - built, local only
User order 1 Dec: "kaam shuru karo, sara complete karo, jo pata nahi wo chor do, client se wazahat mang lunga".

Design as built:
- 41 Inspection screens (outside limitations/stacks/roofs/rainwater/main walls/windows, inside limitations/roof structure/ceilings/walls/floors/built-in fittings, services) are copied into the Valuation tree (`tool/valuation_tree/import_inspection.py`, idempotent). Their rules are the Inspection rules (same ticks, gates, legacy answers); the sentence of each rule is a Valuation bank key `VB.<screen>.<RULE_ID>` (`valuationRuleKey`), engine hook `InspectionPhraseEngine.verbatimPhrasesWithTexts`.
- The client's wording per rule: `tool/valuation_tree/client_sentences.py` (74 sentences); `python tool/valuation_tree/build_bank.py` writes the bank (rules the file does not mention = empty text = switched off, portal can switch on); `python tool/valuation_tree/gen_tests.py` writes the generated test (one case per rule).
- General Details keeps its own fields (the client's lists of 13/17/23 Nov); only the wording changed (prefixes, advisory tails removed), order = client's, Party Disclosure first, Finishes sentence, Purpose sentence, concrete/precast advisory, tenure list.
- Accommodation = 7 per-floor Inspection screens (table row per floor; PDF/Word skip their field lists); Ground/Other Structures = Parking, Garage, Outbuilding, Garden sentences with new tick lists.
- Condition: section renamed "Condition", Limitations screen removed, restrictions box = Notes ("Notes on the overall condition: ..."). Valuation and Completions: purchase-price sentence + reinstatement sentences + higher-reinstatement; other sentences switched off. General Remarks = one box "Inspection notes".
- Tree `bundledVersion` 9.

Open for the client (not guessed, wording kept as sent unless said):
1. Chimney description: "constructed of ... and some or all the stacks are ..." is two sentences here ("Some or all the stacks are original.").
2. Rainwater goods: his list has a stray "concrete" after "other"; dropped ("... comprise {list} gutters, downpipes, and associated fittings").
3. Typos kept word for word: "the roof covering appear in", "non-standards for of construction", "some lender may regard", "Moisture metre readings", "Metre:".
4. Option lists in his slash lists differ a little from the Inspection option lists (weather has cloudy/other, no sunny/cold/rainy; tenure; wall type list; heating "Air Source Heat Pump/Forced Air/Ground Source" as boiler options). Form lists were not changed except tenure and floors.
5. Status sentence: his example carries furnishing + floor text; here Status = occupancy only, Finishes is its own sentence.
6. Reinstatement: kept the "estimated reinstatement cost for this property is <figure>" sentence (his 3 samples show no figure). Other valuation sentences (share, retention, estimated value...) are switched off, their fields are still in the form.
7. Garage / Outbuilding on the Outside screens (val_garage, val_outbuildings) and the other Valuation screens his file does not mention are unchanged.
8. Weekly tally (valuation jobs): needs his steps (booking vs new valuation).
Old surveys: the single `no_of_rooms` count still prints as the one total row; old answers of removed screens stay in the database but no longer print.
