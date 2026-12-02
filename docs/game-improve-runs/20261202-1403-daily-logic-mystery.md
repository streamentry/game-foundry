# Game improve run 20261202-1403 — daily-logic-mystery

**Game:** Daily Logic Mystery (`games/daily-logic-mystery/`). Chosen as the first Godot game alphabetically with no earlier game-improve run (acrostic-notes … daily-fill-in already done).

**Status of evidence:** code, headless tests and three windowed captures. No device, simulator, screen reader, adult 40+ playtest or store check was run.

## Five ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | Hint names the clues behind a forced square ("Clues 3, 9 and 11 together leave only …"), pulses those cards | **Shipped** | G8, G3 |
| 2 | Check also counts pencil crosses sitting on a true match, without naming squares | **Shipped** | G8, D4, G4 |
| 3 | CASE CLOSED sheet names the last piece; on Review that square is circled in red pencil | **Shipped** | A6, H5, F6 |
| 4 | Casebook names today's file and tags its row; quiet milestone line at 6/12/18/24 files closed | **Shipped** | P3, P2, P4, P5 |
| 5 | Evidence: journey test (1,000-step tap/undo stress on a 3- and 4-person case, float + legacy save reload), clue-text audit, level plan + event list in DESIGN.md | **Shipped** | G4, P1, L2, G3, G6/L5/L6 (documented with gaps), E2 |

Idea spec: `games/daily-logic-mystery/docs/improvements/ideas-20261202-1403.md`.

Implementation: four Haiku agents, one after another (all touch `scripts/main.gd`). The lead wrote `tests/test_journey.gd` (stress and save tests), the clue-text audit in `tests/test_rules.gd`, the DESIGN.md sections and one fix below.

## Findings and fixes

- **Supporting clues:** every one of the 12 four-person blank-board hints has exactly three individually essential clues, so the "Clues a, b and c together …" sentence is what players will see; the 1- and 2-clue wordings exist but the current content does not reach them from a blank board. Three-person files still get the direct "Clue N directly links …" hint first.
- **Deferred focus error (lead fix):** `_show_closed` called `nx.grab_focus.call_deferred()`; when the sheet closed in the same frame the engine logged `Condition "!is_inside_tree()"`. Now guarded with `is_instance_valid` + `is_inside_tree`. Logs are clean.
- Clue-text audit: all 24 files' sentences name the people/options their data refers to and contain " not " exactly for negative clues.

## Review notes (lead)

- `rules.gd` gained only a pure `supporting_clues`; solver, uniqueness and `deduction` untouched.
- `last_piece`, `just_closed` and the milestone label are transient (not saved). Save envelope unchanged (version 1, no new keys); old float/legacy saves load (tested).
- No timers, streaks, network, analytics or new assets. Store copy unchanged (it still truthfully says Check counts disagreeing confirmed squares; it now also counts crosses).

## Files changed

`games/daily-logic-mystery/`: `scripts/main.gd`, `scripts/rules.gd`, `scripts/mark.gd`, `tests/test_rules.gd`, `tests/test_journey.gd` (new), `DESIGN.md`, `docs/improvements/ideas-20261202-1403.md` (new). Plus this log and one line in `docs/research/decision-log.md`.

## Tests (run by the lead from `games/daily-logic-mystery/`)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t > /Volumes/SSD/game-foundry-builds/$(basename $t).log 2>&1; echo "$t rc=$?"; grep -E "SCRIPT ERROR|Parse Error|FAIL" ...; done
```

| Test | rc | Result |
|---|---|---|
| import | 0 | |
| test_contrast | 0 | checks=3 failures=0 |
| test_journey | 0 | JOURNEY_FAILURES: 0 (undo stress, old save, check counts, last piece, today + milestones) |
| test_rules | 0 | Failures: 0; supporting clue sizes {1:0, 2:0, 3:12, >3:0} |
| test_safe_area | 0 | checks=7 failures=0 |
| test_scene | 0 | SCENE_FAILURES: 0 |
| test_text_size | 0 | checks=4 failures=0 controls=82 |
| test_ui_sweep | 0 | checks=28 failures=0 taps=3001 |

No SCRIPT ERROR / Parse Error / FAIL / ERROR lines. `python3 tools/check_niche_playtest_content.py` rc=0. Windowed `tools/qa_shot.gd` captures (win at 375×667 and 414×896, casebook at 414×896) reviewed by the lead: last-piece line and Today button render without clipping.

## Not verified

Device (iOS/Android), simulator, VoiceOver/TalkBack, 40+ player sessions, store listing. Whether naming three clues helps players or reads as noise is unknown. The red-pencil ring was checked by test (exactly one ringed cell), not by a capture of the Review state. Store builds were not made or uploaded.

## Next suggested idea

G6/L6: a breather and a second clue template inside files 13–24 (e.g. an "either/or" clue introduced alone in one file), verified unique by the existing solver.
