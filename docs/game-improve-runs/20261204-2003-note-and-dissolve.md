# Game improve run: Note & Dissolve (2026-12-04 20:03)

Game: `games/note-and-dissolve/` (MM-004, mindful-mechanics set). Chosen as the first Godot game, alphabetically, with no earlier improve run. Proposal: [ideas-20261204-2003.md](../../games/note-and-dissolve/docs/improvements/ideas-20261204-2003.md) (proposal, not player-validated).

## The five ideas

| # | Idea | Checklist | Result |
| --- | --- | --- | --- |
| 1 | Tap a gold thought, then press **Hold on** (single-tap grab) | X2 (SHIP), F1 | Shipped |
| 2 | Clear bloom: paper ring band, gold bead, three slate ripples; static look under Reduce motion | H5, A6, F5, F3 | Shipped |
| 3 | 60 named sessions in six chapters; Sessions page grouped by chapter | L9, P2 | Shipped |
| 4 | Chapter stones on the courtyard rim plus a calm "Chapter complete" line | P4, P2, A6 | Shipped (stones moved from the top rim to the left rim after review: the message toast hid them) |
| 5 | Stronger contrast setting (every pair 7:1 or better) and truthful Reduce motion note | X4, U7, F3 | Shipped |

Implementation: Haiku agents, one at a time (every idea touched `main.gd`). Opus reviewed each diff, then checked real desktop captures at 414x896 and 375x667 (cleared courtyard, Stronger contrast, Sessions page, rim stones). The capture found the stones under the toast; fixed in `courtyard_board.gd`. No image generation was needed (no new icon or store art). Rules (`note_rules.gd`) and session parameters are unchanged, so the twist and ramp measurements stand.

## Files changed

`scripts/main.gd`, `scripts/courtyard_board.gd`, `scripts/copy.gd`, `scripts/sessions.gd` (names and chapter helpers only), `scripts/palette.gd`, `scripts/progress.gd` (new `high_contrast` bool, default false, old v2 saves load; VERSION unchanged), `tests/test_contrast.gd`, `tests/test_levels.gd`, `tests/test_motion.gd`, `tests/test_progress.gd`, `tests/test_scene.gd`, `DESIGN.md`, `README.md`, `docs/game-qa-master-checklist.md`. No shared template touched. Store copy unchanged (still truthful: 60 sessions; it does not mention settings), so `check_i18n.py` was not needed.

## Tests (run from `games/note-and-dissolve/`, 2026-12-04)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
$G --headless --path . --import
for t in tests/test_*.gd; do timeout 300 $G --headless --path . --script res://$t ...; done
```

All rc=0, no SCRIPT ERROR / Parse Error / FAIL lines: contrast 33 checks, copy 93, first_run 52, fold 235, layout 230, levels 2651, motion 24, progress 45, rules 99, scene 89 (0 failures each). Baseline before the run: all 10 files rc=0.

## Checklist rows moved

X2 Fail→Pass (code), F3 Fail→Pass, H5 Fail→Pass (code), A6 Fail→Pass (code), F5 Fail→Pass (code), L9 Fail→Pass, P4 Fail→Pass (code; chapters at 10…60, not 25/100), X4 Fail→Pass (code), E2 Fail→Pass (doc). P2 stays Pass with more evidence. X2 and F3 leave the open SHIP list.

## Not verified

- Real iOS/Android devices, VoiceOver/TalkBack: **not run**.
- Adults 40+ playtest: **not run** (age fit not validated). Whether players find Hold on, notice the stones, or like the names is unknown.
- Store: App Store 1.0.1 (8) was `WAITING_FOR_REVIEW` (decision log, 2026-12-03); this session has no App Store Connect or Play API credentials in its environment (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_PATH` unset), and replacing the build would cancel the pending first review. No Play record exists (weekly new-app limit; retry about 2026-12-09, owner ticks the create declarations). No build was made, uploaded or submitted. Ship these changes as 1.0.2 (9) after 1.0.1 is approved.

## Next suggested idea

Soft original sounds and light haptics with separate toggles (S1–S3), so the clear and chapter moments have sound; then a gentle daily session (P3) built from the session generator with a date seed.
