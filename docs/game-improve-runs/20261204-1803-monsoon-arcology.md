# Game improve run 20261204-1803: Monsoon Arcology

- **Game:** `games/monsoon-arcology` (never improved before; first alphabetically among never-improved Godot games).
- **Proposal:** `games/monsoon-arcology/docs/improvements/ideas-20261204-1803.md` (status: proposal, not player-validated).
- **Branch:** `feat/game-improve-monsoon-arcology-20261204-1803`.

## The five ideas

| # | Idea | Result | Rows |
|---|---|---|---|
| 1 | Gardener's tip (hint) | **Shipped**, after a lead fix. The first one-ply scoring only matched random play (median 63 vs 64), which the idea's own disproof rule would drop. The lead added a spawn-dead-end check: when 4 or fewer cells are empty, every empty cell is tried with a Seed and with Water, and each placement that leaves no legal move costs 400. Median rose to 73 (min 33, max 179). Highlight changed from a thin orange border (about 1.4:1 against the green button) to the amber primary fill. | G8 Fail → Pass; D1 eased |
| 2 | Visible weather warnings | **Shipped**. Lead change: the warning sentence replaces the rule line while it applies, because an extra banner line pushed portrait layouts 40 to 50 px off screen. "Monsoon soon" is unreachable (Monsoon always follows Heatwave, which is the current-season warning in those moves); the branch is harmless and left in place. | X1 evidence, D1 eased |
| 3 | Growth journal and first-bloom moments | **Shipped**. Lead changes: journal tiles hide their name (it is printed beside them; 56 px tiles clipped "Sapling"); "Grown before the journal began" became "Already grown", which also reads right for a brand-new player. The Journal button moved into the action grid. | P2 Fail → Pass, A6 Fail → Pass; P4 still Fail (no count milestones) |
| 4 | High-contrast board | **Shipped**. | X4, U7 Fail → Pass |
| 5 | Calm notice when a save cannot be read | **Shipped**. | P1 SHIP Fail → Pass |

Layout change by the lead: Reduce motion, High contrast and Text size moved into a **Settings** sheet (one tap). The main screen now has a 3-by-2 action grid (Undo, Tip, New run / How to play, Journal, Settings) and the arrows. Changing text size keeps the sheet open; Done reshows the game-over summary if the run had ended.

## Files changed (all in `games/monsoon-arcology/` unless noted)

- New: `scripts/hint.gd`, `scripts/journal.gd`, `scripts/bloom.gd`, `tests/test_hint.gd`, `tests/test_risk.gd`, `tests/test_contrast.gd`, `tests/test_journal.gd` (with `.uid` files).
- Changed: `scripts/main.gd`, `scripts/progress.gd`, `scripts/rules.gd` (one new pure function, `at_risk_cells`), `scripts/tile_view.gd`, `tests/test_access.gd`, `tests/test_progress.gd`, `tests/test_scene.gd`, `DESIGN.md`, `README.md`, `docs/game-qa-master-checklist.md`, `docs/screenshots/*` (20 recaptured).
- Repo: `docs/research/decision-log.md`, this log.
- Save compatibility: still version 1. New keys `high_contrast` and `journal` are optional; a missing or bad value falls back without discarding the save (tested with old-save fixtures).

## Tests (run by the lead, outside the sandbox, from `games/monsoon-arcology/`)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 300 $G --headless --script res://$t > /Volumes/SSD/game-foundry-builds/$(basename $t).log 2>&1; echo "$t rc=$?"; grep -E "SCRIPT ERROR|Parse Error|FAIL" ...; done
```

Import rc=0. Every file rc=0, no SCRIPT ERROR / Parse Error / FAIL lines: access 116, autoplay 12, contrast 50, glyphs 85, greedy sim 102960, hint 1765, journal 35, progress 34, risk 21, rules 76, safe area 7, scene 28, sim 3, touch 10 checks, 0 failures. Tip-policy median 73 (identical on three runs; the test is deterministic).

Layout: `$G --path . --script res://tools/qa_capture.gd -- --out=docs/screenshots` → `QA_LAYOUT_DONE shots=20 issues=0` (before the Settings move it was issues=2: 375 and 414 portrait at 100 percent). Desktop captures of the Tip, High contrast, Journal, Settings and win states at 414×896 were reviewed by the lead and not committed.

No shared template was touched (this game vendors only `safe_area.gd`). Store copy unchanged, so `check_i18n.py` was not needed.

## Not verified

- Real iOS/Android devices, notch safe area, VoiceOver/TalkBack: **not run**.
- Adults 40+ playtest: **not run** (age fit not validated). Whether the Tip helps a human player is unknown; it only beats random swipes in simulation.
- Store: **not released this run.** iOS 1.0.1 (5) and Android 1.0.1 (5) were recorded as in review (`store/release-status.csv`, 2026-11-30 / 2026-12-02). The App Store Connect and Play API credentials (`ASC_KEY_ID`, `ASC_ISSUER_ID`, `ASC_KEY_PATH`, `GOOGLE_PLAY_SA`) are not set in this session, so the live state could not be re-read and no build was uploaded. Replacing a build in review would also cancel the pending first review. Ship these changes as 1.0.2 (build 6) once 1.0.1 is approved and the credentials are available.
- `scripts/main.gd` is now 955 lines, above the 800-line guideline. Next run should extract the overlays (journal, settings) into their own script.

## Next suggested idea

Extract the overlay builders out of `main.gd`, then add 10/25/50/100-merge or season-survived count milestones to close P4, and a short first-run coach that points at the Tip and the weather warning (H1/H2).
