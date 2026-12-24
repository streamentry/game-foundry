# Plan: merge the six spam-rejected games

**Status: replaced by the owner on 2026-12-24 for the six games.** They get new visuals and are resubmitted instead of being merged; see [the later decision](#owners-later-decision-2026-12-24). The text below is kept as the record of the earlier plan.

**Earlier status: approved by the owner on 2026-12-23.** See [the owner's decisions](#owners-decisions-2026-12-23). Step 1 (Killer Sudoku Table 1.1.0) was submitted to Apple on 2026-12-24 and waits for review; do not start step 3 before the answer. Its checks are listed in `games/killer-sudoku-table/docs/improvements/2026-12-23-dots-operators.md`. New games stay stopped.

## In short

- Add the best ideas from five of the games to four games that are already live. Retire the sixth.
- Create no new store record. Resubmit none of the six.
- Do one game at a time, starting with Killer Sudoku Table, and wait for Apple's answer before the next.

## Why Apple has a point

- Boards are tiny: 4×4 grids in Cage Hearth and Kropki Pairs, 5×5 in Battleship Harbor, four digits in Number Pyramid.
- The six share 41% to 57% of their own script lines with a sibling, before counting the shared kits.
- **25 games now live on the App Store share the same template** (35% or more of their own lines match Cage Hearth, Kropki Pairs or Battleship Harbor). Lines are a rough measure, but the risk is wider than these six.

## Where each game goes

| Rejected game | Goes into | What is added | Why there |
|---|---|---|---|
| Kropki Pairs | Killer Sudoku Table | "Dots" boards: 9×9 Sudoku with white and black dots | Same player, keypad, notes and 9×9 rules |
| Cage Hearth | Killer Sudoku Table | "Operators" boards: cages that also use −, × and ÷ | The game already has cages and sums |
| Number Pyramid | Math Crossword Puzzle: Ledger | "Pyramid" pages, larger than the current four digits | Same arithmetic and tray of numbers |
| Battleship Harbor | Nonogram Canvas | "Fleet" boards at 8×8 and 10×10 | Both are solved from row and column counts |
| Word Ladder Lane | Word Square Studio | "Ladder" levels | Both are played by tapping word cards |
| Quiet Shot | Nowhere: retire | Nothing | It is an aiming game with no natural host, and it is live on neither store |

**Merge the rules, not the boards.** The old small boards are not copied. Each mode gets new boards at the host's size, checked by a solver for one solution.

All four hosts are live on the App Store with no update pending (App Store Connect API, 2026-12-23). Killer Sudoku Table is first because it is not built on the shared template, so it is the safest test of how Apple reacts. Its rules are fixed at 9×9, which suits both new modes.

## Order and gates

1. **Killer Sudoku Table: Dots, then Operators.** Submit one update with both.
2. **Wait for Apple.** Approved: continue. Rejected under 4.3 or 4.2: stop everything and return to the owner.
3. **Ledger: Pyramid.**
4. **Nonogram Canvas: Fleet.** This host is itself on the template and has small boards, so it also needs larger pictures.
5. **Word Square Studio: Ladder.** Last: weakest fit, and the host has the least content.

Each step must pass the repo's normal release gates, plus:

- [ ] The mode opens directly from the first screen, with shared progress and one review-request budget.
- [ ] At least 60 new boards for the mode, each with one solution, ordered by measured difficulty.
- [ ] Old saves of the host still load, with a test.
- [ ] Help, hints, undo and every shipped language cover the mode.
- [ ] Screenshots and store text show the mode from the real build.
- [ ] A physical-device run, and five players aged 40+ who find the mode without help.

## The old listings

- **App Store:** the six were never on sale there. Leave the rejected versions alone; do not reply or resubmit.
- **Google Play:** Battleship Harbor, Cage Hearth, Kropki Pairs and Number Pyramid are live there (repo snapshot of 2026-12-22). Freeze them: no updates and no delisting now. After a host update is live, the owner decides on unpublishing. Progress cannot move between apps, so existing players keep the old app.
- **Site:** keep the pages. Once a host ships the mode, link to it.

## Not solved by this plan

- **The other 25 template games.** Do not send them a wave of updates. After step 2, plan a second round for the closest pairs.
- **Shikaku Garden (4.2) and Akari Evening (2.3.7).** Akari needs a wording fix. Shikaku needs more content or a host. Both wait for the stop to be lifted.
- **Demand.** No player numbers were found for these six: the portfolio's MAU record shows one reporting app, and it is not one of them. That is a reason to keep each step small.

## Risks

| Risk | Response |
|---|---|
| Apple reviews the host more strictly and rejects a live game's update | One host at a time. The live version stays on sale if an update is rejected. |
| Modes feel bolted on | Drop any mode that players do not find or finish. |
| "KenKen" is a brand name | Do not use it in text, keywords or code. Say "operator cages". |
| Other automations keep submitting from the same account | The owner pauses them, or accepts the risk. |

## Owner's decisions, 2026-12-23

Given in chat ("Approve the plan", then an answer to one question).

1. **The whole order is approved,** steps 1 to 5.
2. **Updates to the four host games may be submitted during the stop,** one at a time, Killer Sudoku Table first, and only when every release check passes. The next one waits until Apple approves the one before. A 4.3 or 4.2 rejection stops everything and goes back to the owner. This covers no new game, none of the six, and no other update. (New apps are a separate decision: the owner allowed them again the same evening, with every release gate in force.)
3. **Quiet Shot is retired:** no more work, no resubmission. Its App Store version stays rejected and nothing is deleted.
4. **Pausing other automations was not decided.** Checked the same day: of the three scheduled tasks switched on in the desktop app, only launch-factory submits to Apple, and it follows this record. If another submitting task is switched on, ask the owner first.

## Owner's later decision, 2026-12-24

The owner's view is that 4.3(a) is mostly a false positive of Apple's automated check: improve the visuals with Codex, then resubmit (workspace `AGENTS.md`). Apple has not confirmed that view. Asked in chat "Should the six rejected games get new visuals instead of being merged?", the owner answered "Yes, new visuals".

- **Covers:** Battleship Harbor, Cage Hearth, Kropki Pairs, Number Pyramid, Quiet Shot and Word Ladder Lane. Quiet Shot is no longer retired.
- **Unchanged:** every release gate, truthful store answers, and no resubmission of an unchanged build.
- **Order:** Quiet Shot first, because it has no close sibling.
- **Risk to raise with the owner before resubmitting:** Apple said Kropki Pairs duplicates another app of ours and Word Ladder Lane resembles our other apps. Killer Sudoku Table 1.1.0, now in review, also contains Dots and Operators boards, so Kropki Pairs and Cage Hearth overlap with it. New art does not change that.
- **Not decided:** steps 3 to 5 of the merge plan (Ledger, Nonogram Canvas and Word Square Studio).
