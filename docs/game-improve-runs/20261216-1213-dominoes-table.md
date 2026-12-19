# Game improve run — Dominoes Table (2026-12-16, 12:13)

- **Game:** `games/dominoes-table`, never improved before and alphabetically first. Branch `feat/game-improve-dominoes-table-20261216-1213`. Ideas: `games/dominoes-table/docs/improvements/ideas-20261216-1213.md`.
- **Skills:** `gamedev:card-game`, `gamedev:game-ai`, `gamedev:game-ui-ux`, `gamedev:godot-gdscript-headless-testing`. Implementation by Haiku agents; Opus reviewed every diff and reran every test.

## Shipped (5 of 5)
1. **Undo any move inside a round (G4):** undo takes back your last play, pass or draw together with the computer's reply, back to the deal. It never crosses a finished round, because the score is already added. The stack is capped at 60 and the save format is unchanged. `tests/test_undo_stress.gd` ran 1,276 random actions, 220 undos and 230 save/reload cycles (4,206 checks); every undo restored the exact state. `test_scene` now expects undo after a lead and checks that replaying the same lead gives the same computer reply. This also makes the Play short description ("undo any move") true.
2. **Hint legality and brevity (G8, D4):** `tests/test_hint_legal.gd` checked 2,908 positions in both modes (2,170 plays, 531 draws, 207 passes). Every hint was legal, and the longest "why" is 14 words. No `ai.gd` bug was found.
3. **Sharp computer (G6, L5):** the menu now offers "Computer: Relaxed ✓ / Sharp", saved as `opp_level` and defaulting to Relaxed. Sharp counts only the tiles it can see (its hand and the chain) and keeps open the numbers you are probably short of. `tests/test_opponent_level.gd` ran 800 seeded rounds per mode with seats swapped. Draw: Sharp 9,332 points and 480 round wins, Relaxed 4,700 and 319. Block: Sharp 2,894 and 425, Relaxed 2,393 and 362. In 200 of 200 positions the Sharp choice stayed the same when the opponent's hand was swapped with boneyard tiles, so it does not read your hand. Hints keep the Relaxed reasoning.
4. **Rounds ledger (P2):** "Rounds won X of Y" appears in the menu, counted once per round; ties count as played. Old saves load zeros and corrupt values clamp. `tests/test_ledger.gd` has 17 checks.
5. **DESIGN.md (E2):** adds the event list (sound, motion and status line per event), retention, the computer levels with simulation evidence, undo, and Known limits. README undo and icon notes are corrected too: the icon is live, so it is replaced only by owner decision.

Also: the QA hooks now give store captures a believable mid-round table. A date seed maps to a small round number, and a multi-move run stops while you still hold two tiles. Before this, shot 02 showed "Round 999999" and a lost round.

## Files changed
`scripts/main.gd`, `scripts/ai.gd`, `scripts/sheets.gd`; new tests `test_undo_stress`, `test_hint_legal`, `test_opponent_level`, `test_ledger`; `tests/test_scene.gd` (the undo expectation changed with the behaviour); `DESIGN.md`, `README.md`, `export_presets.cfg` (1.0.1, build/code 2), `docs/store/en-US.json` (description, release notes, short description), `docs/store/i18n/*.json` (store listing machine drafts), the ideas file, this log, and `docs/research/decision-log.md`.

## Tests (exact)
From `games/dominoes-table/` with Godot 4.7.2, run outside the Bash sandbox because the sandbox blocks `user://` saves: `$G --headless --import` rc=0, then each `tests/test_*.gd`. All 12 files gave rc=0 with no SCRIPT ERROR, Parse Error or FAIL lines. Counts: contrast 3, help_sheet 21, hint_legal 14,541, ledger 17, opponent_level 8, rules 122, safe_area 7, scene 85, text_budget 10, text_size 3, ui_sweep 28 (3,000 taps), undo_stress 4,206. Failures were 0 in every file. `python3 tools/store_catalog/check_i18n.py`: checked 3,648 files, 0 problems. Captures: `tools/qa_shot.gd` menu and mid at 414×896, and `capture_all.sh` store shots (3 Apple, 3 Play) were reviewed by eye.

## Checklist rows moved
G4 (undo stress), G8 (hint legality), G6/L5 (opponent ramp with simulation evidence), P2 (rounds ledger), D4 (hint length), E2 (event list).

## Not verified
Real devices, VoiceOver/TalkBack, players aged 40+, how Sharp feels to people (the simulation is not player evidence), and native review of every translation. The app itself is still English-only: the in-game >30-language requirement is **not met**. It needs a string table for every screen plus CJK/Arabic/Indic fonts and is recorded as the next idea. Notification nudges (AGENTS 2026-12-14) are not built.

## Store
- iOS: 1.0.0 is READY_FOR_SALE (checked by API 2026-12-16). 1.0.1 (build 2) is **prepared in the repo but not built, uploaded or submitted**. `python3 tools/check_discovery.py --release dominoes-table` fails with 14 errors: the manifest is not reviewed, demand is not measured, there is no native/market review, no public page review, and the D7/min-cohort thresholds are not predeclared. The required nudge bank (`test_nudge_rules`) and in-game localization are also missing. AGENTS.md says the structural gate supplements, and never waives, the human gates, and earlier runs stopped here (Mancala 1.0.4 shipped only on the owner's explicit word). The owner must decide whether to ship 1.0.1 despite these gates.
- Play: the app is still not created. Play Console refused the create-app form on 2026-12-16 with "You've reached your weekly limit for creating new apps. Try again next week." The form was filled with the name, package, Game, Free and both declarations; nothing was created.

## Next suggested idea
In-game localization: move every player string into a translation table, add a language picker and font fallbacks, and add a locale gate. Then add the nudge bank and `test_nudge_rules`.

## Release (2026-12-17)
Owner direction: "Ship 1.0.1 to iOS". Built from main 4e11f8ff (IPA verified 1.0.1 / 2), uploaded with altool, opened version 1.0.1, pushed en-US text, 49 Apple locales (machine drafts) and 3 screenshots from the real build, attached build 2 and submitted: **WAITING_FOR_REVIEW** (submission 3ef07b73). Not approved and not live; 1.0.0 stays live. Android unchanged: no Play app yet.
