# Reversi Table — design system

Build with [the new-title brief](../../docs/briefs/new-title-build-brief.md). Store name **Reversi Table**; bundle `com.streamentry.reversitable`. Idea row IR-023 (`docs/ideas/idea-registry.csv`). Status: proposal, not player-validated, age fit unknown.

## Why this game exists
U.S. App Store desk screen 2026-12-20 (iTunes Search API, query "reversi offline", plus recent-review feeds): the leader "Reversi." (Optime, 2,196 ratings, 4.56) was last reviewed in the feed with complaints that it skips the player's turn without saying why, "cheats" (the computer seems to move twice), difficulty jumps from easy to unbeatable, ads and a clipboard-read warning; another reviewer says it "is Othello, not Reversi". Hypothesis, not proof of demand: a calm, ad-free Reversi whose pass rule is **shown, not silent**, whose opponent is visibly fair (every move is replayed disc by disc), and which names the exact variant it plays. Full evidence in `docs/discovery.json`.

## Fantasy & context
A walnut game table under a lamp, a celadon felt board, bone and ink discs that flip with a soft click. Adult, unhurried, no mascots.

## Rules (documented variant — implement exactly)
Two-player disc-flipping game on an 8×8 board, played against a computer opponent or a second person on the same phone.
- Cells indexed 0–63, row-major, index 0 = top-left (`row = i / 8`, `col = i % 8`). Values: `0` empty, `1` Ink (the player, moves first), `-1` Bone (the opponent).
- **Start:** four discs in the centre, the modern fixed start: Bone on d4 (index 27) and e5 (index 36), Ink on e4 (index 28) and d5 (index 35). **Ink moves first.**
- **A legal move** places one of your discs on an empty cell so that, in at least one of the eight directions, a run of one or more opponent discs lies directly next to it and is closed at the far end by one of your discs. Every such run is flipped.
- **Pass:** if the side to move has no legal move it passes, and the other side moves again. The game never skips a move silently: the board shows a "No move — passes" banner naming who passed and the status line explains why (see Core loop). A player with a legal move can never pass.
- **End:** when neither side has a legal move (including a full board or an empty colour). More discs wins; equal counts are a draw. (The result card names this variant: "Four-disc start, passes allowed" — the standard Othello rules, which many apps call Reversi.)
- `rules.gd` API (minimum, static, pure): `start() -> Array` (64 ints), `legal_moves(board, side) -> Array` of `{"cell": int, "flips": Array[int]}`, `apply(board, side, cell) -> Array` (new array, never mutate; returns the input unchanged if illegal), `has_move(board, side) -> bool`, `is_over(board) -> bool`, `count(board, side) -> int`, `winner(board) -> int` (1, -1 or 0 draw, only when over), `next_side(board, side_just_moved) -> int` (the side to move next, or 0 when over — handles passes).

## Two players on one phone
Menu → "Two players · one phone" sets the mode for the next game: Ink (bottom, Player 1, moves first) and Bone (top, Player 2) alternate on the same board; the computer never moves. Plaques read "Ink · Player 1" and "Bone · Player 2"; the hint names the side it is for. No records or ledger entries are kept in this mode.

## Opponents (`ai.gd`)
Alpha-beta negamax with iterative deepening over `rules.gd`. Evaluation: positional weight table (corners +100, X-squares −25, C-squares −10, edges +5 to +10, centre ≈ 0) + mobility difference (×5) + disc difference only in the last 10 empties (exact solve in the last 8 empties). Three neighbours: **Iris** (gentle: depth 1, then picks randomly among moves within 30 points of the best; seeded RNG), **Marek** (steady: depth 4), **Odile** (sharp: depth 7). Hard budget: stop deepening at 30,000 nodes or 250 ms; return the best move from the last completed depth. Deterministic for a given seed. Pure function: `choose(board, side, level, rng) -> int` (cell index, or −1 if no move).

## First 30 seconds
Opens straight on the board, Ink to move; legal cells are marked with a dot. Coach (three steps, each advances on the real action): (1) "Tap a dotted cell to place a disc." (2) "Discs you trap between yours turn over." (3) "No move? The game passes for you and says so." The first game is against Iris. First result in about a minute is not required (games take ≈5 minutes); the signature moment fires on the first move.

## Core loop & pacing
Tap a dotted cell → your disc drops and the trapped discs flip one ring at a time (outward from the placed disc, 70 ms stagger) → the opponent replies after a short pause (0.6 s; 0 in headless) and its flips replay the same way, so you always watch what happened. A cell that is not legal shakes and shows one short reason in the status line ("Nothing to flip there"). **Pass:** a banner "Marek has no move — you go again" (or "No move for you — Marek goes again") shows for 1.4 s and stays in the status line; in two-player mode it names the colour. **Undo** takes back your move and the reply (all the way to your last turn; never during playback). **Hint** shows Odile's best move as a soft ring with the flips it would make drawn as small arrows; the one-sentence reason (corner, takes the most edge discs, leaves the opponent fewest moves, or simply best) lives under "Why?" in the help sheet. The play screen carries no rule text beyond the coach. Counters: two disc counts that update with each flip (drawn disc + number), no timer.

