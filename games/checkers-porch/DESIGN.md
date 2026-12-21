# Checkers Porch — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Build with [the new-title brief](../../docs/briefs/new-title-build-brief.md). Store name **Checkers Porch**; bundle `com.streamentry.checkersporch`.

## Why this game exists
Desk screen 2026-12-03 (`docs/research/five-new-titles-desk-screen-2026-12-03.md`): the U.S. "checkers" results are led by apps last updated in 2023 (87,967 ratings) and an ad-heavy runner-up (39 of 95 recent reviews mention ads); no new entrant since 2025 in the top results. Hypothesis: a calm, readable, ad-free checkers with a fair opponent that explains forced jumps. Not proof of demand.

## Fantasy & context
An evening game on a painted porch: haint-blue ceiling, a well-used board on a side table, a neighbour who plays fair. Adult, unhurried, no mascots.

## Rules (American checkers / English draughts — implement exactly)
- 8×8 board, play on the 32 dark squares. Represent the board as `Array` of 32 ints, index 0 = top-left dark square of the top row, reading left→right, top→bottom: `0` empty, `1` dark man, `2` dark king, `-1` light man, `-2` light king.
- The player is **Dark**, starts at the bottom (indices 20–31) and **moves first**. Light starts on 0–11.
- Men move one square diagonally forward. Kings move one square diagonally in any direction (no flying kings).
- Capture by jumping an adjacent enemy piece diagonally onto the empty square beyond. Men capture forward only; kings capture in all four directions.
- **Jumps are required** when any is available (setting "Jumps are required", on by default; off = casual: jumps are optional). When several captures exist the player may choose any of them (no majority rule).
- A multi-jump continues with the same piece while it can capture, and must be completed. A man reaching the far row is crowned and **the move ends** there, even if a king could jump on.
- Win: the opponent has no pieces or no legal move. Draw: 80 plies in a row with no capture and no man move, or the same position with the same side to move occurs a third time.
- `rules.gd` API (minimum): `start() -> Array`, `legal_moves(board, side, jumps_required) -> Array` (each move = `{"path": [from, to, to2…], "captures": [idx…], "crowns": bool}`), `apply(board, move) -> Array` (new array, never mutate), `winner(board, side_to_move, jumps_required) -> int` (1 dark, -1 light, 0 none), `is_draw(history) -> bool`.

## Two players on one phone
The Menu's "Two players · one phone" button sets the mode for the next game. Dark (bottom, Player 1, moves first) and Light (top, Player 2) take turns on the same board, and whoever is to move taps; the computer never moves. Plaques read "Dark · Bottom · Player 1" and "Light · Top · Player 2", the status line says whose move it is, and the hint names the side it is for. The result card says "Dark wins." or "Light wins." with the plies played. The mode keeps no records, ledger entries or neighbour streaks, so the neighbour records stay as they were; choosing a neighbour turns it off for the next game.

## Opponents (`ai.gd`)
Alpha-beta negamax with iterative deepening. Evaluation: man 100, king 160, +3 per row advanced for men, +6 for back-row guard men, +4 for centre squares, small mobility term. Three neighbours: **June** (gentle: depth 2, then picks randomly among moves within 40 points of the best), **Walt** (steady: depth 5), **Rosa** (sharp: depth 8). Hard budget: stop deepening at 25,000 nodes or 250 ms; return the best move from the last completed depth. Seeded RNG for June so tests are deterministic.

## First 30 seconds
Opens on the board, Dark to move, coach: (1) "Tap one of your dark pieces — the ones that can move are ringed." (2) "Tap a dotted square to move there." (3) "If you can jump, you must. The board shows which pieces can." Advances on those real actions. First game vs June.

## Core loop & pacing
Tap piece → legal pieces ringed, destinations dotted → tap destination (multi-jumps continue on the next tap; a single legal move auto-continues). Opponent replies after a short pause (0.5 s; 0 in headless). **Undo** takes back your move and the reply. **Hint** shows Rosa's best move as a soft arrow on the board; the status line only says the move is shown. The reason is one plain sentence (`scripts/hint_reason.gd`: it takes pieces, crowns a king, moves out of danger, cannot be jumped there, or is simply the strongest move Rosa sees), kept under "Why?" in the help sheet so the board never carries a paragraph. Tapping a non-capturing piece while a jump is required shows: "A jump is available — you must take it." and pulses the pieces that can jump.

