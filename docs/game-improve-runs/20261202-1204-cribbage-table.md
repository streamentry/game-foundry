# Game improve run 20261202-1204 — cribbage-table

**Game:** Cribbage Table (`games/cribbage-table/`). Chosen as the first Godot game alphabetically with no earlier game-improve run (acrostic-notes … codeword-press already done).

**Status of evidence:** code and headless tests only. No windowed capture, device, simulator, screen reader, adult 40+ playtest or store check was run.

## Five ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | Resume the hand in progress after relaunch | **Shipped** | G7, P1 |
| 2 | Pegging practice hint (existing practice switch, renamed "Practice hints") | **Shipped** | G8, U8, D4 |
| 3 | Table record in the menu and win sheet (matches, wins, best hand; no losses/percentages) | **Shipped** | P2 |
| 4 | "New best hand: N" moment during the show | **Shipped** | A6, H5 |
| 5 | Evidence: journey test, 20 seeded full matches, 3,000-hand count-line invariant, DESIGN.md event list | **Shipped** | G2, G5, P1, E2 |

Idea spec: `games/cribbage-table/docs/improvements/ideas-20261202-1204.md`.

Implementation: three Haiku agents (resume + record in `main.gd`/`sheets.gd` with `tests/test_journey.gd`; `scripts/advice.gd` + rule tests in parallel; then hint and best-hand wiring). The lead wrote `tests/test_matches.gd` and the count-line invariant.

## Review notes (lead)

- **Pre-existing save bug fixed (found by the agent):** `_load()` tested `s.get("dealer") in [0, 1]`. JSON numbers are floats and `1.0 in [0, 1]` is false, so scores and dealer were never restored. Now coerced and range-checked. Players will see their match score carry over.
- Lead fix: a fresh deal is now persisted immediately; otherwise relaunching before the first action redealt (a free mulligan).
- Lead fix: a match won during the show is recorded in `count_round()` (guarded, once), so closing the app mid-show cannot lose it.
- Restore validation is strict (52 distinct cards across kept/crib/stock/starter, hands ⊆ kept, played run sums to the count, dealer matches); any doubt deals fresh. `held` (computer cards still face down) is not saved, so those cards show face up after resume.
- Save envelope stays version 1; new keys `round`, `matches_played`, `matches_won` are optional. Old saves load (tested).
- Advice reasons are suggestions, off by default; they never name the player's mistake.
- `rules.gd` unchanged.

## Files changed

`games/cribbage-table/`: `scripts/main.gd`, `scripts/sheets.gd`, `scripts/advice.gd` (new), `tests/test_rules.gd`, `tests/test_journey.gd` (new), `tests/test_matches.gd` (new), `DESIGN.md`, `README.md`, `docs/improvements/ideas-20261202-1204.md`.

## Tests (run by the lead, from `games/cribbage-table/`)

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import
for t in tests/test_*.gd; do timeout 180 $G --headless --script res://$t > /Volumes/SSD/game-foundry-builds/$(basename $t).log 2>&1; ...; done
```

| Test | rc | Result |
|---|---|---|
| test_contrast | 0 | checks=3 failures=0 |
| test_journey | 0 | JOURNEY_FAILURES: 0 |
| test_matches | 0 | MATCH_FAILURES: 0 finished=20 |
| test_rules | 0 | Failures: 0 (incl. 2,000-trial advice fuzz, 3,000-hand count-line invariant) |
| test_safe_area | 0 | checks=7 failures=0 |
| test_scene | 0 | SCENE_FAILURES: 0 |
| test_text_size | 0 | checks=3 failures=0 |
| test_ui_sweep | 0 | checks=28 failures=0 taps=3000 |

No SCRIPT ERROR / Parse Error / ERROR lines. `bash tools/run_game_tests.sh games/cribbage-table`: 8/8 passed. `python3 tools/check_niche_playtest_content.py` rc=0. Store copy unchanged, so `check_i18n.py` not needed.

## Found, not fixed (shared kit)

`scripts/kit/display.gd` `_on_node_added` defers a lambda capturing the new node; when a sheet is created and freed in the same frame Godot logs "Lambda capture at index 0 was freed" (reproduced on origin/main, no player-visible effect). The fix belongs in `shared/parlor-kit` + `tools/sync_parlor_kit.py` for all eight games, so it was left for a separate change. `test_matches.gd` waits two frames before closing the win sheet.

## Not verified

Windowed captures at 414×896 and 375×667 (narration length with a practice hint), devices, simulator, VoiceOver/TalkBack, adult 40+ players, experienced-player review of advice quality, store review.

## Store release

The scheduled prompt's last lines ask to release a new version to the App Store and Play Store, but the same prompt says no store submission or upload is authorised, and the repo requires explicit human authorisation per release. This run did not build, upload or submit anything.

## Next suggested idea

Pegging-advice depth (avoid giving pairs-royal chances, consider the cards left in hand) reviewed by an experienced cribbage player; and a "review last count" sheet so a player who missed a line can reread the show.
