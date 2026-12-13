# Mine Sweep Table — design system

Skills loaded for this build: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`, plus the AGENTS.md "Play-first screens" section and `docs/briefs/evergreen-presentation-brief.md`.

## Why this game exists
A calm, offline, ad-free, no-timer mine-clearing logic game for adults 40+ who already know the genre. The hypothesis to test with players is that the familiar game is better with big, readable squares, a first tap that is never a gamble, boards you can finish by reasoning alone, and a hint that teaches. It is not proven demand; no discovery entry or store listing exists yet (see AGENTS.md before registering one). The name avoids the trademark "Minesweeper"; descriptions may use the genre words "mine-clearing" or "minesweeper-style".

## Fantasy & context
A paper puzzle on a table in good light: pale paper tiles on a deeper paper board, one persimmon seal of colour, ink for everything that matters. Light theme by choice: the genre's default is a grey slab, and warm paper reads calmer and has more contrast headroom for 40+ eyes.

## First 30 seconds
The app opens straight into Beginner board 1 with every square hidden. A three-step coach line advances on the real action it teaches:
1. "Tap any square. The first is safe." (advances on your first dig)
2. "Switch to Flag, then mark a mine." (advances on your first flag, or after eight digs)
3. "Tap a number once its flags are set." (advances on your first chord)

First real move: one tap, which opens an area. Signature moment: when the last safe square opens, a persimmon double-ring "swept" stamp lands on the board, the flags ripple, and a short burst of paper confetti plays (none with Reduce motion), then the end sheet appears. No splash, streaks, currency, ads or timer.

## Core loop & pacing
Dig squares, read the numbers, flag mines, chord (tap a number whose flags match its count to open the rest). Nothing is timed (an optional timer is in the menu). Undo is unlimited while a board is in play and takes back digs, flags, chords and hints; a lost board can be undone exactly once, after which "Retry this board" replays the same layout.

Rules as built:
- First dig is always safe: that square and its eight neighbours hold no mine, so it opens an area. Boards are generated at the first dig from (seed, first square), so the same seed and first tap give the same board.
- Every generated board is checked by the deduction solver in `scripts/solver.gd` (single-number, subset and mine-count rules) and retried up to 500 times until it can be cleared with no guess; the solver and the in-game hint share that code, so "no guess needed" is enforced, not asserted. If 500 tries all fail the board is used anyway and `guess_free` is false (not observed in tests).
- Levels (columns are limited to 8 so squares stay 44 px or larger at 375 pt wide): Beginner 6 × 8, 6 mines; Intermediate 7 × 9, 10 mines; Advanced 8 × 10, 16 mines.
- Daily board: one seed per calendar day and level (device date).
- Flags are free (more flags than mines is allowed and shown by the counter going negative). A flagged square cannot be dug; lift the flag first.

## Retention (ethical)
"Boards cleared" in the menu. No streaks, daily pressure, currency, energy, notifications or ads.

## Visual system (light theme)
| Token | Hex | Use |
| --- | --- | --- |
| PAGE | #E8DCBF | page, with paper grain |
| PAPER | #F1E7D0 | hidden tile face, toolbar keys |
| PAPER_LIGHT | #FBF5E6 | sheets, text on dark fills |
| TILE_LIP / TILE_EDGE | #B9A57A / #9C8760 | tile lip (the raised edge), outlines |
| DUG | #D3C49C | the board, and every opened square |
| INK | #1E2A38 | text, mine body, active key |
| SOFT_INK | #46525F | secondary text |
| PERSIMMON | #D9532B | the one accent: flags, hint ring, mine core |
| PERSIMMON_DEEP | #AE3E1C | primary button fill (paper text 4.9:1), win stamp |
| Digits 1–8 | #1D4F91 #1B5530 #8F2D14 #5B2E86 #7A1F2B #0F5961 #1E2A38 #3F3F3F | all at least 4.5:1 on DUG, checked by `test_contrast` |

Type: **Literata Bold** (title, digits, counter; static OFL file) + **Figtree** variable (UI and body, pinned to weight 400 and 700 with `Look.font`), both OFL in `fonts/`. Not used by Gin Rummy Table (IBM Plex Serif + Atkinson Hyperlegible) or FreeCell Table (Fraunces + Nunito).

Marks, never colour alone:
- A hidden square is a raised tile with a lip; an opened square sits flat in the board.
- A number is a digit plus a row of dots that repeats the count (up to two rows of four).
- A flag is a drawn swallow-tail pennant on a pole; a mine is a drawn twelve-point burr; a crossed pennant marks a wrong flag; a persimmon-filled burr marks the mine you dug.
- The hint opens a square and lights it with a thick persimmon ring and a four-point spark; the number that proves it gets a dashed ink outline.
- The active mode key (Reveal or Flag) is pressed-in ink with paper text; the inactive one is a raised paper key.
All icons are original vector drawings in `scripts/icons.gd` (no copied trade dress, no Microsoft artwork or sounds).

## Layout
Header (title, board label, round "?" Help, Menu), an info row (mine counter with burr icon, a progress strip of safe squares opened, optional timer), the board, one status line, and a toolbar of four keys: Reveal, Flag, Hint, Undo, each a drawn icon above a one-word label, at least 80 × 56. The board centres in the space left; squares are 44 to 66 px. Design canvas is 375 × 667 (stretch mode expand), so on every phone the canvas is at least 375 wide and 667 tall and nothing sits past an edge.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Dig one square | pop | static |
| Dig an area | opened squares rise in, nearest first | snap |
| Flag | pop | static |
| Refusal | short shake on the square, plus a plain reason | reason only |
| Lost board | the board shakes, mines show | none |
| Won board | stamp lands, flags ripple, confetti | stamp static, no confetti |
Game state never waits for a tween.

## Audio direction
Vendored Kenney CC0 kit sounds (soft tap, place, a low error, a flourish for a win). Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words and usually fewer ("6 mines left to find.", "The lit square is safe.", "This 2 needs 1 more flag."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Play-first evidence (AGENTS.md)
- "?" Help button: round, 48 px, header, accessibility name "Help". Its sheet has three illustrated steps, an eleven-entry key (`help_key` group) covering every mark and toolbar icon, and "Why?" (`WhyLabel`) with the last hint in a sentence ("This 2 already touches two flags. Its other squares are safe.").
- Text budget on the play screen: title, board label, status line, counter and button labels only; at most 18 visible words in all at any state (`test_text_budget`).
- Fit: first and last (largest) board, fresh and mid-game, at 375 × 667, 390 × 844 and 414 × 896 in real canvas units: every control inside the screen, no scrolling, all squares at least 44 px (`test_board_fit`).
- Settings: Sound, Vibration, Larger text, High contrast, Reduce motion, Show timer (menu).
- Competitor comparison (taps to first move, words on screen, mistake handling) has not been done against a named competitor and no claim is made.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 px targets, visible focus rings, accessibility names on every cell ("Row 3, column 4, 2 mines nearby") and icon button, safe-area insets, no timer, no colour-only state.

## Known limits
- No long-press to flag; Flag mode is the only way (fewer accidental flags, slower for experts).
- At widths under 372 pt (some 360 dp Android phones) the 8-column boards shrink to about 40 to 43 px squares; the UI scale does not enlarge them.
- The daily board uses the device date, so players in different time zones may get different days.
- The solver is rule-based (three rules), so "no guess needed" means "solvable by those rules"; a human may find even shorter routes.
- Not tested on a real device or with players. Age fit is not validated. The icon is an engineering placeholder. No discovery.json, store copy or screenshots exist yet.
