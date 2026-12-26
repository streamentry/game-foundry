# Reversi Table — design system

Build with [the new-title brief](../../docs/briefs/new-title-build-brief.md). Store name **Reversi Table**; bundle `com.streamentry.reversitable`. Idea row IR-023 (`docs/ideas/idea-registry.csv`). Status: built 2026-12-26, not player-validated, age fit unknown.

## Why this game exists
U.S. App Store desk screen 2026-12-20 (iTunes Search API, query "reversi offline", plus recent-review feeds): the leader "Reversi." (Optime, 2,196 ratings, 4.56) was last reviewed in the feed with complaints that it skips the player's turn without saying why, "cheats" (the computer seems to move twice), difficulty jumps from easy to unbeatable, ads and a clipboard-read warning; another reviewer says it "is Othello, not Reversi". Hypothesis, not proof of demand: a calm, ad-free Reversi whose pass rule is **shown, not silent**, whose opponent is visibly fair (every move is replayed disc by disc), and which names the exact variant it plays. Full evidence in `docs/discovery.json`.

## Fantasy & context
A walnut game table under a lamp, a celadon felt board, bone and ink discs that flip with a soft click. Adult, unhurried, no mascots.

## Rules (documented variant — implement exactly)
Two-player disc-flipping game on an 8×8 board, played against a computer opponent or a second person on the same phone.
- Cells indexed 0–63, row-major, index 0 = top-left (`row = i / 8`, `col = i % 8`). Values: `0` empty, `1` Ink (the player, moves first), `-1` Bone (the opponent).
- **Start:** four discs in the centre, the modern fixed start: Bone on d4 (index 27) and e5 (index 36), Ink on e4 (index 28) and d5 (index 35). **Ink moves first.**
- **A legal move** places one of your discs on an empty cell so that, in at least one of the eight directions, a run of one or more opponent discs lies directly next to it and is closed at the far end by one of your discs. Every such run is flipped.
- **Pass:** if the side to move has no legal move it passes, and the other side moves again. The game never skips a move silently: the status line names who passed and why (see Core loop). A player with a legal move can never pass.
- **End:** when neither side has a legal move (including a full board or an empty colour). More discs wins; equal counts are a draw. (The result card names this variant: "Four-disc start, passes allowed" — the standard Othello rules, which many apps call Reversi.)
- `rules.gd` API (minimum, static, pure): `start() -> Array` (64 ints), `legal_moves(board, side) -> Array` of `{"cell": int, "flips": Array[int]}`, `apply(board, side, cell) -> Array` (new array, never mutate; returns the input unchanged if illegal), `has_move(board, side) -> bool`, `is_over(board) -> bool`, `count(board, side) -> int`, `winner(board) -> int` (1, -1 or 0 draw, only when over), `next_side(board, side_just_moved) -> int` (the side to move next, or 0 when over — handles passes).

## Two players on one phone
Menu → "Two players, one phone" sets the mode for the next game: Ink (left plaque, Player 1, moves first) and Bone (right plaque, Player 2) alternate on the same board; the computer never moves. The hint names the side it is for. Only the number of finished two-player games is kept.

## Opponents (`ai.gd`)
Alpha-beta negamax with iterative deepening over `rules.gd`. Evaluation: positional weight table (corners +100, X-squares −25, C-squares −10, edges +5 to +10, centre ≈ 0) + mobility difference (×5) + disc difference only in the last 10 empties (exact solve in the last 8 empties). Three neighbours: **Iris** (gentle: depth 1, then picks randomly among moves within 30 points of the best; seeded RNG), **Marek** (steady: depth 4), **Odile** (sharp: depth 7). Hard budget: stop deepening at 30,000 nodes or 250 ms; return the best move from the last completed depth. Deterministic for a given seed as long as the time limit is not reached; on a slow phone Odile may look less far ahead. Pure function: `choose(board, side, level, rng) -> int` (cell index, or −1 if no move).

## First 30 seconds
Opens straight on the board, Ink to move, against Iris; legal squares carry a ringed dot. The coach speaks in the status line, so it never moves the board: (1) "Tap a dotted square to place a disc." (2) "Discs you trap between yours turn over." (3) "No move? The game passes for you and says so." Each line advances on the real action it teaches. (The first draft used a card that pushed the buttons off a 375 x 667 phone.)

## Core loop & pacing
Tap a dotted square, your disc drops and the trapped discs flip one ring at a time (outward from the placed disc, 70 ms stagger). The opponent answers after 0.6 s and its flips play the same way. A square that is not legal shakes and the status line gives one short reason.

