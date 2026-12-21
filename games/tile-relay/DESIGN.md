# Tile Relay design

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Positioning: a quiet desk of numbered ceramic tiles; precise, spacious, tactile. The signature event is a visible trace of a legal connection through an open river; selected tile has bracket text, not only color. No time pressure or compulsory streaks.
- Palette: deep teal ink #19383E, celadon paper #E9F2EF, ivory tiles #FFFDF4, peach route #F3C99A. Measured by `tests/test_contrast.gd`: ink on paper 10.98:1, on ivory 12.29:1, on pressed/disabled fill 9.31:1, on peach-tinted tile 8.02:1, on empty cell 5.48:1. Every Label and Button uses the ink colour.
- Typography: system sans prototype; 16 masthead, 18 caption and journey line, 19 rules, 20 status/actions, 23 tile digits, 28 ALL CLEAR stamp; larger setting 26 digits / 24 status / 20 journey / 34 heading. `tests/test_text_size.gd` enforces the 16 px floor. Production pairing and font licensing pending.
- Spacing: 14 margin inside the safe area (`scripts/safe_area.gd`, vendored verbatim from `tools/store_catalog/templates/`), 10 vertical rhythm, 3 tile gap, 48 logical minimum touch cells, explicit outer ring.
- Icon: two matching ceramic tiles linked by an elbow; original placeholder SVG, no store-ready asset claim.
- Screenshots: real captures only: first move, around the edge, undo from dead end, daily challenge, share board. Safe areas and large text at 375x667 and 414x896 still need device captures; screen reader and physical devices pending.

## Loop (G1)
Read the 4×4 board → tap a tile (brackets) → tap its match → if a clear route with at most two turns exists the pair is removed and the route is drawn; otherwise the status explains "No clear route" → after each removal a solver checks for a dead end and says so → eight pairs cleared shows ALL CLEAR → Next board. Undo and Restart are always available; Hint marks the first pair of a complete remaining solution.

## Board states (A2, X1: shape or text, never colour alone)
| State | Shape / text | Colour (secondary) |
|---|---|---|
| Tile | digit 1–4 on ivory | ivory |
| Selected | digit in `[ ]` brackets | peach tint |
| Route (last move or hint) | `·` dot in each route cell plus a drawn line | peach line with ink edge |
| Empty | blank, disabled | celadon-grey tint |
| Board cleared | ALL CLEAR stamp, status "All clear." | ink on ivory |
| Cleared boards strip | drawn filled disc for cleared, ring for not yet (`scripts/journey_strip.gd`), plus "N of 24 cleared" | ink |

## Motion (F1, F3, F4)
| Event | Motion | Reduce motion on |
|---|---|---|
| Pair connected | route line drawn, holds 0.25 s, fades over 0.45 s to alpha 0, then cleared | line stays static until the next tap; no tween |
| Board cleared | ALL CLEAR stamp (−6°) pops from 1.25× to exactly 1.0× in 0.18 s | appears at 1.0× instantly |
Every tween ends at its rest value (`tests/test_route_trace.gd`). Reduce motion is a visible button and persists. No audio or haptics yet.

## Boards and level plan (G6, L5, L9) — honest status
24 fixed boards, each with 8 pairs, a stored solution replayed by the Godot solver and an independent Python BFS. Boards are **not** ordered by verified difficulty and introduce no new mechanic over time; the only rule is the two-turn route. This misses G6/L5 (depth over time) and L1 (60 boards): adding mechanics or boards waits for the playtest gate in the research note. Each board has a short name (`Rules.BOARD_NAMES`, e.g. "First Light", "Ferry Steps", "Last Ferry"); the strip and calm milestone lines at 6, 12 and 24 practice boards give a visible journey (P2, P4). Daily clears do not count toward the strip.

## Persistence (G7, P1)
`user://tile_relay_v1.cfg`, section `state`, version 1. Keys: `practice`, `large`, `completed` (original); `reduced_motion`, `board_mode`, `board_index`, `grid`, `history` (added 2026-12-11). The current board and its undo history are saved after every removal and undo and restored on launch ("Welcome back. Board 05 is as you left it.") when `Rules.valid_resume` accepts them; a daily board is resumed only on the same UTC day. A cleared board is not resumed. Old saves without the new keys load unchanged (`tests/test_resume.gd`). Writes go to a temp file then rename.

## Events to measure later (E2) — proposed, not in the build
first_launch, board_start (mode, board), pair_removed, dead_end_shown, undo, hint, board_clear, challenge_copied, daily_play. The build sends no game-specific event funnel. Gameplay works offline; configured native releases send the shared MAU statistics described above. New game-specific event measurement needs privacy review.

## Quality gates (headless)
`test_rules` (24 boards, 192 removals), `test_scene`, `test_resume`, `test_route_trace`, `test_journey`, `test_contrast`, `test_text_size`, `test_safe_area`, `test_undo_fuzz` (1,000 seeded moves and undos plus double taps; G4, F2), and `tests/check_content.py`. Tests that write `user://` delete the save first and last.
