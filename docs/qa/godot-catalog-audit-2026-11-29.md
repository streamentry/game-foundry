# Godot catalog release audit · 2026-11-29

**Hold release sign-off for all 33 games.** The physical-device and audience checks remain open. The source snapshot is `802144cc` (Godot 4.7.2). The store tracker records iOS 1.0.0 build 4 under review for all 33, with automatic release after approval. It records Android 1.0.0 build 3 sent for review for 14, and 19 app records still to create. The later 60-board source is documented as 1.0.1 build 5. Treat the tracker as a dated readback. Confirm the current console state and compare each binary with its live listing before taking release action. [Store tracker](../../store/release-status.csv) · [Decision log](../research/decision-log.md)

## Fix in this order

| Priority | Owner | Action | Evidence that closes it |
|---|---|---|---|
| P0 | Release owner | Address the missing Apple review video. The log confirms a 2.1 Information Needed request for Loop Lantern, Good Eye and Word Ladder Lane and records a catalog-wide response without the requested video. Start with those three and verify each remaining app’s review thread. | Candidate-specific recording from launch through typical gameplay on a physical iPhone running the requested iOS version, plus the review thread and notes. |
| P0 | Release owner | Pair each store listing and screenshot set with its actual build. Check counts, rules and supported locales when moving from 1.0.0 to 1.0.1. Use reviewed copy for submitted locales. | Build/version, locale allowlist, reviewer and claim-by-claim check. |
| P0 | QA | Run the same clean-install, airplane-mode, largest-board, interrupt/resume and screen-reader suite on a small supported phone and representative recent phone for each shipping platform. Add the title-specific task below. | Save the build, model, OS, findings and fix retest. Certify each game's core path on each shipping platform. |
| P0 | Producer and release owner | Set up the prelaunch D1/D7/D30 decision record and run a reporting dry run. Verify the source supports the chosen metrics on both platforms and mark attribution gaps. | Cohort definition, numeric thresholds, coverage and review date in the decision log. |
| P1 | Producer | Run five unguided sessions for the first title selected under the current research gates. Use Kakuro Compass for the search-led test and Good Eye for the visual track. Observe goal comprehension, solve, wrong-tap recovery and voluntary next board. | Record counts and ages by target band. Use the checklist targets of 4/5 explaining the goal and a first solve within two minutes as screening criteria. If missed, fix the observed friction and retest before expanding. |
| P1 | Founder | Confirm the next candidate’s target query and concrete reason to switch. Compare search results and app reviews in the chosen storefront and record the strongest existing alternative. | Dated evidence in the research sheet. Keep age-specific demand unknown until measured. Resolve the portfolio differentiation review before another batch. |

Audio, haptics, more boards, preview videos and keyword experiments can follow a passing core-path test. The strongest case for keeping the batch in review is the short path to storefront feedback. Automatic release can put an older binary in players’ hands before the most consequential issues here have been tested. One candidate tested thoroughly gives the team a faster read on shared defects before it repeats the work 33 times.

## Checklist results shared across the catalog

Each checklist ID has one disposition below. The game table adds source test results and the most useful device task. **Pass** means the stated evidence supports the gate within the stated scope. **Fail** is a known gap. **Unknown** needs more evidence. **N/A** requires confirming that the feature is outside the release scope.

