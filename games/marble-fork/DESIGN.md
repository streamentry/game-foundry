# Design — two paths, one quiet board

A dark teal ink (#263b3d) on parchment (#eae3d4), brass selection (#d8b16a), sage legal landing (#b5d0be), light holes (#fcf7eb). A/B are literal letters, occupied/empty use distinct solid and hollow symbols; no color-only instructions. Large 57px board rows, 48px controls, vertical scrolling, no timed input. The signature moment is finding both endings from the same board. Use system type in this slice; a production type pairing is pending. Reduced motion, haptics, safe area and larger text now come from the shared kit (see below). No reward currency or streak pressure. Screen story: one board, finish A, reset, finish B, send the challenge.

## Loop (G1)
Read the board → tap a marble (◉, brass) → legal landings show ◌ (sage) → tap a landing; the marble glides, the jumped marble dips and is removed → repeat until one marble is left → on the chosen letter: brass ring and a soft chime, the target button gains ✓ → try the other letter or go to the next board.

## Level plan (G6, L5, L6, L9)
60 boards in four named sets of 15 (`scripts/board_names.gd`): Orchard (1–15), Harbour (16–30), Quarry (31–45), Observatory (46–60). Boards 1–24 are the original playtest boards (2–9 marbles; board 1 teaches one jump). Boards 25–60 were added on 2026-12-04, ordered by marble count (10 → 13) and, within a count, by the number of reachable positions (456 → 9,836). Every board is checked in `tests/test_levels.gd` to finish on A and on B, with no duplicates or mirror copies. There are no dedicated breather boards yet (L6 open).

## Board marks (X1, A2)
| State | Symbol | Colour |
|---|---|---|
| Marble | ● | parchment cell |
| Selected marble | ◉ | brass #d8b16a |
| Legal landing | ◌ | sage #b5d0be |
| Empty hole | ○ | parchment cell |
| Finish letter | A / B suffix, 3 px ink border | — |
| Finished on the letter | 5 px brass border | brass |

## Motion and settings (F1–F4)
Shared kit vendored from `tools/store_catalog/templates/` (display, safe area, feedback, motion). Settings (one tap from the board): Reduce motion, Sound, Vibration, Larger text, High contrast. Jump: landing glide 180 ms ease-out, jumped marble alpha dip 220 ms; finish uses the kit celebration. Reduce motion makes every effect instant. Board state always updates before any animation.

## Journey (P2, P4)
Header line: "<Set> set · Finishes found N / 120 · Next mark at M finishes." Marks at 10, 25, 50, 100 and 120 finishes, announced once in calm copy. No streaks or timers.

## Events (E2, definitions only — nothing is collected)
first_launch, board_open (index, daily), jump, undo, restart, hint, target_change, finish (index, target), milestone (count), challenge_copied, settings_change.
