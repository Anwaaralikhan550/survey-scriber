# Client "Valuation Edit Dec3 (1).docx" - naya kaam (4 Dec 2026, part 2)

Doc ke 11 purane points + 8 jawab `docs/CLIENT-EDITS-DEC04-PLAN.md` mein DONE + live (bank v32, portal 82dcaa6, APK v23).
Naya file (`Valuation Edit Dec3 (1).docx`, 17:23) mein purane 11 points same, do cheezein naye:

1. **Singular/plural**: `bathroom(s) is/are ...` ki jagah sahi grammar. Client ki tajweez: global report-generation enhancement, AI nahi,
   phrase bank mein `(s)` ko structured placeholders se gradually badalna, report engine mein automatic singular/plural, Inspection tree ki
   maujooda selected-item counts, purani entries backward compatible. Client ka sawal: "kya SurveyScriber selected items ki ginti rakhta hai?"
2. **Recommended Action / Priority** (sab repair elements sections mein; Level 3 Home Survey ki tayyari): Immediate, Urgent, Short-term, Planned,
   Monitor, Investigate (meaning client ki table mein).

User ka hukum (4 Dec): "naya kaam pehle wale ki tarah end to end karo aur pure doc ke sab kaam ke screenshots do".

## Faislay (user ne AskUserQuestion se tay kiye)
- Priority report mein **ek line**, sirf chuni hui value: `Recommended Action / Priority: Urgent`. Meaning jumla print nahi.
- `(s)` jahan ginti record nahi: **waisa hi rahe** (backward compatible). Jahan ginti maloom: sahi singular/plural.

## Meri tashreeh (reply doc mein client se poochna)
- Priority sirf **Inspection app** ki repair screens par (Valuation mein repair sections hain hi nahi).
- "Repair element sections" = Inspection tree ki 83 leaf screens: 79 jin ke id mein `repair` + 4 jo "Repairs" group ke andar hain
  (`activity_in_side_property_fire_places_dampness`, `..._fire_places_defects`, `activity_in_side_property_wood_work_door_sampling`,
  `activity_outside_property_rwg_defective_connections`). `activity_risks_repair_or_improve` (Risks section, ek field) repair element nahi -> shamil nahi.
- Purana `Repair Timescales` (Repair soon/now, 15 screens) **rehta hai**, naya field alag add hota hai (client ne "to be added" likha).
- Naya field id `actv_recommended_priority` (purana `actv_condition` dusri screens par aur matlab mein bhi use hota hai).
- Khali = kuch print nahi (purani surveys jaisi). Label bank key se (portal mein edit ho sakta), client ke apne shabd.
- `(s)`: sirf wahi sentences jahan ginti pakki hai aur grammar template ke andar hai (class A). Option-label mein verb wale (B), ginti na wale (C),
  heading/anya matlab (D) waise hi. Valuation stacks ka merged sentence ("some or all the stacks") nahi chheda.

## Design
**Priority**
- Tree: 83 screens ke aakhir mein dropdown (6 options) - `tool/inspection_tree/dec4b_priority.py` (idempotent, screen-span scoped), `bundledVersion` 14 -> 15
  (live Inspection tree override v16 ka `baseBundledVersion` 13 hai = pehle se inactive, bump se kuch nahi bigadta).
- Bank: naya key (bundled bank mein, `fillMissingPhrasesRaw` purani phones/published banks ko bharta hai) + `approved_extras.csv` row.
- Engine: `InspectionPhraseEngine.buildPhrases` ke aakhir mein, jis screen par field bhara ho, bank text se line (value `OptionLabels.say` se, portal rename chalega).
- Report: teen dedupe (`_cleanupPhrases`, `_dedupeOrderedPhrases`, PDF `seen`) is line ko na hataye; E8 ordering, windows condense, manual-edit note.
**Plural**
- `lib/core/text/number_agreement.dart`: pure resolver (`noun(s)` + spec ke fragment pairs), spec table bank key ke hisab se
  (count source = token ki items.length ya same-screen field `actv_stack_number`).
- `_verbatimPhrases` mein template par (token bharne se pehle), sirf spec wali rules par; ginti nahi to template waisa.
- Downstream jo literal `(s)` par chalte hain unhe resolved forms bhi pehchanna: ParagraphComposer regex, `_joinStackSentences`, CPR:206/236-245,
  `ValuationPhraseTemplate.matches`, phrase audit fold, generated tests, valuation golden.

