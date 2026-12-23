# Dots and Operators (step 1 of the merge plan)

Built on 2026-12-23. Later that day the owner approved the whole merge plan and allowed this update to be submitted **once every item below is done**. New games stay stopped.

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

## Draft store text (not in the live store files)

`docs/store/en-US.json` still describes the live version on purpose: it must not promise modes the shipped build lacks. Use this when the update is released, then translate it.

- **Promotional text:** Three ways to play on one calm 9x9 grid: classic cages, dots, and cages with + − × ÷. Every hint explains itself. No ads, no timer.
- **New lines for the description:**
  - Dots: a white dot joins numbers one apart, a black dot joins a number and its double, and no dot is a clue too. Sixty boards, then endless new ones
  - Operators: cages that use + − × ÷ to make their corner number. Sixty boards, then endless new ones
- **What's new:** Two new ways to play, each with sixty boards and endless new ones after that: Dots and Operators. Find them in the tabs above the board. Your boards and badges are kept.

## Before it can be submitted

- [x] The owner allows updates to the host games during the stop (2026-12-23).
- [ ] A run on a real iPhone and a real Android phone.
- [ ] Five players aged 40+ find and start a mode without help.
- [ ] Native review of the new text; it is a machine draft in every language.
- [ ] A comparison with rival games, played side by side.
- [ ] New store screenshots from the signed build, and the store text above in every language.
- [ ] Version 1.1.0 with new build numbers. This change leaves the version at 1.0.1.
- [ ] The review request `AGENTS.md` requires. **The game's side is done** (see below); the native iOS and Android plugins are not. `shared/foundry-kit/native/` holds source templates that have never been compiled, so today no request can appear.

## Review request

- **Counted:** every finished board in any mode, today's board included. A restarted board counts again when it is finished.
- **Asked:** once at least three boards were finished on three different days, when a finished board is at rest: when a sheet closes over it, or Boards opens from it. Never at launch, over the solved sheet, on the way to the next board or during a board.
- **Limits:** one per release (`RELEASE` in `scripts/main.gd`, raise it with every store release) and one per 120 days, shared by all modes.
- **Not asked:** without the native plugin, or when the record is damaged. Play is not affected.
- **Test:** `tests/test_review_request.gd`. The system prompt itself has not been seen.