| Status | IDs | Evidence or missing test |
|---|---|---|
| Pass on current source | L1, F3, F4, D2, M2 | The 60-board tests and motion tests supply source evidence, including Reduce Motion and settling on tested paths. The current core path has no default timed failure or ad/paywall interruptions. See individual headless results below. |
| Per-game source result | T5 | Pinned engine imports and every shipped `tests/test_*.gd` file, plus shared Python checks. See below. |
| Pass on documented submitted screenshots | O2 | Submission log records two screenshots from actual game scenes per app. For a replacement build, recheck the screenshots against the new gameplay and copy. |
| Fail for the documented release package | R2, Z3 | The physical-iPhone review recording is missing. The submitted translations are documented as machine drafts pending native review. Locale file validation passed. |
| Fail for launch measurement | E3 | A title-level cohort plan and reporting dry run are missing from the release evidence. Checklist-wide starter targets do not close the gate. |
| Missing optional feature | S2, S3 | No audio or haptic implementation found in the Godot game source. These HIT checks carry no release block. |
| N/A on current free, silent catalog | M3, S1 | The present scope has no in-app purchases, sounds or haptics. The tested scene paths are silent. |
| N/A outside word titles | L10 | Word Ladder Lane, Word Search Shores, Word Square Studio and Vowel Garden still need per-board vocabulary and locale review. |
| Unknown · scope, rights and demand | C1, C2, C3, C4, C5, A3, R3 | Design docs and level generators exist. Verify primary age band per title, rights register, paid or organic search evidence where available, competing listings, and catalog differentiation. Apple’s observed 2.1 messages leave the separate 4.3 assessment open. |
| Unknown · gameplay and content | H1, H2, H3, H4, H5, H6, H7, G1, G2, G3, G4, G5, G6, G7, G8, L2, L3, L4, L5, L6, L7, L8, L9, D1, D3, D4 | Script coverage supports rules, example solves, local saves and scene flows. Full gate verification still needs applicable independent deduction traces, symmetry and alternate valid solutions, or player observations. Exact-instance signatures alone leave symmetry-equivalence open. |
| Unknown · interface and accessibility | F1, F2, F5, F6, A1, A2, A4, A5, A6, U1, U2, U3, U4, U5, U6, U7, U8, X1, X2, X3, X4, X5 | Safe-area math, type sizing and accessibility names exist. Measure actual hit regions, contrast and rendered layouts, then complete a board with VoiceOver and TalkBack. Age fit not validated. |
| Unknown · device behavior and progression | P1, P2, P3, P4, P5, T1, T2, T3, T4, T6, T7 | Headless saves and scene runs cover part of the path. Verify upgrade, forced interruption, low storage, crash/freeze, cold first play in airplane mode and performance on device. Good Eye and Takuzu Lab have daily play in source. |
| Unknown · listing and compliance | M1, Z1, Z2, Z4, O1, O3, O4, O5, O6, R1, R4, R5, R6 | Local metadata and assets exist. Verify the actual version, console fields, exact locale coverage, owner declarations, public links, binary network behavior and first-screen claims. The logged review notes and earlier declarations are partial evidence. |
| Unknown · measurement and people | E1, E2, Q1, Q2, Q3 | No candidate-linked independent physical playthrough, recruited session notes, verified reporting pipeline or fix retests found. No mature launch cohort supports a §19 verdict. |

## Per-game results

Every row inherits the shared dispositions above. “Play build 3” means sent for review according to the tracker. “No Play record” is a platform setup gap. The iOS build 4 missing recording applies across the catalog release package. Each device task is an audit probe to run. A probe identifies what could fail in play.

