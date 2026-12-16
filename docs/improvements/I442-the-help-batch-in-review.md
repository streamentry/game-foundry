# I442: The help batch, in review

Run 4, batch 1.

## What was run

| Check | Result |
| --- | --- |
| `dotnet run --project games/evergrove/Tests/Evergrove.Core.Tests.csproj --configuration Release` | **passed**: 5,967,857 assertions |
| `python3 tools/verify_evergrove_project.py` | **passed** (static contracts, 145 keys × 29 catalogs, dev-control guard) |
| Unity 6.3 iOS simulator build, from this source | **succeeded**: `EVERGROVE_BUILD_SUCCEEDED` |
| Xcode simulator build | **BUILD SUCCEEDED** |
| QA tour, iPhone 16 Pro (402 × 874) | **199 shots** |
| QA tour, iPhone SE 3 (375 × 667) | **199 shots + touch scan** |

Captures reviewed one by one at full size: `01b-guide-clue`, `01c-help`, `01d-help-why`, `01e-help-closed`, `17-hub-awake`, `17-hub-map` at both sizes. The sheet's close X, key rows and Why mini-board fit at 375 × 667; the garden's "?" and the seed purse sit side by side, and the news card starts below them (I441).

## Text budget

- Play screen, help closed: **0 new visible words**. The "?" is a drawn mark; its name is spoken and shown only on hold.
- Help page, behind one tap: **36 English words** in total (title 3, three steps 9, key heading 2, seven marks 14, Why 1 + one 7-word reason). The page scrolls; no paragraph sits on the board.
- The first-run coach is unchanged, and the first-puzzle word count stays under the existing 40-word gate.

## What the evidence changed

- The open-end key was a bare pipe that read as a knuckle; it now uses the board's own paper tile and edge, and the gate checks it.
- The news card covered the new token on notched phones; clearance is now measured from the safe area (I441).
- The "?" hides while the sheet is open, so two question marks never stack in the same corner; closing restores it and focus.

## Counterargument and cheapest disproof

A help button can become the place rules go to die: players tap it once, read a wall, and never return. The design bets the opposite — pictures, the real board marks, and one honest sentence for the last hint. The cheapest disproof is ten first-session players aged 40+, watching whether the "?" is found, whether the sheet closes in one tap, and whether the same player solves the next board without it. **No player has used this build.**

## Not verified

- Physical iPhone or Android hardware; everything above is the iOS simulator.
- 150% text and landscape for this sheet.
- Native review of the 18 translated strings (all marked pending).
- Store listings, which still carry no help copy and no new locales.
- Competitor first-30-seconds comparison for the help flow: **not rerun this batch**. The last recorded comparison in the studio is the Yatzy Veranda help-sheet run (2026-12-14); this sheet has not been benchmarked against an external puzzle game's tutorial with fresh captures. Recorded as a gap, not a claim.

## Next

The next batch turns to notification nudges (founder rule 2026-12-14), then store and in-game localization past 30 languages, with the same evidence rule: real captures, real gates, honest unknowns.
