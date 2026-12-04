# Game improve run 20261204-1703 — Matchstick Post

Game: `games/matchstick-post` (never improved before; first alphabetically among never-improved Godot games). Ideas and acceptance criteria: [ideas-20261204-1703.md](../../games/matchstick-post/docs/improvements/ideas-20261204-1703.md). Status of every idea: shipped in code, **not player-validated**.

## Ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | Every stick state readable without colour (dashed empty slots at 3.8:1, raised lifted stick with ring, drawn check mark + SOLVED) | Shipped | A2, X1, U4 |
| 2 | Three-step hint ladder (number → stick → destination), button shows step | Shipped | G8, D4 |
| 3 | Fix ledger ("Found: …" / "Missing: ? + ? = ?") and 28 original postcard place names | Shipped | P2, L9 |
| 4 | Postmark solve moment (0.28 s slide, 0.18 s stamp) with persisted Reduce motion toggle | Shipped | A6, H5, F3, F4, X4 |
| 5 | Route line, milestones at 5/10/20/28 complete practice puzzles; DESIGN.md loop, states, motion, level plan, event list | Shipped | P2, P4, G1, E2 |

Review changes made by Opus: replaced the "✓" glyph with a drawn check mark (the fallback font may lack U+2713); sized the postmark ring from the measured word width after a capture showed "POSTED" crossing the ring; calmed three exclamation marks in result copy ("Correct.", "New fix.", "All fixes found.") for D4. Save format stays version 1; the new `reduce_motion` key defaults to off-means-motion-on, so old saves load (tested).

## Files changed

`games/matchstick-post/`: `scripts/board.gd`, `scripts/main.gd`, `scripts/rules.gd`, new `scripts/puzzle_names.gd`, new tests `test_board_states.gd`, `test_hints.gd`, `test_ledger.gd`, `test_motion.gd`, `test_journey.gd`, `DESIGN.md`, `docs/improvements/ideas-20261204-1703.md`, plus Godot `.uid`/`.import` sidecar files. `docs/research/decision-log.md` (one line).

## Tests (run 2026-12-04, Godot 4.7.2, macOS, from `games/matchstick-post/`)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import   # rc=0
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t ...; done
python3 tests/check_content.py
```

| Test | rc | Result |
|---|---|---|
| test_board_states.gd | 0 | Board state failures: 0 |
| test_hints.gd | 0 | Hint failures: 0 |
| test_journey.gd | 0 | Journey failures: 0 |
| test_ledger.gd | 0 | Ledger failures: 0 |
| test_motion.gd | 0 | Motion failures: 0 |
| test_rules.gd | 0 | Matchstick rule failures: 0 |
| test_scene.gd | 0 | Matchstick scene failures: 0 |
| check_content.py | 0 | PASS: 28 puzzles |

No SCRIPT ERROR / Parse Error / FAIL lines. Note: the save tests write `user://` and fail inside the agent sandbox (error 12); the recorded run was outside the sandbox.

Desktop captures (Godot window, not a device) at 414×896 and 375×667 of the lifted and solved states were reviewed: states read in shape, ledger and route fit, all text ≥16 px.

## Not verified

- Real iOS/Android devices, safe area, screen readers, touch accuracy: **not run**.
- Players aged 40+: **not run** (age fit not validated).
- The postmark overlaps the top of the result digit (outline only). Judge on a device whether it hurts reading the result; the equation is also printed in the feedback line and the ledger.
- Store: Matchstick Post is not in the store catalog (no `export_presets.cfg`, bundle ID, store record or release row), has 28 boards against the catalog's 60-board SHIP gate (L1), and its own README says it has no release authorization. No build, upload or store record was made.

## Next suggested idea

Design a teach → test → combine order for the fixtures (subtraction introduced alone, cross-number moves later) and generate verified boards toward 60 with the Python oracle (L1, L5, G6).
