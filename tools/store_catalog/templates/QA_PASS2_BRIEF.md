# Brief: QA pass 2 for one Godot game (G7 resume today's board, L9 themed chapters, L8 fresh boards)

Work in `games/<slug>/` (Godot 4.7.2, GDScript) and its generator `tools/levelgen/<slug>.py`.
Read first: `games/<slug>/DESIGN.md`, `scripts/main.gd`, `scripts/progress.gd` (or the game's
save script), `scripts/level_factory.gd` (or level data), `tests/test_daily_flow.gd`, and the
generator. Three tasks, in this order.

## 1. G7 — today's board survives closing the app

Today a half-finished daily board is lost when the app closes, because the daily state lives
only in memory (`journey_state` holds the journey while the daily copy is in `state`).
`scripts/daily_board.gd` (already in the game, shared — do not edit) stores it:
`DailyBoard.save(date, open, state)`, `DailyBoard.state_for(date)`, `DailyBoard.was_open(date)`.

- Whenever the game saves while today's board is open (its `_save()` or equivalent), also call
  `DailyBoard.save(Daily.today(), true, state)`. The journey save must stay exactly as now
  (the journey is never written from the daily copy).
- Leaving today's board (Back to my boards): `DailyBoard.save(Daily.today(), false, state)` before
  switching back, so re-entering the same day resumes the same entries.
- Entering today's board: after building the daily copy, if `DailyBoard.state_for(Daily.today())`
  is not empty, passes the game's own save validation (e.g. `Progress.validated(...)` — never
  trust the file) and is for the same board index, use its entries (and any other per-board
  fields the game saves); keep `unlocked` from the journey. Otherwise start the board fresh.
- On start (`_ready()` after the UI is built and the journey is loaded): if
  `DailyBoard.was_open(Daily.today())`, open today's board the same way the button does, so a
  player who closed the app mid-daily comes back to it.
- New test `tests/test_daily_resume.gd` on the real scene (`scenes/main.tscn` — use the same
  set-up and clean-up pattern as `tests/test_daily_flow.gd`; also call `DailyBoard.clear_all()`
  in clean-up): open today's board, make one or two real moves through the game's own move
  function (not by writing `state` directly), free the scene, instantiate a new scene, and assert
  it opened today's board with the same entries and that the journey save is unchanged; then
  press Back to my boards, free, instantiate again and assert it opens the journey; press Today's
  board and assert the same entries come back. Also assert that a saved daily state for another
  date is ignored (write it with `DailyBoard.save("2000-01-01", true, ...)`). Print a summary line
  `daily resume checks=N failures=M` and exit 1 on failure. Watchdog ≤ 60 s.
- Also save today's board as open when it is entered, so closing the app before the first move
  still reopens it.
- All tests share one `user://` folder, so a leftover open daily board makes the next scene test
  start in daily mode. `test_daily_resume.gd` must call `DailyBoard.clear_all()` before it quits,
  and every existing scene test that clears saves in its set-up (e.g. `test_daily_flow`,
  `test_scene`, `test_motion`) should also call `DailyBoard.clear_all()` there. Run the whole
  suite twice in a row to check the order does not matter.

## 2. L9 — themed chapters give a sense of journey

- New `scripts/chapters.gd` (`extends RefCounted`): `const SIZE := 10`, `const NAMES := [...]`
  with exactly `ceil(COUNT / 10)` chapter names, and static helpers
  `index_of(level: int) -> int`, `name_of(level: int) -> String`,
  `line(level: int, count: int) -> String` returning `"Chapter %d of %d · %s"`, and
  `is_last_in_chapter(level: int, count: int) -> bool`.
- Names: 1–3 words, at most 20 characters, all distinct, tasteful, in the game's own world and
  tone (read DESIGN.md § Promise and the board names), and they should read as a journey (a
  progression of places, seasons or times of day, in order — no jumping back a season).
  Do not reuse generic names from other games ("Morning Shore", "Harbor Lights", "Winter Pier"
  are taken). Adult tone: no "senior", no childish words, no pop-culture or brand names, no
  existing game or book titles.
- Show the chapter line on journey boards only (not on today's board), in a small muted label
  near the heading (reuse the game's text helper and font sizes ≥ 16 like other secondary
  labels; do not lengthen the heading itself). When a solve finishes the last board of a chapter,
  add "Chapter complete: <name>." to the solve message line the game already shows.
- New `tests/test_chapters.gd`: names count == ceil(COUNT/10), all distinct, ≤ 20 chars, no
  empty name; `line()` for boards 1, 10, 11 and COUNT; `is_last_in_chapter` true for boards 10,
  20, … and COUNT; on the real scene the chapter label shows the line for the journey board and
  is hidden or empty while today's board is open. Summary line `chapters checks=N failures=M`.
- `test_ui_sweep.gd`, `test_text_size.gd` and `test_contrast.gd` must still pass (the new label
  must fit at 375×667 with Larger text on).

## 3. L8 — the generator can add 20 new verified boards without code changes

- Add to `tools/levelgen/<slug>.py` a mode `--fresh SEED [--count N]` (default N = 20) that makes
  N new boards from a seed different from the shipped one, using the generator's existing board
  builder and **all** of its existing checks for shipped boards (unique solution / promised
  property, rules, duplicates under symmetry, word filters and reuse caps for word games). It
  must reject any board equal to a shipped board (same canonical key), must not write into
  `games/`, and must print one final line:
  `FRESH <slug> seed=<SEED> made=<N> verified=<N> shipped_duplicates=0 seconds=<T>`
  and exit 0 only when `made == verified == N`. Optional `--out PATH` writes the boards as JSON
  (only to a path the caller gives). Keep it under 5 minutes (use a smaller pool or one size band
  if the full schedule search is slow — fresh boards need not follow the idea schedule).
- If the generator cannot make new boards without new hand-written content (e.g. a fixed phrase
  or picture list), make `--fresh` produce what it can from the existing pools and say so in the
  report; do not invent large new content.
- Running the generator without `--fresh` must behave exactly as before: the level file it writes
  must be byte-identical (check with a diff against the current file).
- DESIGN.md: add a short "Content pipeline (L8)" paragraph with the command and the result line.

## Rules

- Touch only `games/<slug>/` and `tools/levelgen/<slug>.py`. Never edit shared helpers
  (`daily.gd`, `daily_board.gd`, `milestones.gd`, `display.gd`, `feedback.gd`, `motion.gd`,
  `safe_area.gd`, `hint_log.gd`) or shared tests (`test_contrast`, `test_ui_sweep`,
  `test_text_size`, `test_feedback`, `test_safe_area`, `test_daily_milestones`, `test_hint_log`,
  `test_daily_board`). Never change board content or order.
- **Do not run any git commands.** No simulator, browser or screenshot tools.
- Match each file's indentation (tabs vs spaces per file). Never weaken a check.
- Godot: `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. From `games/<slug>/`:
  `$G --headless --import`, then every `tests/test_*.gd`; all must exit 0 with no
  `SCRIPT ERROR` / `Parse Error`. Long runs: foreground with a timeout, or write to a file with
  an exit marker and poll the file; never wait with `pgrep -f`.
- Scratch files only in `/Volumes/SANDISK-Data/game-foundry/.claude/worktrees/store-catalog/.scratch/<slug>/`
  (delete when done), never `/tmp`.

## Report back (short, per game)

The chapter names; the `FRESH …` line; files changed; new tests; every test's rc; anything you
could not do and why.
