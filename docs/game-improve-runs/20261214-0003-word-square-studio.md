# Game improve run — Word Square Studio (2026-12-14, 00:03)

- **Game:** `games/word-square-studio` (slug `word-square-studio`). Never improved before; alphabetically first of the two never-improved games (`word-square-studio`, `yatzy-veranda`).
- **Worktree:** `feat/game-improve-word-square-studio-20261214-0003` from `origin/main` e7485df5.
- **Ideas:** see `games/word-square-studio/docs/improvements/ideas-20261214-0003.md`.

## Shipped
1. "?" help button (58 px, named Help) opens a sheet with rules in three steps, a key of marks and Close. Escape closes it; focus returns to "?".
2. Why? shows the last hint's reason for the same board; asks for a new hint after a move.
3. Play-screen text budget: the rules paragraph moved into the sheet; board 1 keeps one 8-word moment line.
4. Solved square cue: test locks the non-colour cue (4 px diagonal border vs 2 px).
5. Unlocks are permanent after Undo (G4 closed by decision, test pinned).

## Files changed
- `scripts/help_sheet.gd` (new), `scripts/main.gd`, `scripts/hints.gd`, `i18n/strings.csv` (19 keys added, 1 removed)
- `tests/test_help_sheet.gd`, `tests/test_text_budget.gd`, `tests/test_solve_cue.gd`, `tests/test_unlock_permanence.gd` (new)
- `DESIGN.md`, `README.md`, `docs/improvements/ideas-20261214-0003.md`, this log, `docs/research/decision-log.md`

## Tests (exact)
Command pattern: `G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; cd games/word-square-studio; $G --headless --import`, then each `tests/test_*.gd` with `--headless --script res://<file>`.
- Import: rc=0.
- All 28 `tests/test_*.gd` files: rc=0, no SCRIPT ERROR / Parse Error / FAIL lines. New tests: help sheet 20 checks, text budget 6, solve cue 4, unlock permanence 7.
- Pseudo-locale test (every visible string translated, 107 keys) and ui sweep (3,000 taps) still pass.
- `check_i18n.py` not run (no store copy changed).

## Visual check
- Captures (non-headless Godot, 414x896) reviewed: play screen and help sheet, `/Volumes/SSD/game-foundry-builds/ws-shots/`. Close is pinned under the scrolling rules. A 375x667 capture was not produced (the window size flag was ignored in this run); the sheet scrolls, so it still fits, but this is **not verified** at 375x667.

## Checklist rows moved
- Play-first "?" rule: now met for this game (new rows 9–12 in DESIGN.md QA checklist).
- G4: closed by decision (documented in DESIGN.md, pinned by test).

## Not verified
- Physical devices, players aged 40+, store review, Lighthouse/Web build, benchmark against the strongest competitor (not run).
- Store upload, submission and the Play listing: see the store section of the final report.

## Next suggested idea
- A first-board playtest with 50–64 adults measuring taps-to-first-move and whether "?" is found; then decide whether the board-1 line needs a second line.

## Store (2026-12-14)
- **Version:** 1.0.2, build 9 (PR #416, merged). Signed IPA and AAB built with `build_all.sh` from that commit; IPA Info.plist checked: 1.0.2 / 9 / `com.streamentry.wordsquarestudio`.
- **iOS:** build 9 uploaded to App Store Connect (altool: UPLOAD SUCCEEDED). Processing is not confirmed. Live 1.0.0 build 4 is still WAITING_FOR_REVIEW, so the new build is not submitted. Submit it as the next version after that review (runbook step 4).
- **Android:** not created. The Play app needs the browser in Play Console. Claude in Chrome was not connected this run, and the weekly new-app limit was reached on 2026-12-13 for other apps. No AAB upload was possible without the app record.
- **Store copy:** English What's New added (`apple.release_notes`). The 190-board copy in `en-US.json` is unchanged. `check_i18n.py`: 0 problems.
- **Not verified:** new store screenshots for the help sheet (none taken from the real build for this release), translated What's New, device run of 1.0.2.