**Double turns.** When a side has no move the status line says so ("You have no move, so Marek goes again."). When the other side has just played two or more moves in a row, the placed discs carry 1, 2, 3 and the line reads "You had no move, so Marek played 2 in a row." It is derived from the history, so it is still there after a relaunch.

**Again** replays the other side's last turn from the board before it, move by move. It changes no state and no save; a tap, Undo or Hint ends it at once. With Reduce motion it shows the numbered end state. `board.gd last_turn()` is the pure part.

**Undo** takes back your move and the reply, until the game is over. **Hint** rings Odile's move and draws an arrow to every disc it turns; "?" then opens with the reason.

**Reasons are facts.** `hint_reason.gd explain()` returns the first one that is true: a corner; the exact final margin (6 or fewer empty squares after the move, both sides solved exactly, and only when no other move is better); the other side must pass; it closes a corner to the other side; it leaves them the fewest moves; it does not open a corner while another move does; an edge square; the number of discs turned. `tests/test_hint_reason.gd` recomputes every one from `rules.gd` alone. The limit is 6 because 7 took 0.37 s at worst on a Mac.

**Help sheet:** "?" (48 px, accessibility name "Help") sits in the header. Three drawn steps, a key for every mark, the rules in full, and "Why?" (first when a hint was just used). It closes with one tap and gives focus back. A result that arrives while a sheet is open waits until it closes.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `WALNUT` | `#2E2420` | page background + `Look.grain(#000, .06)` | BONE 13.1:1, SMOKE 8.4:1 |
| `WALNUT_DEEP` | `#241C19` | panels, sheets | BONE 14.5:1, SMOKE 9.2:1 |
| `BONE` | `#F3EEE2` | primary text, bone discs, legal dots | 5.5:1 on FELT |
| `SMOKE` | `#CBBFAE` | secondary text | 8.4:1 on WALNUT |
| `FELT` | `#35695A` | board surface (celadon green) | |
| `FELT_LINE` | `#234A3F` | grid lines | decorative |
| `INK` | `#16181D` | ink discs, text on light/accent surfaces | 15.3:1 vs BONE; ink discs carry a 2 px BONE ring (INK on FELT is only 2.8:1, so never rely on fill alone) |
| `PERSIMMON` | `#E8814A` | primary keys, selection, hint ring | INK on PERSIMMON 6.5:1; PERSIMMON on WALNUT 5.5:1 |
| `LAMP` | `#F5D36B` | last-move ring, corner marker, highlight text | 10.4:1 on WALNUT; 4.3:1 on FELT (non-text, with shape) |
Discs are drawn (no art assets) and two-faced: the rim under each disc is the other side's colour, as on a real one. **Bone** discs are plain, **Ink** discs have a BONE outer ring and a small centre dimple, so the two sides never depend on colour alone. Replay numbers: LAMP on a WALNUT_DEEP plate. Legal move: a small ring-dot; last move: LAMP ring; corners carry a tiny LAMP corner tick (they are the strong squares) — each also named in the help key.

**Type:** IBM Plex Serif (display: title, counts, results; Bold 700) + Lato (UI: buttons, labels; Regular/Bold), static files, `Look.font`. Not shared with any other game's pairing.

**Layout (portrait; canvas 375 x 600, the window an iPad gives an iPhone app):** header "Reversi Table", "?", Menu; two plaques side by side, you first (pointer and LAMP edge on the side to move, disc, name, count; a second line with the side or temperament on screens of 740 pt and taller); the board, the largest square that fits (squares of at least 40 px at 375 x 600 and 44 px from 375 x 667); a status line two lines high whatever it says; Undo, Hint, Again. When the game is over, New game takes the place of Hint and Again. On tall screens the board and status line stay together with the free height around them. No scrolling to play (`tests/test_fit.gd`). Arabic and Hebrew mirror the page, never the board.

## Motion language
| Event | Motion | Reduced motion |
|---|---|---|
| Place | disc drops 6 px with a soft shadow, `place.wav` | instant |
| Flip | discs turn over by squashing scale-x to 0 and back with the colour swap at the midpoint, 160 ms, 70 ms ring stagger, `tap.wav` per ring | instant colour swap |
| Corner taken | brief LAMP glow ring + `chime.wav` — the **signature moment** ("Corner") | instant ring, no glow |
| Pass | the status line slides in 120 ms with a LAMP edge for 1.4 s; the words stay | appears, no slide |
| Again | the moves of the last turn, 0.5 s apart | numbered end state at once |
| Illegal tap | `shake` 80 ms + `error.wav` + reason | no shake, reason only |
| Win | discs ripple colour across the board, card "You won 38–26", the rule variant, your record against that neighbour, **Play again**, "See the board", "Choose an opponent" | no ripple |

