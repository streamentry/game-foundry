# Game improve run — Crazy Eights Table (2026-12-15, 06:03)

- **Game:** `games/crazy-eights-table`; never improved before, alphabetically first. Branch `feat/game-improve-crazy-eights-table-20261215-0603`. Ideas: `games/crazy-eights-table/docs/improvements/ideas-20261215-0603.md`.

## Shipped (4 of 5)
1. **Undo stress (G4):** `tests/test_undo_stress.gd`, 1,005 random actions, 61 undos, 2-4 players, 4,550 checks; every undo restores the exact state. No game bug.
2. **Hint legality (G8, D4):** `tests/test_hint_legal.gd`, 300 hands, 5,972 hints all legal, longest why 15 words. `ai.gd`: stock hint 25 -> 9 words; pass hint no longer wrongly says the stock is empty (draw-one rule).
3. **Hand simulation (G6/L5):** `tests/test_hand_sim.gd`, 900 computer-only hands. **Found a real bug:** 2 hands (3 and 4 players) cycled forever. Fix in `rules.gd`: `MAX_RESHUFFLES = 6` ends the hand as a blocked table (existing scoring); `main.gd` now ends the hand if that happens right after you name a suit. After the fix: 900/900 finish, 15 end blocked, max 221 turns, no seat wins over 70%.
4. **Hands ledger (P2):** "Hands won X of Y" in the menu, saved as `hands_played`/`hands_won`, old saves load zeros, counted once per hand, no streaks. `tests/test_ledger.gd`, 38 checks.

## Dropped
5. **"<name> played" tag by the pile:** failed `test_text_budget` (extra play-screen text), duplicated the status line, added a 24 px band, and the kit's `card_face.gd` overwrites accessibility names. Reverted entirely; gate not weakened.

## Files changed
`scripts/ai.gd`, `main.gd`, `rules.gd`, `sheets.gd`; new tests `test_undo_stress`, `test_hint_legal`, `test_hand_sim`, `test_ledger`; `DESIGN.md`; ideas file; this log.

## Tests (exact)
`G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot; $G --headless --import` rc=0; then every `tests/test_*.gd` one at a time (outside the Bash sandbox, `user://` writes are blocked inside it): 12 files, all rc=0, no SCRIPT ERROR / Parse Error / FAIL lines. `check_i18n.py`: not run (no store copy changed).

## Checklist rows moved
G4, G8, G6/L5 (simulation evidence), P2 (ledger), D4 (hint length), E2 (local event list in DESIGN.md).

## Not verified
Device runs, rendered captures of the menu line, players aged 40+, VoiceOver, the new menu line at Larger text on a phone (covered only by the UI sweep). Blocked-table endings are about 1.7% of simulated hands; no player evidence on how that feels.

## Store (2026-12-15) — not done
- No store binary built. iOS 1.0.0 build 1 is recorded as waiting for review, so an update cannot be submitted; Play app is not created (weekly new-app limit, 2026-12-13). The icon is still a placeholder per README, store screenshots/localized copy/What's New not produced, translations not extended, no image generation run. Required notification nudges (AGENTS.md 2026-12-14) are not built: they need a local-notification layer and a reviewed copy bank; deferred.

## Next suggested idea
Replace the placeholder icon through the brand pipeline, capture store screenshots, then add the nudge bank and `test_nudge_rules`.
