Finish the ten merge-grid prototypes (GF-101–GF-110) to the studio launch-quality bar: Heat Run, Twin Frames, Made by Hand, Stomplands, Cutting Room, Spark & Ore, Orbit Decay, Right of Way, Attention Span, Monsoon Arcology (games/<slug>/).

ROLES: You (Opus) are master: plan, write exact specs, review every diff, re-run every test yourself, commit. Workers are Haiku subagents (Agent tool, model "haiku"), one game per worker, in parallel; a worker edits only games/<slug>/, never commits, never runs git stash. Re-run each worker's tests before trusting its report.

READ FIRST: AGENTS.md, DESIGN.md, docs/ideas/merge-grid-variants-2026-11-29.md (rules + trademark scrub, binding), docs/game-qa-master-checklist.md, docs/research/decision-log.md (latest merge-grid entries), games/sliding-tiles/ (reference project).

FOR EACH GAME, DONE MEANS:
1. Glyphs: every glyph renders without system-font fallback (draw shapes, or bundle an OFL font with license file and audit noted). A test asserts the glyph set.
2. Touch: board swipes never scroll the root ScrollContainer; verify with a scene test using InputEventScreenDrag.
3. Layout: screenshots at 320, 375, 414, 768, 1024 wide, portrait and landscape, at 100% and 150% text. No overlap, clipping or horizontal scroll; text >= 16 px; targets >= 48 px. Save PNGs under games/<slug>/docs/screenshots/ and look at them yourself.
4. iOS Simulator: build, launch, play 20 moves, capture a screenshot. Build outputs go to /Volumes/SSD, never the system disk (it is nearly full).
5. Accessibility: every tile and control has an accessible name; reduce-motion respected; no color-only cue; rule explained in How to play in plain words.
6. Docs: games/<slug>/docs/game-qa-master-checklist.md filled from the root checklist (mark human-only items "pending: needs adults 40+"); docs/store/STORE.md and en-US.json in the catalog format (no "2048", no franchise names, no health claims); README test commands current.
7. CI: a .github/workflows/<slug>-preview.yml modeled on sliding-tiles-preview.yml that imports and runs all tests headless.
8. All tests pass headless with Godot at /Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot, no SCRIPT ERROR lines; test_sim and test_greedy_sim medians recorded.

RULES: Don't change game rules unless a test or screenshot proves a defect; if you do, update the spec doc, add tests, and log it. Never use real brand/franchise names. Keep the 40+ audience defaults (no timers, unlimited undo, readable text). Don't fabricate demand, retention or playtest results; write "not validated" where they are missing. Files stay under 800 lines.

WORKFLOW: Batch 1 = 5 games in parallel, then batch 2 = 5. Per game: worker builds → you review + re-run → one commit → one PR per game on its own branch, with a test plan. Do not merge PRs, submit to any store, or touch signing/credentials. Append one decision-log entry summarising all ten when finished.

STOP when all ten PRs are open with green local tests and the checklist above, or report exactly what blocks a game (with the failing output) instead of guessing.
