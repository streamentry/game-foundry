# Game improve run 20261211-0003 — Thermometer Studio

First improvement run for `games/thermometer-studio` (never improved before; first alphabetically among never-improved Godot games). Proposal: `games/thermometer-studio/docs/improvements/ideas-20261211-0003.md` (not player-validated). Skills: gamedev:puzzle, gamedev:game-feel, gamedev:game-ui-ux, gamedev:godot-ui-control, gamedev:godot-gdscript-headless-testing. Ideas 1, 2 and 4 were implemented by Haiku agents; idea 3 (a ten-line counter change) and idea 5 (docs) were written by the lead. All diffs reviewed, captured and re-tested by the lead.

## Ideas

| # | Idea | Result |
|---|---|---|
| 1 | **Deduction trace**: `scripts/deduce.gd` solves every board by row/column bound propagation alone (no guessing); test proves all 100 boards reach the stored answer and no step rules out the answer | Shipped (evidence; not player-facing) |
| 2 | **BALANCED stamp**: cream stamp, 22 px bold `success`, rotated −8°, on the lower board while the rack is solved; pulse on a new solve, instant with Reduce motion; taps pass through | Shipped |
| 3 | **Over-target counters in text**: "4/3 +1" instead of a bare "4/3"; spoken names per counter ("Row 2: 4 of 3, 1 too many" / "matched") | Shipped |
| 4 | **Chapter strip**: ten small drawn thermometers under the chapter line, filled for solved boards, gold frame on the current board, plus "4 of 10 solved"; hidden on Today's board | Shipped (count moved to its own line so `test_chapters` stays exact) |
| 5 | **Design doc truth pass**: stale "60 boards" fixed (daily cycle, badges, STORE.md mirror), runway arithmetic corrected (400–600 min = 67–100 % of target, not 40–60 %), new states/motion/deduction/strip documented | Shipped |

Version 1.1.0 (build 9), en-US `apple.release_notes` added. Save format unchanged (no new keys); old saves load as before (`test_progress`, `test_daily_resume`).

## Files

Changed: `scripts/main.gd`, `i18n/strings.csv`, `DESIGN.md`, `docs/store/STORE.md`, `docs/store/en-US.json`, `export_presets.cfg`, `project.godot`.
New: `scripts/deduce.gd`, `scripts/chapter_strip.gd`, `tests/test_deduction_trace.gd`, `tests/test_solve_stamp.gd`, `tests/test_counter_text.gd`, `tests/test_chapter_strip.gd`, `docs/improvements/ideas-20261211-0003.md`. No shared kit or template touched.

## Tests (run 2026-12-11 from `games/thermometer-studio`, Godot 4.7.2, sandbox off so `user://` is writable)

`$G --headless --import` rc=0, then the `for t in tests/test_*.gd` loop: all 27 files rc=0, no SCRIPT ERROR / Parse Error / FAIL lines.

breathers 12 · chapter_strip 18 · chapters 54 · contrast 3 · counter_text 31 · daily_board 10 · daily_flow 27 · daily_milestones 87 · daily_resume 19 · deduction_trace 305 · feedback 35 · hint_log 14 · hints 216 · level_plan 277 · level_symmetry 109 · levels 801 · motion 11 · progress 25 · pseudo_locale 102 · rules 605 · safe_area 7 · scene 13 · solve_stamp 21 · text_size 3 (50 controls) · ui_sweep 28 (3,000 taps) · undo_fuzz 3,002. All 0 failures.

`python3 tools/store_catalog/check_i18n.py`: checked 3572 files, 0 problems.

Captures (scratch script driving the real scene, isolated HOME, not committed): solved board 4 at 414×896 and 375×667 (stamp legible, column totals and the "OK" counters stay visible; the stamp covers part of one row-3 tube, accepted as the stamp metaphor), over-filled board 1 at 375×667 with and without Reduce motion ("4/1 +3" counters fit the 65 px cell), launch at 414×896 (strip, "0 of 10 solved"). The 414×896 renders show an empty band below the status card on every mode including plain launch; it comes from the capture setup, not from this change, and was not investigated further.

## Checklist rows moved (headless evidence only)

G3: uniqueness was already proven; now a deduction path from the totals is proven for all 100 boards (`test_deduction_trace`). A6/H5: a visible solve reward that does not depend on sound or motion (`test_solve_stamp`). X1/A2/D4: over-target state stated in text at the counter (`test_counter_text`). P2/P4: the chapter visibly fills (`test_chapter_strip`). L7: runway arithmetic corrected in `DESIGN.md` (still an estimate, not a measured solve time).

## Not verified

Device runs, iOS simulator, VoiceOver/TalkBack (the new spoken counter names are untested with a screen reader), players aged 40+, store review: **not run**. Localized What's New is English only; `docs/store/i18n/*.json` were not regenerated. Store screenshots were not regenerated.

## Next suggested idea

Let the chapter strip's slots be tappable to revisit any solved board in the chapter (a light level select), and add an optional "mark empty" dot for cells the player has ruled out.

## Store result (after merge of #365, commit 695d7783)

- Built from 695d7783 with `build_all.sh thermometer-studio`: signed AAB and IPA, both exports rc=0; IPA Info.plist reads 1.1.0 (9).
- **iOS:** `upload_ios.sh` UPLOAD SUCCEEDED for build 9. Live state (App Store Connect API, 2026-12-11): 1.0.0 (build 4) is still WAITING_FOR_REVIEW, so per the runbook the pending review was not withdrawn and 1.1.0 was **not submitted**. Uploaded is not released.
- **Android:** live state APP_NOT_CREATED. In Play Console (signed in, no weekly-limit banner) the create-app form was filled (name Thermometer Studio, package com.streamentry.thermometerstudio). Selecting Game/Free and ticking the two declarations was refused by this session's permission check, so the app was **not created** and no AAB was uploaded. Owner step: finish the form and click Create, then `play_publish.py --status draft --version-code 9 --release-name 1.1.0 thermometer-studio` and the console declarations.
- **Android (follow-up, 2026-12-11, at the owner's request):** Play app created in Play Console (app ID 4976410501258249336; Game, Free, both create-app declarations ticked). Play icon and feature graphic generated with `play_graphics.py`; three phone screenshots captured from the real 1.1.0 scene (launch, mid-board, solved with the BALANCED stamp). The shared `capture.gd` clipped the page because `safe_area.gd` applies the Mac display's safe area to the offscreen viewport, so these were captured with a scratch copy that clears the scroll insets (not committed). `play_publish.py --status draft --version-code 9 --release-name 1.1.0` committed: production track draft [9]. Still needed: app-content declarations in the console, then send for review. Not submitted, not approved, not live.
