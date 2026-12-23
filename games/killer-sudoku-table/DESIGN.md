# Killer Sudoku Table: design system

Skills loaded for this build: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:procedural-gen`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
A calm, offline, ad-free, no-timer Killer Sudoku (9x9 with dashed cages and sums) for adults 40+ who already know Sudoku and want the next step up. This is a hypothesis to test with players, not proven demand; Version 1.0.0 is live on the App Store (2026-12); the Play listing is not yet created. The player job: a quiet half hour with a puzzle where every board falls to reasoning, a hint that shows the next deduction and says why in one sentence, and no guessing.

## Fantasy & context
A sheet of graph paper under a lamp: warm paper, graphite rules, a violet pen for your numbers and cages, a yellow highlighter on the square you are on.

## First 30 seconds
The app opens straight into Board 1 (Easy). A lone-number square is lit and the coach line teaches by doing:
1. "Tap a lit square to begin." (advances when you select a square)
2. "Pick its number below." (advances when you place a number)
3. "Groups add up to their corner number." (clears after your next number)

First real move: two taps (lit square, then the number equal to its corner total). Board 1 has a dozen single-square groups, so the first fill is fast; the first board finishes in a minute or two. Signature moment: the solved sheet with a drawn violet seal and a tick, then "Next board". No splash, streaks, timers, currency or ads.

## Core loop & pacing
Tap a square, tap a number (the same number again clears it). Notes turns the pad into pencil marks. Undo and Redo are unlimited and saved with the board. Hint lights the next deduction (target square with a double frame, the squares involved in yellow); tapping Hint again fills it. Cage sums (a setting, on by default) puts the digit sets that still fit the selected square's cage on the status line, without solving anything. Nothing is timed.

Rules as built (standard Killer Sudoku): each row, column and 3x3 box holds 1 to 9 once; each dashed cage holds different digits that add up to its corner total. Single-square cages are allowed (the total is the number). Placing a number clears that digit from the notes of its row, column, box and cage; Undo brings them back. Check as I go (a setting, off by default) slashes a wrong number immediately; with it off, a full board that is not right slashes the wrong numbers once.

### Today's board
One shared Medium board per local date, from the same generator and seed rule everywhere (a hash of the date text), so everyone on a day gets the same puzzle. It opens from the first button on the Boards sheet and has its own undo, redo, notes and progress. Playing it never changes the journey's board number, solved boards or progress. Solving it records the day for a calm streak that forgives one missed day; the solved sheet then offers "Back to the journey". The Boards sheet shows one calm status line near the button and no countdown, reminder or guilt message.

### Dots and Operators
Two more ways to play on the same sheet, for the same player: someone who likes a 9x9 grid, pencil notes and a reason for every number. They replace two rejected small games (Kropki Pairs and Cage Hearth) with full-size boards; see `docs/decisions/2026-12-23-merge-spam-rejected-games.md`. The rules came over, the boards did not.
- **One table, three sheets.** Same pad, notes, hints, undo and badges. Only the clue printed on the paper changes: a cage, a dot, or a cage with a sign.
- **Marks without colour.** White dots are open circles, black dots are filled. Starting numbers have a folded corner and sit on a shaded square.
- **First seconds.** One tap on a tab opens a board. One line gives the rule until the first number goes in: "White: one apart. Black: one is double." / "Each group makes its corner number with its sign."
- **Hints** look at a square in three steps a person can follow: its row, column and box; the numbers beside it or in its cage; what the empty squares there can still hold. Boards never need more than that.
- **Difficulty** is measured by the reasoning steps a board needs. Dots boards start with 18 to 26 numbers when Easy and with 1 to 3 when Hard.
- Today's board stays a Cages board. Leaving it returns to the mode the player came from.

### Milestones
Badges for boards solved on this device, in any mode, at 10, 25, 50, 100 and 150, and for all 180 boards. A player who earned Every Board when the game had 60 boards keeps it. A new badge adds one line to the solved sheet with a small drawn seal; the Boards sheet shows the badges earned and the next goal. Badges are never lost. Boards solved before milestones existed are credited without a popup.

## The puzzles
- `scripts/generator.gd`: seeded (same seed, difficulty and ramp give the same board). Deals a random grid, deals cages from a size mix per difficulty, then runs a local search that re-deals the cages around open cells until the solver's own propagation (cage sums, singles) fills the whole board. That proves one solution, and also that logic alone finishes it, so a hint always exists. Cost charges extra for given (single-square) cages.
- `scripts/solver.gd`: exhaustive backtracking with candidate masks, cage-feasibility memo and hidden/naked singles; `tests/test_rules.gd` re-proves every baked board unique with it and checks 90 generated boards (30 per difficulty).
- `scripts/logic.gd`: the human-style solver behind hints and grading, never guessing: cage sum, naked singles with cage combinations, hidden singles, cage combinations (a digit the cage must hold), the 45 rule and locked cages.
- Journey: 60 baked boards in `data/journey.json`. Boards 1-36 are three tiers of 12 (Easy, Medium, Hard), each ordered by a hardness score (fewer and larger cages, fewer given squares, more hidden-single and cage-combination steps), made by `dev/bake.gd`. Boards 37-60 alternate Medium and Hard, made by `dev/bake_extra.gd`. Boards 61 and up are dealt on demand from the generator (about 0.1 to 1 s).

| Difficulty | Cages (avg size) | Given squares | Largest cage |
| --- | --- | --- | --- |
| Easy | 37 to 42 (about 2.1) | up to 14 | 3 |
| Medium | 33 to 36 (about 2.4) | up to 8 | 4 |
| Hard | 30 to 33 (about 2.6) | up to 6 | 5 |

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| PAPER | #F1EEE5 | page |
| PAPER_DEEP | #E4DFD0 | tool keys, sheet wells |
| CELL | #FBF9F2 | board squares, number keys |
| INK | #1D2327 | sums, rules, text |
| INK_SOFT | #565D62 | secondary text, pencil notes |
| VIOLET | #4A3FA6 | your numbers, cage outlines, primary keys |
| VIOLET_DEEP | #2F2680 | pressed keys, selected-square frame |
| VIOLET_TINT | #E3E0F2 | row, column and box of the selected square |
| HILITE | #F7DE5A | selected square (highlighter) |
| HILITE_SOFT | #FBEEA6 | squares a hint is about |
| RED / RED_TINT | #B3261E / #F6DAD6 | a number that does not fit |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on (the board switches to pure black ink and outlines). Type: **Literata Bold** (title, numbers, number keys) + **Manrope** 500/800 (sums, labels, buttons), both OFL variable fonts in `fonts/`, pinned to a fixed weight by `Look.font`. Pairing not used by another catalog title.

Marks, never colour alone: a cage is a dashed outline with its total in the top-left corner (16 px, 18 px with Larger text); the selected square is a heavy frame as well as yellow; a hint target has a double frame; another square holding the same number gets a ring; a wrong number is slashed as well as red; a number-pad key shows a ring (the square holds it), a dot (it is a pencil note there) or a tick (all nine placed); Notes shows a dot when on. Every control carries an accessibility name; the board describes the selected square ("Row 4, column 4. Empty. Cage total 17.").

## Layout
Header (title, board label, "?" 48 px, Menu), the board (as wide as the screen, square), one status line, Undo / Redo / Notes / Hint (icon above a label), then the number pad in two rows of five (1 to 5, 6 to 9 and Erase), all at least 52 px tall. The pad sits at the bottom for thumb reach. At 375x667 the board is 359 px wide (cells 39.9 px) and everything fits; wide windows cap the board at 640 px. Phone landscape scrolls vertically (the board keeps a 270 px minimum).

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Place a number | digit pops in 0.18 s | none |
| Key / tool press | short press squash | none |
| Sheet opens | 0.18 s fade | none |
| Solved | confetti burst and seal | none |

## Audio direction
Kit sounds: soft tap, a place sound, a low error tone, a flourish for a solved board. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("34 of 81 filled.", "Lit square is next. Hint again fills it.", "17 = 8+9", "15 = 1+5+9, 1+6+8, 2+4+9 +5 more" (the cage line uses no words, so it reads the same in every language)). No exclamation marks, no praise for routine moves, no brain or health claims. Hint sentences name the rule they use: "This cage totals 7 and the other cells add to 4, so this cell is 3." / "In this row, 5 has no other place to go." / "The cage total 9, with its row, column and box, leaves only 4 here."

## Accessibility
16 px text floor (board totals included), Larger text, High contrast, Reduce motion, 44 pt or larger buttons (the number pad and tools are 52 to 60 px), safe-area insets, undo and redo, keyboard play (arrows, Tab, Enter), a Cage sums switch in the menu, and a "?" sheet with the rules in three drawn steps, a key to every mark and tool, and "Why?" for the last hint.

## Languages
Menus, rules, help, hints, coach lines and accessibility names come from `i18n/ui/<locale>.json` (76 locales, 121 strings), built into `i18n/strings.csv` by `tools/i18n_build.py`. The menu has a Language row ("Device language" first, then native names); the choice is saved with the game. Non-Latin scripts use device fonts with explicit fallbacks; Chinese uses bundled Noto Sans SC/TC subsets made by `tools/make_cjk_fonts.py` (OFL). Every translation is a machine draft, native review pending. Known gap: row/column/box names drop into hint sentences without grammatical case, which reads awkwardly in languages with noun cases or gender (for example bg, cs, et, fi, it, lt, ru, sv). `tests/test_locales.gd` checks every locale for missing keys, English leakage, overflow at 375x667 and 414x896 (Larger text on and off) and glyph coverage.

## Events
| Event | Trigger | Feedback |
| --- | --- | --- |
| Select square | tap or arrow keys | highlighter, row/column/box tint, cage sums line |
| Place number | number key | digit pop, place sound, light haptic |
| Note toggled | number key with Notes on | pencil mark, pad dot |
| Refused move | number with no square selected, a note on a filled square, erase on an empty one | low tone, one status line |
| Wrong number | Check as I go, or a full wrong board | slash and red |
| Hint (1st tap) | Hint | double frame and lit squares, "Why?" in the help sheet |
| Hint (2nd tap) | Hint again | fills the number |
| Undo / Redo | tool keys | previous or next state, notes included |
| Board solved | last correct number | seal, solve sound, solved sheet; milestone line at 10/25/50 and all 60 |
| Today's board solved | last correct number | solved sheet with "Back to the journey" |
| Language changed | Menu > Language | screen rebuilt in the new language |

## Known limits
- Dots and Operators have not been played by anyone outside the build: no device run, no players, no native review of their text. Demand is not validated.
- The review request is wired on the game's side, but the native iOS and Android plugins are not built, so it never appears yet.
- The page is laid out 896 units tall and scaled down on short phones. At 375x667 the tabs are 46 pt, but number keys are about 42 pt and corner totals about 12 pt. This was so before the modes.
- Boards after number 60 are dealt when opened: up to about 1 s on an M4 Mac, longer on an old phone (not measured).
- Every Easy Dots board uses the simplest reasoning step only; they differ by how many numbers they start with.
- Pencil notes are drawn at about 10 to 11 px (nine of them share a 40 px square), below the 16 px floor that every other text meets. The selected square's notes are echoed as dots on the number pad.
- The 81 squares are one drawn control, not 81 buttons: squares are 40 pt wide at 375, under the 44 pt button floor, and a screen reader hears the selected square's description but cannot step square by square.
- Difficulty is a hardness score (cage sizes, given squares, hidden-single and combination steps) tuned on generated boards; Hard is harder than Easy on average but all boards fall to the same logic, none needs the 45 rule or a guess.
- Not benchmarked against a competitor, not tested on a real device or with players. Age fit is not validated.