## Audio direction
Wooden clicks (place/tap), soft chime on corners and win, low error tone. No music loop. All sounds switch off in Menu; a haptic tick on place, switchable.

## Copy voice
Dry, plain, kind. Short sentences, no exclamation marks, no "brain training". Examples: "Your move.", "Nothing to flip there.", "Odile took the corner. Fair play." Adults 40+ are not a punchline.

## Nudge voice
A dry, kind neighbour at a table under a lamp. What is unusual about it: the neighbour never asks you back. They have put the kettle on, they are pretending not to look at the board, and the game simply keeps. Two types, 24 lines each in `scripts/nudges.gd`: "unfinished" (you have moved and the game is open) and "close_game" (you lost by 6 discs or fewer). Limits come from the shared scheduler and a simulated 30 days (`tests/test_nudge_rules.gd`): one a day, three a week, quiet hours, a pause after two ignored ones.

**Not shipped as a feature.** No build carries a native notification bridge, so nothing is offered or sent, and the switch stays hidden. No person has read the lines yet; that comes before any of them is sent.

## Settings (Menu)
New game; opponent (Iris, Marek, Odile) or two players, from the next game; finished games (won, played and drawn against each neighbour; no streaks, no rating); show legal moves; show arrows on hints; Reduce motion; sound; vibration; larger text; high contrast; "Share anonymous usage statistics" (in builds that can send them); language; backup (copy or restore as text); show the first tips again.

The Menu ends with two links that open in the browser and leave the Menu open: Privacy policy and Support (`tests/test_menu_links.gd`). With "Show legal moves" off, the "?" sheet speaks of empty squares and shows no dot.

## Accessibility
Each cell is a Button with `accessibility_name` like "Row 3, column 4, ink disc" / "empty, legal move, flips 2". The status line mirrors every pass and result in text. Undo always available on your turn. No timer. No colour-only state (see discs, marks, corners).

## Save
`user://playtest_v1.json`, `{"version":1,"state":{...}}`, atomic write, every field validated in `save.gd parse()`. Saves of the first draft load. A damaged board or history starts a fresh game and keeps settings and records. Every finished game is counted once, also when the app was closed before the count. The backup is the same state as one line of JSON; the review request's own limits are kept in a separate file.

## Languages
37, listed in `scripts/i18n.gd`; English is the source (`i18n/ui/en.json`), the rest are machine drafts, **native review pending**. Build: `tools/i18n_extract.py`, `tools/i18n_build.py`, `tools/make_cjk_fonts.py`. Changing the language rebuilds the screen and keeps the game.

## Extra QA modes
`scripts/qa_stage.gd`: coach, mid, hint, why, pass, again, corner, two, win, lose, board, menu, help; options after "+": `large`, `contrast`, a language code (`again+large`, `menu+de`).

## Simulation test
200 seeded AI-vs-AI games (all three levels against each other) terminate within 60 placements + passes each, finish with `is_over`, and the disc counts sum to ≤ 64 and match `winner`. A brute-force check on 500 random positions verifies `legal_moves` against an independent naive flip scanner.

The games are split over `tests/test_sim_a.gd`, `test_sim_b.gd` and `test_sim_odile.gd`, which can run side by side, each with its own HOME.

## Icon direction
A bone disc in mid-flip, its ink underside showing, above an ink disc on the felt; lamp light from the upper left. Rendered by `art/make_icon.py`, a small ray marcher with no third-party art; `tools/brand/brand_kit.py` makes the launcher icons and store graphics from it.

## Screenshot story
`tools/brand/shots.json`: the board, a double turn explained, a hint, its reason, a corner, two players, the result, the menu. Real captures only.

## Not doing
No timer, ads, purchases, accounts, online play, rewards, streak pressure or energy. No claim of cognitive benefit. No competitor or trademark names in copy or code (the product is called Reversi Table; the variant line says "Four-disc start, passes allowed"). No hidden difficulty adjustments: the opponent never changes strength mid-game, never skips a move silently and never plays two moves in a row unless the other side must pass.
