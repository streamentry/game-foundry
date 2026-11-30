# Brief: QA pass for one Godot game (daily board, badges, level and undo checks, design doc)

You are improving **one** game in `games/<slug>/` (Godot 4.7.2, GDScript) so it passes
more of the studio QA checklist (`docs/game-qa-master-checklist.md`). The game already
has hints (`scripts/hints.gd`, `scripts/hint_log.gd`) and shared helpers you must use
but **not edit**: `scripts/daily.gd`, `scripts/milestones.gd`, `scripts/display.gd`,
`scripts/feedback.gd`, `scripts/motion.gd`, `scripts/safe_area.gd`. Read the header of
`daily.gd` and `milestones.gd` first, then the game's `scripts/main.gd`, its level
factory and `tests/`.

## 1. Today's board (checklist P3)

- Add a button **`Today's board`** (game's own button helper, `custom_minimum_size.y >= 44`,
  `accessibility_description` "Plays the same board as everyone today. Does not change your progress.")
  near the level navigation.
- Pressing it plays level `Daily.index_for(Daily.today(), COUNT)` in a **daily session**:
  remember the journey level first; the daily board must not change which boards are
  unlocked or the saved journey position. While in the daily session, the same button
  reads **`Back to my boards`** and returns to the journey level.
- Show `Daily.status_text(Daily.today())` in a small label (16 px+) under the button,
  refreshed after a daily solve.
- On solving the daily board: `Daily.record_solve(Daily.today())`, refresh that label,
  and let the normal solve celebration play. Hints in the daily session use the key
  `Daily.level_key(Daily.today())`.
- If the game already has a daily mode (Good Eye, Takuzu Lab), keep it, and only add
  the streak (`Daily.record_solve`) and `Daily.status_text` label if missing.

## 2. Badges and visible journey (checklist P2, P4)

- When a journey level is solved, call `Milestones.record(str(level_index), COUNT)`.
  If it returns a line, append it to the solve message.
- Add a label (16 px+) near the level heading showing `Milestones.badges_text(COUNT)`
  and `Milestones.next_text(COUNT)` (whichever are non-empty, joined by "  •  "),
  refreshed on every solve and level change.

## 3. Tests you add

- `tests/test_daily_flow.gd` using the real scene (`res://scenes/main.tscn`):
  `Today's board` exists and is ≥ 44 pt; pressing it loads the board for
  `Daily.index_for(Daily.today(), COUNT)`; unlocked count and journey level are unchanged;
  solving it (apply the level's reference solution through the game's move function, or
  press Hint twice repeatedly) makes `Daily.is_solved(Daily.today())` true and the label
  says "Today's board is solved."; `Back to my boards` returns to the journey level;
  solving journey level 1 calls Milestones (solved_count becomes 1) and the badge/next
  label shows "9 more boards to the First Ten badge.". Clean up: `Daily.clear_all()`,
  `Milestones.clear_all()`, `HintLog.clear_all()` and the game's progress file.
- **No duplicate levels (L3)** — add to `tests/test_levels.gd` (or a new
  `tests/test_level_symmetry.gd`): build a canonical key for every level that is the same
  for all 8 rotations/reflections of the board (square grids; for non-square or non-grid
  boards use the symmetries that apply, e.g. mirror only), and also the same under
  relabeling where symbols are interchangeable (region ids, pen/colour ids — canonicalize
  by order of first appearance; digits in arithmetic puzzles are NOT interchangeable).
  Expect all 60 keys to be distinct. **If you find duplicates, do not change levels —
  report the pairs.**
- **Undo returns the exact state (G4)** — `tests/test_undo_fuzz.gd`: on the real scene,
  1,000 times: snapshot the full game state (board entries and anything the move changes,
  e.g. `JSON.stringify(state)`), make one random legal move through the game's tap/move
  function, undo, and expect the snapshot to match. If the game has no undo (say so),
  test restart instead.

## 4. Colour is never the only signal (A2, X1)

Read how each cell/tile state is drawn (empty, marked, filled, error, solved,
selected). If any state differs from another **only by colour**, add a shape, symbol or
text (e.g. an outline, a dot, a ✕, a check, "error" in the accessibility name). Note in
your report what you checked and changed.

## 5. DESIGN.md sections (C1, G1, G6, L5, L6, L7, L9, E2)

Add or update these sections in `games/<slug>/DESIGN.md` (keep everything else):

- `## Promise` — one sentence: what the player gets and who it is for ("adults 40+;
  primary band to test: 50–64, unverified").
- `## Core loop` — a short ASCII loop: read board → decide → act → feedback → solve → next,
  naming this game's real actions.
- `## Level plan` — from the actual level data: board sizes/difficulty by level range;
  where each rule or twist first appears alone, then combined (introduce → test →
  combine); which levels are breathers (an easier board every 8–10 levels — name them; if
  the order has none, say so); level names are short and distinct (count them).
- `## Content runway` — boards × estimated minutes per board (state the estimate is
  unmeasured) = hours, and compare with the checklist target (10 hours at 15 min/day);
  say plainly if it falls short.
- `## Hints, daily board and badges` — how each works in this game.
- `## Events` — the events the checklist names (first launch, level start, level solve,
  level quit, hint, daily play) with where each happens in code; state that the game
  collects no analytics and measurement uses App Store Connect and Play Console reports.

## Rules

- Touch only files in `games/<slug>/`. Never edit the shared helpers listed above or
  shared tests (`test_contrast`, `test_ui_sweep`, `test_text_size`, `test_feedback`,
  `test_safe_area`, `test_daily_milestones`, `test_hint_log`).
- **Do not run any git commands.**
- Match each file's indentation (tabs **or** 4 spaces).
- Text ≥ 16 px; buttons ≥ 44 pt; plain warm English; no guilt or urgency wording.
- Never remove or weaken an existing check or test.
- Godot: `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. From `games/<slug>/`:
  `$G --headless --import`, then
  `for t in tests/test_*.gd; do $G --headless --script res://$t; echo "$t rc=$?"; done`.
  **Every** test must exit 0 with no `SCRIPT ERROR` / `Parse Error`. If the shared
  `test_ui_sweep.gd` or `test_contrast.gd` fails because of something you added, fix your
  layout or colours.

## Report back (short)

1. What you added for each of sections 1–5 (one or two lines each), and any duplicate
   level pairs found.
2. Files changed.
3. Each test file's rc and summary line, and anything you could not do.
