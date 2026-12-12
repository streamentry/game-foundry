# Game improve run 20261213-0003 — Word Ladder Lane

Game: `games/word-ladder-lane` (never improved before; first alphabetically among the four never-improved games). Ideas: [ideas-20261213-0003.md](../../games/word-ladder-lane/docs/improvements/ideas-20261213-0003.md) (proposal, not player-validated). Skills: `gamedev:puzzle` loaded; `game-ui-ux`, `game-feel` and `godot-gdscript-headless-testing` were named for reference only.

## Ideas

| # | Idea | Result | Checklist rows |
|---|---|---|---|
| 1 | Aligned letter columns: fixed, right-aligned caption column so every rung's letters stack | Shipped | U5, A2, F6 |
| 2 | Goal reached state: GOAL → REACHED, rails turn gold, final rung gains a green outline | Shipped | A2, A6, X1, H5 |
| 3 | Route recap on solve: "Your route: SORE → LORE → LOBE → ROBE. You stepped past 2 dead-end cards." | Shipped | H5, G6, D4 |
| 4 | First-board coach, three steps, advances on real actions, saved as `coach_done` | Shipped (after review: step-2 text rewritten, as it repeated the move-count sentence) | H1, H2, H3 |
| 5 | Independent route oracle (200 boards: one route, equals reference, `Rules.count_solutions` = 1) + DESIGN typography table fixed to the 16 px floor | Shipped | G3, G5, L2, U2 doc |

Also in this run: store-screenshot modes (`qa_mode`: mid, hint, solved, daily, settings), a `tools/qa_shot.gd` fix that clears desktop safe-area insets leaking into the offscreen SubViewport (blank band at the bottom of captures), a brand entry and five captioned screenshots under `store/assets/word-ladder-lane/v1/screenshots/`, store copy (en-US description paragraph, keywords, promotional text, release notes) with machine-draft translations in 76 languages (native review pending), version 1.0.2 (build 9).

## Files

`games/word-ladder-lane/`: `scripts/main.gd`, new `scripts/recap.gd`, `i18n/strings.csv`, `DESIGN.md`, `export_presets.cfg`, `docs/store/en-US.json`, `docs/store/i18n/*.json` (76), `docs/store/STORE.md`, new tests `test_column_align`, `test_solved_state`, `test_recap`, `test_coach`, `test_route_oracle`, `test_qa_mode`. Repo: `tools/qa_shot.gd`, `tools/brand/brands.json`, `tools/brand/shots.json`, `store/assets/word-ladder-lane/`.

## Tests (run 2026-12-13, Godot 4.7.2 headless, from `games/word-ladder-lane/`)

`$G --headless --import` rc=0, then every `tests/test_*.gd`: **28 files, all rc=0, no SCRIPT ERROR / Parse Error / FAIL lines.** Highlights: route oracle 600 checks (states 4–35, max board 178), recap 2790, solved state 51, column align 15, coach 15, QA mode 12, pseudo locale 108 (97 keys), UI sweep 3000 taps, undo fuzz 1000 moves, text size 48 controls. `python3 tools/store_catalog/check_i18n.py`: checked 3572 files, 0 problems.

## Not verified

Physical iOS/Android devices, simulator, landscape, VoiceOver/TalkBack, players aged 40+ (age fit not validated), native review of the 76 translations, store review. Shared helpers were not edited.

## Next suggested idea

The word cards sit below the fold at launch on a 414×896 phone (header copy plus five ladder rows). Compact the header once the coach is done (hide the rule paragraph, keep it under a "How to play" line) so cards are visible without scrolling; measure with a capture at 375×667.

## Store (2026-12-13)

- **iOS:** the live state before this run was 1.0.0 (build 4) `WAITING_FOR_REVIEW`. Build **1.0.2 (9)**, built from f587b4a2 (CI green), was **uploaded** with altool (`UPLOAD SUCCEEDED`). Following the runbook, it was **not submitted** while the earlier version waits for review. Next step: open 1.0.2 after 1.0.0 is approved, push localized listings (`i18n_store.py apple`) and submit.
- **Android:** the app was **created** in Play Console (app ID 4974646527650211861; Game, Free; both create-app declarations ticked under the 2026-12-10 owner authorization).
  - Build 9 is a **draft** production release (`committed versionCodes=[9] track=[('draft', ['9'])]`).
  - Listing assets: the en-US listing, a 512 px icon, the feature graphic and five 1080×1920 framed screenshots from the real build.
  - **86 localized listings** pushed (`i18n_store.py play`: failed=0).
  - Saved in the console: privacy policy; no ads; no sign-in; no advertising ID (the AAB requests only `VIBRATE`); target age 18 and over; no data collected or shared; not a government app; no financial or health features; trader yes (ToS https://cjs.vn/terms/, the owner's recorded answer); category Word; 178 countries. Setup shows 11 of 12 complete.
  - **Open (owner):** the content rating questionnaire, which requires agreeing to IARC's terms; then Send for review. Play may also require a closed test with 12 testers for 14 days on this Personal account.
  - Not sent for review, not approved, not live.
- **Screenshots:** five per store, framed with captions, from `tools/brand/store_shots.py` (`store/assets/word-ladder-lane/v1/screenshots/`). The earlier `capture_all.sh` shots were clipped by the desktop safe area, so they were moved aside and not uploaded.