## Steps (tarteeb lock; har step: tests -> natija dekho -> commit; Done-when poora na ho to DONE nahi)
- **P0 Tayyari**: plan + memory; baseline (Inspection/report_export/phrase_audit suites); live dump + Inspection tree override check. *Done when:* files, baseline numbers, dump file.
- **P1 Priority tree**: 83 screens + version 15. *Done when:* script idempotent, 83 fields, ids unique, treeProblems clean, naye tests.
- **P2 Priority line**: bank key, engine, extras, dedupe exemptions, E8, condense. *Done when:* line sirf bhare par, ek baar har screen ke baad, portal rename, permutation audit 0, option_labels_report_test.
- **P3 Plural core**: resolver + spec (17 Inspection + Valuation G1_CU/E1L_CONDITION jahan count hai). *Done when:* har spec ka S/P wording test, ginti na ho to byte-same.
- **P4 Plural downstream**: composer, CPR, join, catalog, audit, generated tests, golden diff dekh kar. *Done when:* paragraphs pehle jaise, golden diff sirf intended.
- **P5 Portal/sidecars/README**: sidecars regen, `node --test tool/phrase_portal/test.js`.
- **P6 Gates**: golden, generated, permutation audit, guards, poora flutter suite (3 purane Inspection fails ke siwa sab green), analyze.
- **P7 Local e2e**: web harness - Inspection survey: priority field set -> live preview -> report; plural cases; Valuation flows; real PDF + Word pages dekhna.
- **P8 Proof pack**: pure doc ke SAB points ke screenshots (11 points + 8 jawab + 2 naye), export dialog ka button (widget render), ek PDF/DOCX mein captions ke saath.
- **P9 Release** (plan hukum = "pehle jaisa end to end"; har live qadam se pehle dump): push main; live Inspection bank = missing keys add (client ke abhi ke edits safe);
  portal deploy; APK v24; live check.
- **P10 Client reply doc** (naye jawab: ginti ka sawal, class table, priority tashreeh, sawal) + memory.

## Rules (lock)
1. Sirf client ki likhi baat; wording sirf client ke apne shabd (label `Recommended Action / Priority`, 6 values).
2. Koi step skip/weaker check nahi; step DONE tab jab Done-when poora + natija dekha.
3. Har step ke baad commit (trailer Co-Authored-By: Claude Sonnet 5.5); steps ke beech sirf apne tests, release se pehle ek full gate.
4. Live: pehle dump, sirf missing keys / unedited keys, client ke portal edits safe (abhi wo Inspection bank edit kar rahi hain: v233-235 aaj 13:52); force-push nahi.

## Progress
| Step | Status |
|---|---|
| P0 | DONE (plan, memory; baseline in worktree: 5059 pass, 3 known Inspection fails + 1 worktree-only PDF font fail; live: Inspection tree override v16 has baseBundledVersion 13 = inactive; Inspection bank edited by the client in the portal every few minutes: v233-235 at 13:52, v296-298 at 16:47-16:53) |
| P1 | DONE: 82 screens (79 id-named minus the Risks one + 4 under Repairs groups; the plan said 83, the Risks screen is not a repair element), tool/inspection_tree/dec4b_priority.py idempotent, bundledVersion 15 |
| P2 | DONE: bank key {RECOMMENDED_ACTION_PRIORITY}, engine line, 3 dedupes exempt (negative control run), E8 order, condense, editor block; real app, real PDF and Word checked |
| P3 | DONE: lib/features/property_inspection/domain/number_agreement.dart: 20 Inspection rules + Valuation consumer unit; Valuation chimney sentences keep "(s)" (joined sentence); not-known number keeps the bank text |
| P4 | DONE: composer variants, chimney join, Valuation catalog variants, audit matchers (both trees), generated test, golden: GOLDEN_UPDATE drops the held-screen entries, so only the 488 consumer unit cases were patched from GOLDEN_DIFF_OUT |
| P5 | DONE: node --test tool/phrase_portal/test.js 43/43 |
| P6 | DONE: full suite 6131 pass, the 3 known Nearby Trees fails + 3 of this round fixed (editor block test uuid, golden baseline, audit variants) and re-run green |
| P7 | DONE: web build, real-app proof 10/10 Valuation checks + 9/9 Inspection checks; real PDF and Word reports made and looked at |
| P8 | DONE: tmp/client-edits-2026-12-04b/Proof-Pack-Valuation-Edit-Dec3.pdf (18 pages, every page looked at), Screenshots zip, sent |
| P9 | DONE: pushed main (94e1c50 + portal dist 97e7a2a); live Inspection bank v302 to v303 after pg_dump ss-inspbank-before-20261204_180335.dump (one key added, 1283 to 1284, the client's edits of v302 kept; served checksum 6aded8defbee, engine on the live bank = bundled bank); portal deployed BUILD 94e1c50, meta inspection 15, tree 82 screens; APK v24 arm64 33.3 MB (tool/phrase_audit/output/SurveyScriber-v24-arm64.apk, not committed), contents checked; local servers and docker stopped |
| P10 | Client-Reply-Valuation-2026-12-04-part2.docx made |
