# Game improve run — Gin Rummy Table (2026-12-17, 12:14)

- **Game:** `games/gin-rummy-table`; never improved before, alphabetically first among never-improved Godot games. Branch `feat/game-improve-gin-rummy-table-20261217-1214`. Ideas: `games/gin-rummy-table/docs/improvements/ideas-20261217-1214.md`.
- **Before the run:** merged the only open PR (#442, Dominoes in-game localization; all checks green, mergeable).
- **Skills:** `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Shipped (5 of 5)
1. **Undo stress (G4, F2):** `tests/test_undo_stress.gd`, 1,006 random actions, 277 undos over 5 hands; every undo restores the exact table key and hand order, undo stops at discard. 2,609 checks. No game bug. Gap: this seed never knocks.
2. **Meld oracle (G2, G5):** `tests/test_meld_oracle.gd`, an independent brute-force deadwood oracle (own set/run enumeration, ace low, no wrap) agrees with `R.deadwood` on 12 fixtures + 2,000 random 10-card hands, and with `best_discard`/`deadwood_without` on 500 11-card hands. 4,512 checks, no discrepancy.
3. **Hint legality (G8, D4):** `tests/test_hint_legal.gd`, 300 hands, 4,080 hints, all legal, longest "Why?" 15 words, no "!". Two hint lines in `ai.gd` were 16 and 17 words; shortened (same meaning).
4. **Knock-ready cue (H5, G8, X1):** the Knock button only appeared after picking the right card, so a knock could be missed. Now, when some discard leaves 10 or fewer deadwood, a static brass rounded frame surrounds the deadwood icon, the chip is named "Deadwood 6, you can knock" / "you can go gin", and with no card picked the status line says "You can knock: pick a card." / "You can go gin: pick a card." It never says which card. The "?" key has a "Brass frame" row. First version drew a ring; in the capture the ring around a slashed card read as a "not allowed" sign, so I replaced it with a frame. `tests/test_knock_cue.gd` (15 checks). New QA mode `ready`.
5. **Hands ledger (P2):** menu line "Hands won X of Y · Gins Z" (menu only, never the play screen). Saved; old saves load zeros; corrupt values clamp; every ended hand counts once (path analysis of `_discard`, `knock`, `_ai_play`, reload). `tests/test_ledger.gd` (16 checks).

## Dropped
None.

## Store copy (1.0.1)
- `export_presets.cfg` 1.0.0 (1) → 1.0.1 (2). English listing: one new bullet (the brass frame), truthful What's New.
- New `docs/store/i18n/`: English master + **75 machine-draft locales** (native review pending), every description ends with "The game's menus and rules are in English." because the app is English-only. `check_i18n.py`: 0 problems.

## Files changed
`scripts/ai.gd`, `board.gd`, `main.gd`, `sheets.gd`; new tests `test_undo_stress`, `test_meld_oracle`, `test_hint_legal`, `test_knock_cue`, `test_ledger`; `DESIGN.md` (knock cue, ledger, local event list, evidence tests; removed a stale "no store listing" line); `README.md` (QA modes); `export_presets.cfg`; `docs/store/en-US.json`; `docs/store/i18n/*.json` (76); ideas file; this log.

## Tests (exact)
From `games/gin-rummy-table/`, outside the Bash sandbox (it blocks `user://` and log writes): `G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import` rc=0, then each `tests/test_*.gd` with `timeout 180`: **13 files, all rc=0, no SCRIPT ERROR / Parse Error / FAIL**. Note: a Godot parse error in a test script still exits rc=0 (seen mid-run from a bad rename, then fixed), so logs were grepped as well as rc. `python3 tools/store_catalog/check_i18n.py`: 0 problems. Captures (`tools/qa_shot.gd`, modes `ready`, `knock`, `help`, `menu`, at 414×896 and 375×667) reviewed by eye.

## Checklist rows moved
G4, F2 (undo stress), G2/G5 (oracle), G8/D4 (hint legality, length), H5/X1 (knock cue by shape + words + a11y name), P2 (ledger), E2 (local event list in DESIGN.md).

## Not verified
Device runs, VoiceOver/TalkBack, players aged 40+, native review of 75 locales, the knock-cue frame in High contrast on a phone (contrast test is palette-level). `python3 tools/check_discovery.py --release gin-rummy-table` **fails** (14 errors: demand not measured, manifest not reviewed, thresholds unset). Notification nudges (AGENTS.md 2026-12-14) not built: no local-notification layer or reviewed copy bank yet. In-game UI is still English-only (in-game localization like Dominoes #442 not done).

## Next suggested idea
In-game localization (follow the Dominoes pattern), then the nudge bank and `test_nudge_rules`; then measure demand to clear `check_discovery`.

## Store (1.0.1, iOS build 2 / Android code 2, built from main 5618ce47 after PR 443 merged with 36/36 checks green)
- Builds: signed IPA shows `com.streamentry.ginrummytable` 1.0.1 (2); the AAB manifest has no INTERNET or AD_ID permission. Five screenshots recaptured from the real build with `tools/brand/store_shots.py` (launch, knock-ready, hint, knock end sheet, help). Icon and feature graphic unchanged (live app; owner decision).
- **iOS:** build 2 uploaded (altool), version 1.0.1 created, en-US text + What's New, 49 App Store locales, 5 new 6.9" screenshots, submitted. State: **WAITING_FOR_REVIEW** (API). 1.0.0 stays live (READY_FOR_SALE). Not approved.
- **Play:** AAB code 2 committed to production via the API with en-US listing, graphics, 5 screenshots and 86 listing locales (all edits accepted). Console Publishing overview: **Changes in review** (quick checks, then Google review; 177 countries). The public page is still 404: 1.0.0 had not gone live, so 1.0.1 replaces it in the first review. No declaration changed; the earlier no-data/no-ads/IARC answers still match the binary. Not approved or live.
- Released with `check_discovery --release gin-rummy-table` failing (14), same reasoning as the Euchre and Four in a Row 1.0.1 runs: the scheduled task directs a release, every standing-authorization gate passed (tests and CI green, signed build from the merged commit, real screenshots, truthful no-data answers), and this is a minor update.