| Game | T5 source | Android tracker | Additional finding | First device probe |
|---|---|---|---|---|
| [akari-evening](../../games/akari-evening/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Read wall counts, distinguish lit cells from note marks, then place and undo a lamp. |
| [battleship-harbor](../../games/battleship-harbor/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | **U2 Fail** · [text sizing](../../games/battleship-harbor/scripts/main.gd#L241) | Read the row totals and fleet counts while placing and clearing a ship segment. |
| [bridge-isles](../../games/bridge-isles/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Select adjacent islands, cycle single and double bridges, and hear the updated counts. |
| [cage-hearth](../../games/cage-hearth/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Read cage operators and targets while entering an answer at a cage boundary. |
| [futoshiki-terrace](../../games/futoshiki-terrace/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Read inequality direction at the densest size, enter a value and undo it. |
| [good-eye](../../games/good-eye/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Make an intentional split, hear or read the score, then start the next board unaided. |
| [hidato-walk](../../games/hidato-walk/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Place a diagonal successor and distinguish editable digits from fixed givens. |
| [hitori-grove](../../games/hitori-grove/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Find a repeated digit and distinguish shaded, marked and undecided cells without color. |
| [kakuro-compass](../../games/kakuro-compass/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Select an intersection, identify both runs and their sums, then enter and undo a digit. |
| [kropki-pairs](../../games/kropki-pairs/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Tell the two dot types apart, inspect adjacent values and enter a digit. |
| [kuromasu-windows](../../games/kuromasu-windows/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Read a clue and trace its sight lines while toggling a neighboring block. |
| [loop-lantern](../../games/loop-lantern/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Toggle adjacent edges precisely, then diagnose a broken or disconnected loop. |
| [nonogram-canvas](../../games/nonogram-canvas/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Match row and column clues to a cell on the largest board and recover from a wrong mark. |
| [number-pyramid](../../games/number-pyramid/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | Play build 3 | — | Distinguish fixed totals, calculated totals and editable inputs during a solve. |
| [numberlink-paths](../../games/numberlink-paths/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | **U2 Fail** · [text sizing](../../games/numberlink-paths/scripts/main.gd#L148) | Select a numbered pen, distinguish paths without color and correct an accidental adjacent hit. |
| [nurikabe-bay](../../games/nurikabe-bay/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Tell separate islands from connected sea, then undo a mistaken cell assignment. |
| [odd-bloom](../../games/odd-bloom/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Identify the odd flower by structure and recover from an incorrect selection without losing context. |
| [one-path](../../games/one-path/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Revisit a node, detect a used edge and backtrack without reusing it. |
| [pipe-garden](../../games/pipe-garden/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Track pipe orientation and connected flow using shape or announcements on the largest board. |
| [quiet-camp](../../games/quiet-camp/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Cycle tent and grass marks, then identify which tree or clue the tent affects. |
| [quiet-shot](../../games/quiet-shot/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Adjust aim without a fine drag, fire, and explain the reflected path before retrying. |
| [renzoku-meadow](../../games/renzoku-meadow/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Read the adjacency marks at small size and distinguish fixed from editable digits. |
| [ripple-rooms](../../games/ripple-rooms/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Follow two nearby room boundaries and interpret the same-digit spacing rule. |
| [shikaku-garden](../../games/shikaku-garden/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Select opposite corners by tap and undo a rectangle that crosses a clue. |
| [skyline-steps](../../games/skyline-steps/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Associate each edge clue with its row or column and distinguish omitted clues. |
| [sliding-tiles](../../games/sliding-tiles/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Make and reverse a legal slide and identify the empty cell with the screen reader. |
| [star-atlas](../../games/star-atlas/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | **U2 Fail** · [text sizing](../../games/star-atlas/scripts/main.gd#L190) | Read region letters and rule text, toggle a star, then identify an adjacent-star conflict. |
| [takuzu-lab](../../games/takuzu-lab/docs/game-qa-master-checklist.md) | Pass · 7/7 + import | No Play record | — | Complete a clue-driven early move, request a hint and resume the daily board after interruption. |
| [thermometer-studio](../../games/thermometer-studio/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Identify the bulb end and intermediate fill state, then clear an accidental fill. |
| [vowel-garden](../../games/vowel-garden/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Try a second valid common-word completion and confirm the grader accepts it. |
| [word-ladder-lane](../../games/word-ladder-lane/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | **U2 Fail** · [text sizing](../../games/word-ladder-lane/scripts/main.gd#L139) | Read the start and target words and test a valid alternative next rung. |
| [word-search-shores](../../games/word-search-shores/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Select a diagonal word by tap, distinguish its highlight and return after backgrounding. |
| [word-square-studio](../../games/word-square-studio/docs/game-qa-master-checklist.md) | Pass · 6/6 + import | No Play record | — | Place a word with decoys visible, read columns, and recover from a mistaken placement. |

## Verification record

- Godot 4.7.2 official. Ran 33 imports and 199 test scripts from a clean archive of the source commit, using a per-title test save directory. All exited successfully with clean error scans.
- Import command was `godot --headless --path <game> --editor --import --quit`. Each script ran with `godot --headless --path <game> --script res://tests/<file>.gd`. An initial sandbox run could not write macOS Godot settings and saves. The rerun used isolated saves and succeeded. It exercised desktop headless source behavior.
- `python3 -m unittest discover -s tools/tests` passed 162 tests, including the loopback smoke tests on rerun. `python3 tools/store_catalog/check_i18n.py` checked 2,508 files with zero structural problems. `python3 tools/validate_ideas.py docs/ideas/candidates.csv` passed with zero measured popularity rows.
- Inspected project files, release metadata, store logs and test coverage. Physical devices, store consoles, native copy review and recruited player sessions were outside this audit’s available evidence. All game rows retain **age fit not validated**. The four text findings are source-level minimum violations. Other titles still need the rendered sizing check.
