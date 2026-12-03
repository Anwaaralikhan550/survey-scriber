# Client answers 1 Dec 2026 - plan (locked 3 Dec 2026)

Source: `Survey Scriber Edit Dec 1 2026.docx` (client's answers to `Client-Questions-Valuation-2026-12-01.docx`).
User order 3 Dec: plan, then do each step one by one, test, deploy, test live, then build the APK (v21).
Rules: wording only from the client's text; step is DONE only when its own tests pass and the result is looked at; commit per step; no full-suite runs between steps (own tests only), one full gate before push; nothing outside this list.

## What the client answered
| # | Answer | Work |
|---|---|---|
| 1 | One sentence: "...constructed of X and some or all the stacks are original/are rebuilt/are replaced." | S1 merge the two chimney sentences into one when both are chosen |
| 2 | List keeps "concrete" (uPVC/cast-iron/aluminium/steel/concrete/asbestos cement/other) | S5 check only: the form already has the option and prints it; add a test |
| 3 | "Amend" | S1 fix the typos in the bank: appears in, non-standard forms of construction, some lenders may regard, meter / Gas meter |
| 4 | New lists: Weather, Tenure, Main Walls, Heating | S2 Weather (tenure already equal), S3 Main Walls, S4 Heating |
| 5 | Status = occupancy sentence, Finishes its own sentence | no change (confirmed); S5 test pins it |
| 6a | Samples show "Valuation: ...", "Reinstatement cost: <figure> (words). definition. differs.", "Higher Reinstatement cost: ..." | S1 labels and order as in the sample |

## Waiting for the client (not guessed)
- 6b: remove the other valuation fields (share, retention, estimated value ...) from the form or keep them?
- 7: "This has been moved to Accommodation" - does it mean Garage and Outbuildings leave the Outside screens?
- 8: confirm that "Other" typed text only replaces the last list word (no separate sentence).
- 9: weekly tally: Home tab and Valuations tab count their own bookings; he wants one combined count? And does it count when the booking is made or when the survey is created?

## Steps
- S1 Wording: chimney one sentence, typo fixes, valuation labels + reinstatement order. Done when: bank + engine + new tests green, generated tests regenerated.
- S2 Weather list: dropdown dry/wet/overcast/cloudy/windy/snowing/other (+ typed text). Done when: tree + engine tests (every option, Other typed text, old saved values still print).
- S3 Main Walls: his 9 wall types (solid brick, solid masonry, cavity brick, cavity, timber frame, steel frame, concrete, precast concrete panels, other). Done when: each type prints "constructed of <type> walls", conditions follow.
- S4 Heating: one Boiler sentence with his 7 types and 5 locations (kitchen, bedroom, garage, garden, other). Done when: each type and location prints, other typed text, old saved answers keep printing.
- S5 Tests that pin the "no change" answers (concrete in rainwater list, Status/Finishes split).
- S6 Gates: golden baseline, phrase audit, option_rules regen, portal node tests, valuation + report_export + phrase_audit suites; tree bundledVersion bump.
- S7 Release: push main, publish valuation bank to live (dump first, only update keys whose live text still equals the old repo text), deploy portal, live check of the bank, live report check.
- S8 APK v21 (arm64 release), contents check, send.
- S9 Client reply: answers to the 4 open points + the path of the remote editor link.

## Progress
| Step | State |
|---|---|
| S1 | DONE (tests: valuation domain suite green) |
| S2 | DONE (weather list + typed Other; tests in client_edits_2026_12_01) |
| S3 | DONE (Construction type dropdown on the Other walls screen) |
| S4 | DONE (one Boiler sentence, garden, old tick ids kept) |
| S5 | DONE (tests pin rainwater concrete, Status/Finishes) |
| S6 | DONE (tree v10, golden rewritten after review, option_rules, portal test 43 pass, 622 flutter tests pass) |
| S7 | DONE (pushed d56c463; live valuation bank v30 to v31 after dump, 2 keys added, 14 updated, 18 live-edited kept; portal deployed BUILD d56c463, meta inspection 14 / valuation 10; live bank drives the engine, checked with the served v31 bank) |
| S8 | DONE (APK v22 arm64 release 33.3 MB, v21 lacked the precast wording fix; contents checked: tree v10 lists, bank keys, new engine strings in libapp, contents checked: tree v10 lists, bank keys, new engine strings in libapp) |
| S9 | DONE (docs/Client-Reply-Valuation-2026-12-03.docx: 4 questions + editor link path) |
