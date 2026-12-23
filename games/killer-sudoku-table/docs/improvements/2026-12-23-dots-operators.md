# Dots and Operators (step 1 of the merge plan)

Built on 2026-12-23. Later that day the owner approved the whole merge plan and allowed this update to be submitted once its checks pass. **Submitted to Apple on 2026-12-24, waiting for review.** New games stay stopped.

## Compared with similar games

Not done beyond our own rejected games. No rival build was played for this change, so no claim of being better is made. Do this before release.

| | Kropki Pairs, Cage Hearth (rejected) | This build |
|---|---|---|
| Grid | 4x4 | 9x9 |
| No dot | Carries no information | Is a clue |
| After the built-in boards | Nothing | Endless boards |

## What was checked

- All game tests pass, old and new. A save written by the 1.0.1 code opens with its board, notes, undo, solved boards and settings.
- 120 new boards: one answer each, proved by `dev/pick_modes.py --verify`, which shares no code with the game. All are finished by logic alone. No two are the same grid turned, mirrored or renumbered.
- 76 languages on the new screens at 375x667 and 414x896, Larger text on and off: no overflow, no missing letters, no English left. This checks fit, not wording.
- An independent review found 13 points and two suspicions. Every hinted number was right, but half of the Dots "one place left" reasons were incomplete, dots covered some notes, Larger text was lost on the tabs, and 1 beside 2 was not explained. Fixed, with tests for the main ones.
- The debug build of the final code for the iOS simulator compiles. It was not opened.

Not checked: a simulator or real device, touch, VoiceOver or TalkBack, players, Android.

Left as is: number keys and corner totals are small on 375x667 phones (true before this change); only Cages has step-by-step coaching and today's board; the app keeps the title Killer Sudoku Table in all modes.

## Store text

In `docs/store/` for 1.1.0, in English and 75 machine-drafted languages. It describes modes the live 1.0.1 build does not have, and the website reads these files. The badge line changed too: the game now has 180 boards, not sixty.

## Review request

- **Counted:** every finished board in any mode, today's board included. A restarted board counts again when it is finished.
- **Asked:** once at least three boards were finished on three different days, when a finished board is at rest: when a sheet closes over it, or Boards opens from it. Never at launch, over the solved sheet, on the way to the next board or during a board.
- **Limits:** one per release (`RELEASE` in `scripts/main.gd`, raise it with every store release) and one per 120 days, shared by all modes.
- **Native part:** `addons/foundry_review`; source and what was verified are in `shared/foundry-kit/native/README.md`. The system prompt itself has not been reported as seen.
- **Tests:** `tests/test_review_request.gd` and `tests/test_release_config.gd`.

## Before it can be submitted

Asked whether the player, translation and demand checks should hold back this update, the owner answered "Waive them once" (2026-12-23). The offer named four points: players, translations, the release discovery check and return reminders. It covers 1.1.0 of this game only. The waived checks were not done and are not passed.

- [x] The owner allows this update during the stop (2026-12-23, this game only)
- [x] The native review request, built and tested without a phone
- [x] Version 1.1.0, build 3
- [x] A run on a real iPhone: the owner reports "It works" (2026-12-23, test build of `6b2e036`, which asked for a review three seconds after the solved sheet appeared; the trigger above replaced that later). Phone model, iOS version and whether the review prompt appeared were not stated
- [ ] A run on a real Android phone, before any Google Play release. The owner's yes covers Apple only
- [ ] **Waived once by the owner, 2026-12-23.** Five players aged 40+ find and start a mode without help
- [ ] **Waived once by the owner, 2026-12-23.** Native review of the new text, in the game and the store
- [x] New store screenshots, rendered from this game's real screens in desktop Godot
- [x] A signed build from the shipped commit (`16015af`, SHA-256 starts `e343b6d7`)
- [x] iPhone statistics use only Apple's encryption (`addons/foundry_apple_net`), at the owner's choice
- [x] A short iPhone run of the final build (owner, 2026-12-24: "It works, submit"): the way statistics are sent and the moment of the review request changed after the first run
- [x] The owner confirms the encryption answer ("I confirm", 2026-12-24) (`docs/decisions/2026-12-19-factory-telemetry-default-on.md`)
- [x] The App Privacy label says Product Interaction and Device ID, not linked, no tracking (published 2026-12-24)
- [ ] Rival games played side by side. The listing comparison is in `2026-12-23-rivals.md`
- [ ] **Waived once by the owner, 2026-12-23.** `python3 tools/check_discovery.py --release killer-sudoku-table` passes. It fails on 2026-12-23: demand not measured on either store, native review, a reviewed public page, and the owner's day-7 return and cohort thresholds
- [x] CI green on the shipped commit (39 of 39)

Also required by `AGENTS.md` for every upgrade and not in this one: return reminders with their settings. Waived once by the owner on 2026-12-23: they follow in a later update.
