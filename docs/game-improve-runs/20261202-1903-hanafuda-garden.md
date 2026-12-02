# Game improve run — hanafuda-garden (2026-12-02 19:03)

Game: **Hanafuda Garden** (`games/hanafuda-garden/`), first improve run for this title (next never-improved game alphabetically after gateless-gate). Proposal: `games/hanafuda-garden/docs/improvements/ideas-20261202-1903.md`.

## Ideas
| # | Idea | Result |
|---|---|---|
| 1 | Set progress — "Nearest set" line under your score + Sets list with live counts in the Menu (`scripts/guide.gd`) | **Shipped** |
| 2 | Suggest a card — lifts the card a careful player would choose with a plain reason; never plays | **Shipped** |
| 3 | Resume an unfinished round (optional `live` save field, strict validation) | **Shipped** |
| 4 | Garden records (won / played, best total, best round) + calm milestone line at 1/5/10/25/50 wins | **Shipped** |
| 5 | Rules evidence (13 new yaku/capture fixtures, 500-round seeded simulation) + DESIGN E2 event list | **Shipped** |

Lead review fixes: the no-match hint claimed the card was "the safest card to leave" (the heuristic just picks the first card) — reworded to a factual line; `live` validation now requires consistent hand sizes per phase (a "play" state with an empty player hand would stall); a save written mid-turn (e.g. toggling Reduce motion while choosing between two matches) keeps the last stable snapshot instead of dropping the round; the Suggest key stays visible and is disabled outside your move, so the hand row never changes height. README "round-boundary save" limit updated to describe the new resume.

## Files changed
`games/hanafuda-garden/scripts/main.gd`, new `scripts/guide.gd`, `tests/{test_rules,test_scene}.gd`, new `tests/{test_guide,test_simulation,test_resume,test_records}.gd`, `DESIGN.md` (Learning aids, Save and records, Event list), `README.md`, `docs/improvements/ideas-20261202-1903.md`; this log; one line in `docs/research/decision-log.md`. `scripts/rules.gd` unchanged. No shared template, kit or store copy touched (so the catalog-wide loop and `check_i18n.py` were not needed).

Save compatibility: version stays 1; new optional keys `live`, `matches`, `wins`, `best_total`, `best_round`. `test_resume.gd` and `test_records.gd` load legacy saves without them and reject corrupted values.

## Tests (run from `games/hanafuda-garden/`)
`G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import` (rc=0), then each `tests/test_*.gd` with `timeout 180 $G --headless --script res://$t`:
test_contrast rc=0 · test_guide rc=0 · test_records rc=0 (RECORDS_FAILURES: 0) · test_resume rc=0 (RESUME_FAILURES: 0) · test_rules rc=0 (Failures: 0) · test_safe_area rc=0 · test_scene rc=0 (SCENE_FAILURES: 0) · test_simulation rc=0 (500 rounds) · test_text_size rc=0 · test_ui_sweep rc=0. No SCRIPT ERROR / Parse Error lines.

## Checklist rows moved (evidence)
- **G2/G5/T3** — 500 seeded rounds conserve all 48 cards, captures stay same-month, every round ends (`test_simulation.gd`); yaku thresholds incl. rain-bright cases fixed in `test_rules.gd`.
- **G7/P1** — exact round resume, legacy and corrupted saves handled (`test_resume.gd`).
- **G8/H2/U8** — non-spoiling Suggest and plain-English set progress (`test_guide.gd`, `test_scene.gd`).
- **P2/P4/P5** — records and milestone copy, counted once per match, no streaks (`test_records.gd`).
- **E2** — event list (definitions only) in `DESIGN.md`.

## Not verified
Screen captures of the new Nearest-set line, Suggest key, Sets list and summary records (not run — covered only by text-size/safe-area/UI-sweep tests); real iOS/Android devices (not run); players 40+ (not run; age fit not validated); store review (not run). No binaries built or uploaded; no store listing changed.

## Next suggested idea
A screen-reader pass (X3) over card names and the Sets list, then a visual capture review of the hand row at 375×667 with Larger text on.
