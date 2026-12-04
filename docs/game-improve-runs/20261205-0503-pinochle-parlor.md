# Game-improve run 2026-12-05 05:03 — pinochle-parlor

**Game:** Pinochle Parlor: Card Game (`games/pinochle-parlor/`). First improvement cycle (alphabetically first never-improved Godot game).
**Proposal:** `games/pinochle-parlor/docs/improvements/ideas-20261205-0503.md` (status: proposal, not player-validated).

## Ideas
| # | Idea | Checklist | Result |
|---|------|-----------|--------|
| 1 | Correct pinochle (J♦ + Q♠) and meld chips in words | G2, A2, X1, U8 | Shipped. **Rules bug fixed:** the scorer paid J♥ + Q♠ while the hand highlighted J♦ + Q♠; the old test encoded the bug and was corrected (J♦+Q♠ = 40, J♥+Q♠ = 0, double = 80). New 2,000-hand agreement test: meld points > 0 iff highlighted set non-empty; chip numbers sum to the score. |
| 2 | Suggest a card (one legal card + reason, no penalty) | G8, D4, U8 | Shipped. Reviewer changed "Lead the ace; it should win now" to "only a trump can beat it now" (accurate). |
| 3 | Trick points chip floats to the winner's plaque | F6, A6, F3, F4 | Shipped (the motion was promised in DESIGN.md but missing). Skipped under Reduce motion; chip frees itself (tested). |
| 4 | "Still out" line: unseen aces, tens, trumps once the stock is empty | G3, A2 | Shipped on the baize only (not in the Melds sheet). Derived from public cards; no new save field. |
| 5 | Parlor records (best meld, best deal) on the summary + E2 event list | P2, P4, E2, P5 | Shipped. Optional save keys `best_meld`/`best_deal`; old saves load as 0 (tested). Removed the unbuilt "computer's two styles" claim from DESIGN.md. |

## Files changed
`games/pinochle-parlor/`: `scripts/rules.gd` (meld text + pinochle fix; `suggest`, `suggest_text`), `scripts/main.gd` (Suggest key, records, still-out, points chip call, QA mode `late`), `scripts/table.gd` (`float_points`, `set_count`, plaque panel key), new `scripts/records.gd`, `scripts/count.gd`; tests `test_rules.gd` (1 buggy check replaced by 3), new `test_meld_agreement.gd`, `test_suggest.gd`, `test_points_chip.gd`, `test_records.gd`, `test_count.gd`, `test_wiring.gd` (+ `.uid`); `DESIGN.md`, `README.md`, `docs/store/en-US.json` (release notes), `export_presets.cfg` + `project.godot` (1.0.2, build/code 9), proposal doc. No shared template touched.

## Tests (2026-12-05, from `games/pinochle-parlor/`, Godot 4.7.2)
```
$G --headless --import             rc=0
test_contrast.gd        rc=0  contrast checks=3 failures=0
test_count.gd           rc=0  Count failures: 0
test_meld_agreement.gd  rc=0  Failures: 0
test_points_chip.gd     rc=0  Points chip failures: 0
test_records.gd         rc=0  Records failures: 0
test_rules.gd           rc=0  Failures: 0
test_safe_area.gd       rc=0  safe area checks=7 failures=0
test_scene.gd           rc=0  SCENE_FAILURES: 0
test_suggest.gd         rc=0  Suggest failures: 0
test_text_size.gd       rc=0  text size checks=3 failures=0 controls=43
test_ui_sweep.gd        rc=0  ui sweep checks=28 failures=0 taps=3000
test_wiring.gd          rc=0  Wiring failures: 0
python3 tools/store_catalog/check_i18n.py   checked 3572 files, 0 problems
```
No SCRIPT ERROR / Parse Error lines. Captures via `tools/qa_shot.gd` (modes `late`, `melds`, `win`) at 414×896 and 375×667 reviewed: meld chips wrap cleanly, still-out line and suggestion readable, summary shows records.

## Not verified
Physical iPhone/Android, VoiceOver/TalkBack, players aged 40+, experienced pinochle players reviewing the variant and the Suggest heuristic. Suit symbols in chips use the system font fallback (bundled Lora/Figtree lack ♣♦♥♠), as the card faces already do; rendering on devices not re-checked this run. Store screenshots were not refreshed (they come from 1.0.1). No image generation this run (no art change needed).

## Next suggested idea
Store screenshots from this build (meld chips, Suggest, Still out), then a Menu toggle for the Still-out line if players say it removes the counting challenge.

## Store update 1.0.2 (9), after merge of PR #319
Built from commit a1213903 (`build_all.sh` android=0 ios=0; IPA Info.plist 1.0.2 / 9). Live state before: iOS 1.0.1 build 8 WAITING_FOR_REVIEW; Play build 8 production:completed.
- **iOS:** build 9 uploaded (altool: UPLOAD SUCCEEDED). **Not submitted:** 1.0.1 (build 8) is still waiting for Apple review, and the runbook says not to withdraw a pending review without the owner. Next: `asc_new_version.py` + `asc_submit.py` with STORE_VERSION=1.0.2 once 1.0.1 is approved.
- **Google Play:** AAB 1.0.2 (9) uploaded with the release notes and committed to production with status `completed` (`play_publish.py`: versionCodes=[9]). Sent to Google review; not yet confirmed live. Listing graphics re-sent from the committed `store/assets/pinochle-parlor/v1` files (unchanged from 1.0.1; the staging folder on SSD was missing).
- Neither store is approved or live for 1.0.2.
