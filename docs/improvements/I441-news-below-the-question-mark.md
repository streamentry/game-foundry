# I441: News starts below the question mark

Run 4, batch 1.

## What the capture review found

Looking at the real 402 × 874 garden shot, not the code: the "Good neighbours" news card covered the new "?" and the seed purse. The toast's clearance was a fixed 96 pt from the top, which assumed a ~20 pt status bar. On a notched phone the safe area is 62 pt, so the card started 28 pt inside the token band. On the 375 × 667 SE the old constant was almost right — which is exactly why the bug survived: it only shows on newer phones.

## The fix

`RuleToast.Show` now measures the clearance from `Screen.safeArea` instead of a constant: safe top + (16 + 48 + 10) pt, scaled by the text-size setting as before. The 48 is `EvergroveApp.HelpSize`, so the toast follows the token if the token ever changes.

- 402 × 874: the card now starts below the token and the purse; the "?" stays fully visible while the news is up.
- 375 × 667: the card sits where it did (about 96 pt), so nothing else moves on small phones.
- The token still owns the tap: the toast is non-raycast, as before, so a tap through the news opens help instead of being swallowed.

## Gate

`HelpSheetTests` asserts that the toast's clearance reads the safe area and `EvergroveApp.HelpSize`, and that the garden's "?" is placed beside the purse. The test reads source, so the simulator captures above are the real proof; both were reviewed at full size, not thumbnails.

## Still open

A toast anchored to a tile on the board can still cover the top chrome when the board is tall; the clamp only applies when the toast would leave the screen. No instance was observed in this tour, so it is recorded, not changed.
