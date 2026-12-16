# I438: The question mark in the corner

Run 4, batch 1.

## Player problem

The first-board coach teaches by doing, and then it is gone. A player who comes back after a week, or who hands the phone to a grandchild, had no way back to the rules without leaving the board or guessing. The studio rule (2026-12-13) asks for a "?" on every play screen that opens a calm, illustrated page, in the same place every time.

## What changed

- One round 48 pt parchment token, top right of the board and of the garden, with the question mark drawn in the reading direction (`؟` in Arabic, Persian and Urdu). Its caption is spoken only: no new visible word on the play screen.
- On the garden the token sits beside the 104 pt seed purse (`12 + 104 + 8` from the right), so neither covers the other.
- The sheet: three steps, each showing the **real** `PipeGraphic` piece it teaches (turn a corner, join a straight, reach the garden's end), a key of every mark the board can show, and a "Why?" row when a hint has something honest to explain. One tap on the wooden X closes it.
- While the page is open the "?" hides and the close X takes its place in the same corner; closing restores the token and puts focus back on the control that opened the sheet. The back gesture closes the help page before any other sheet.
- The token is a real button in the touch-target audit (48 × 48) and carries the same hold-to-see caption as every other icon.

## Evidence

- Real simulator captures, 402 × 874 (iPhone 16 Pro) and 375 × 667 (iPhone SE 3), from the same build: `01b-guide-clue`, `01c-help`, `01e-help-closed`, plus the garden's `17-hub-awake`.
- The sheet scrolls at 375 × 667; the close X stays on screen and is 48 pt; the open-end key now sits on the board's own paper tile rather than a bare pipe.
- `dotnet run --project games/evergrove/Tests/Evergrove.Core.Tests.csproj --configuration Release` → green.
- `python3 tools/verify_evergrove_project.py` → OK.

## Strongest counterargument

This adds a control to a screen that was deliberately chrome-light. If players never tap it, it is clutter. The cheapest disproof is to watch ten first-session players aged 40+ and count "?" taps against coach completion; no player has done this yet. Physical-device feel, 150% text and landscape are **not verified**.