**Help sheet.** A round "?" button (52 px, accessibility name "Help") sits in the header of every play screen. It opens a calm sheet (`scripts/help_sheet.gd`, opened through `scripts/sheets.gd`): "How to play" in three drawn steps, a key for every mark the board can show (drawn with the board's own piece and mark views), and "Why?" for the last hint. Close, or a tap outside, closes it and returns focus to the control that had it; Reduce motion removes the fade. The play screen carries no rule text beyond the coach.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `HAINT` | `#2E4A5C` | page background (porch ceiling blue) + `Look.grain(#000, .06)` | IVORY on HAINT 8.7:1 |
| `HAINT_DEEP` | `#24394A` | panels, sheets | IVORY 11.1:1 |
| `IVORY` | `#FBF6EC` | primary text, light pieces | |
| `MIST` | `#D9E4E8` | secondary text | 7.2:1 on HAINT |
| `BOARD_LIGHT` | `#F2E6CF` | light squares | |
| `BOARD_DARK` | `#7A2E26` | dark squares (barn red) | IVORY on it 8.7:1 |
| `INK` | `#1E1B18` | dark pieces, text on light surfaces | 13.9:1 on BOARD_LIGHT |
| `BRASS` | `#E8B84A` | primary keys, selection ring, crowns | INK on BRASS 9.3:1 |
| `LANTERN` | `#F2C36B` | highlight text on HAINT | 5.7:1 |
Pieces: drawn discs with a 2 px inner ring and soft drop shadow; kings carry a drawn brass crown glyph **and** a double ring (never colour alone). Selected piece: lifted + brass ring. Movable pieces: thin dashed ring. Destinations: a dot. Last move: faint path line. Taken here: after the neighbour captures, a faint dashed ring with a small × stays on each square where your piece was taken until your next tap.

**Type:** Alegreya (display: title, results, 700) + Nunito (UI: buttons, labels, 600/500). Pin weights with `Look.font`.

**Layout (portrait):** title row "Checkers Porch" + Menu; opponent plaque (name, temperament, captured count); the board, as wide as the screen allows minus 8 px each side (cells must be ≥44 px at 390 wide — use 8 px board margins, not 18); your plaque; action row: Undo · Hint · New game (New game confirms). Status line in words: "Your move", "Walt is thinking…", "Jump required".

## Motion language
Piece slides along its path (`tween` per hop, 140 ms), captured piece `pop`s out and fades; crowning: crown drops in with `celebrate` + chime — the **signature moment** ("Crowned"); illegal tap: `shake` + reason; win: board `sweep`, lantern glow, summary card "You won in 34 moves · 3 kings crowned" with **Play again** primary and "Choose a neighbour". Reduced motion: instant.

## Audio direction
Wooden clicks (place/tap), soft chime on crown/win, low error tone. No music loop.

## Accessibility
Each square is a Button with `accessibility_name` like "Row 3, column 4, your king" / "empty, you can move here". Text equivalents for every state. Undo always available on your turn. No timer.
- **Show pieces at risk** (Menu switch, off by default): your pieces the neighbour could jump next turn get a drawn notch on the rim (a shape, so not colour alone) and ", at risk" in the accessibility name.

## Copy voice
Neighbourly and brief: "Walt took two." "Your king is free." Never "YOU LOSE".

## Porch ledger
Seven quiet milestones, worked out from the saved records (`scripts/ledger.gd`, nothing extra saved except the most kings crowned in one won game, `best_kings`): First win, Beat June, Beat Walt, Beat Rosa, Three kings in one game, Ten wins, Twenty-five wins. A milestone earned during a game is named once on the result card ("New on the ledger: …"). The Menu lists all seven as "Done:" or "Not yet:" (the bundled fonts lack ✓ and ○, so words carry the state, not symbols or colour alone). Nothing expires and no streaks are kept. Next-neighbour key: after a win against June or Walt, the result card's primary button is "Play Walt next" or "Play Rosa next" and starts that neighbour's game at once; "Play again" becomes secondary. Any other result keeps the original card.

## Records
Per neighbour: wins, losses, draws; fewest moves to win. Saved.

## QA modes
`mid` (after 6 plies of a seeded game), `win` (staged won position with summary card), `menu`, `crown` (a man just crowned), `jump` (a position where a jump is required, after a refused tap), `risk` (the neighbour has just taken a piece, with Show pieces at risk on).

## Icon
Haint-blue field, a quarter of the board at an angle (barn red / cream squares), one ivory king with a brass crown resting on it.

## Key events (E2)
- `first_launch`: the game opens with no saved game.
- `game_start`: a game begins; carries the neighbour (June, Walt or Rosa).
- `player_move`: you complete a move (captures and crowns counted).
- `hint_shown`: Hint shows a suggested move.
- `undo`: Undo takes back your move and the reply.
- `game_end`: a game ends as `win`, `loss` or `draw`, with the move count.
- `neighbour_changed`: you pick a different neighbour for the next game.
- `setting_changed`: Reduce motion or Jumps are required is changed.

These names define proposed game-specific event measurements; they are not sent. Store reports provide platform totals, while configured native releases send the shared MAU statistics described above.

## Not doing
No online play, ads, coins, timers, streaks, leaderboards. Never use the names of other checkers apps.

## Open validation
Age fit not validated; demand unproven (desk screen only).