**Help sheet** (`scripts/help_sheet.gd`, opened through `scripts/sheets.gd`): a round "?" button (52 px, accessibility name "Help") sits at the same place in the header of every play screen. The sheet has "How to play" in three drawn steps, a key for every mark the board can show (legal dot, last-move ring, hint ring, flip arrow, corner marker, pass banner — drawn with the board's own views) and "Why?" for the last hint. It closes with one tap and returns focus to the control that had it. Reduced motion removes the fade.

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
Discs are drawn (no art assets): a flat disc, 2 px inner ring, soft drop shadow; **Bone** discs have a dot-less face, **Ink** discs have a BONE outer ring and a small centre dimple so the two sides never depend on colour alone. Legal move: a small ring-dot; last move: LAMP ring; corners carry a tiny LAMP corner tick (they are the strong squares) — each also named in the help key.

**Type:** IBM Plex Serif (display: title, counts, results; Bold 700) + Lato (UI: buttons, labels; Regular/Bold), static files, `Look.font`. Not shared with any other game's pairing.

**Layout (portrait, 414×896 and 375×667):** header row "Reversi Table" + "?" + Menu; opponent plaque (name, temperament, disc count); the board, full width minus 8 px each side (cells ≥ 44 px at 375 wide: 8×44 = 352 ≤ 359); your plaque; action row Undo · Hint · New game (New game confirms). Status line in words: "Your move", "Marek is thinking…", "Marek has no move — you go again".

## Motion language
| Event | Motion | Reduced motion |
|---|---|---|
| Place | disc drops 6 px with a soft shadow, `place.wav` | instant |
| Flip | discs turn over by squashing scale-x to 0 and back with the colour swap at the midpoint, 160 ms, 70 ms ring stagger, `tap.wav` per ring | instant colour swap |
| Corner taken | brief LAMP glow ring + `chime.wav` — the **signature moment** ("Corner") | instant ring, no glow |
| Pass banner | slides in 120 ms, holds 1.4 s | appears, no slide |
| Illegal tap | `shake` 80 ms + `error.wav` + reason | no shake, reason only |
| Win | discs ripple colour across the board, card "You won 38–26 · Four-disc start, passes allowed" with **Play again** primary and "Choose a neighbour" | no ripple |

## Audio direction
Wooden clicks (place/tap), soft chime on corners and win, low error tone. No music loop. All sounds switch off in Menu; a haptic tick on place, switchable.

## Copy voice
Dry, plain, kind. Short sentences, no exclamation marks, no "brain training". Examples: "Your move.", "Nothing to flip there.", "Odile took the corner. Fair play." Adults 40+ are not a punchline.

## Nudge voice
One reviewed bank of ≥ 20 lines per nudge type, rotated, never in a session, quiet hours respected, caps 1/day and 3/week, paused after two ignored nudges. Types: "unfinished game" ("You left Marek two discs ahead and one corner short.") and "daily return" ("The board is set. Ink to move."). No streak threat, no countdown. Asked for permission only after the first finished game, with a "Not now".

## Settings (Menu)
Two players · one phone; Neighbour (Iris / Marek / Odile); "Show legal moves" (on); "Show flip arrows on hints" (on); sound; haptics; larger text; high contrast; Reduce motion (`ReduceMotionToggle`, exactly one); language picker; "Share anonymous usage statistics" (on by default, bound to the `FoundryTelemetry` consent); How to play. No timer, no ads, no account.

## Accessibility
Each cell is a Button with `accessibility_name` like "Row 3, column 4, ink disc" / "empty, legal move, flips 2". The status line mirrors every pass and result in text. Undo always available on your turn. No timer. No colour-only state (see discs, marks, corners).

## Save
`user://playtest_v1.json`, `{"version":1,"state":{board, side_to_move, mode, level, history, counts, coach_step, settings}}`, atomic write, every field validated; corrupt or old saves load as a fresh game.

## Extra QA modes
`qa_mode("pass")` builds a position where the computer must pass and shows the banner; `qa_mode("corner")` shows the corner moment; `qa_mode("help")` opens the help sheet.

## Simulation test
200 seeded AI-vs-AI games (all three levels against each other) terminate within 60 placements + passes each, finish with `is_over`, and the disc counts sum to ≤ 64 and match `winner`. A brute-force check on 500 random positions verifies `legal_moves` against an independent naive flip scanner.

## Icon direction
Deep walnut ground, a celadon square, one bone disc half-flipped into an ink disc (the flip), a single LAMP corner tick. Geometric, no text. Concept art from `image_gen` is optional; the script `art/make_icon.py` produces the shippable fallback.

## Screenshot story
1 Opening board with legal dots, 2 A flip in progress, 3 Taking a corner, 4 The pass banner ("No move — you go again"), 5 Help sheet with the key, 6 Result card with the variant named. Real captures only.

## Not doing
No timer, ads, purchases, accounts, online play, rewards, streak pressure or energy. No claim of cognitive benefit. No competitor or trademark names in copy or code (the product is called Reversi Table; the variant line says "Four-disc start, passes allowed"). No hidden difficulty adjustments: the opponent never changes strength mid-game, never skips a move silently and never plays two moves in a row unless the other side must pass.
