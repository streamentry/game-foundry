# Ten Pair Table — design system

Store display name: **Ten Pair**. Skills loaded for this build: `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
A calm, offline, ad-free, no-timer number-matching puzzle for adults 40+: clear a board of digit tiles by pairing tiles that are equal or add up to 10, then add rows when you run out of pairs. This is a hypothesis to test with players, not proven demand; no discovery entry or store listing exists yet (see AGENTS.md before registering one). The player job: a relaxed ten-minute puzzle on the sofa, with unlimited undo and a hint that says why.

Original work: the name, tiles, art, sounds and boards are our own. The pairing rule is a traditional pencil-and-paper idea; no existing app's levels, art or branding are used.

## Fantasy & context
Warm graphite writing slate under a lamp: sage-green tiles you lift and clear, a saffron highlight where your attention is.

## First 30 seconds
The app opens straight into board 1. A three-step coach teaches by doing and advances on the real action:
1. "Tap a tile to pick it." (advances when you pick a tile)
2. "Now tap an equal tile, or one adding to 10." (advances on your first clear)
3. "Tiles must share a row, column or diagonal." (clears on your second clear)

First real move: one tap on a tile. Signature moment: the matched pair lifts, joins with a saffron line and fades; clearing the whole board opens the "Board cleared" sheet. No splash, streaks, timers, currency or ads.

## Core loop & pacing
Pick a tile, pick a second one. If both are equal, or add up to 10, and see each other along a line, they clear. When no pair is left, Add rows copies every remaining tile onto the end. Clear every tile to finish. Nothing is timed. Undo is unlimited (it is an exact replay of the move list) and also works after a win.

Rules as built (`scripts/rules.gd`):
- A board is 3 rows of 8 tiles, digits 1 to 9, dealt from the board number (the same number always gives the same board).
- Two tiles clear when equal, or when they sum to 10, and they see each other: next tile in reading order (a row, wrapping from the end of one row to the start of the next), down a column, or along either diagonal, with only cleared tiles between them.
- Rows that are completely cleared drop out, so what you see is the line of sight the rules use.
- Add rows copies every tile still on the board, in order, onto the end. Four adds per board (shown as four circles), plus one spare add (a diamond) that is free once, only when no pair is left.
- If you are stuck with adds left the status says so; with none left, the spare; then "Undo a step". There is no losing screen; undo and "Start this board again" are always available.
- Generator: boards are dealt from seeded attempts and kept only if a greedy solver clears them with at most 3 adds, so every board has a known clearing line; the hint is simply the legal pair nearest the top.

Deviation from the brief, on purpose: **8 columns, not 9.** At 375 pt wide, nine tiles are 41 pt across; eight are 46 pt, which keeps every tile at or above the 44 pt touch-target floor.

## Retention (ethical)
"Boards cleared" count in the menu and board numbers. No streaks, daily pressure, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| PAGE | #2B2623 | page (warm graphite) |
| PAGE_DEEP | #1E1A18 | grain, grid well |
| EDGE | #5A4E46 | hairlines, cleared-slot outline |
| ON_PAGE | #F5EBDD | text and rings on the page |
| MUTED | #D3C6B5 | secondary text, used-add rings |
| SAFFRON / SAFFRON_EDGE | #F0B13A / #8A5E10 | accent: key button, picked tile, add pips |
| SAGE / SAGE_EDGE | #8DB39A / #5E7F69 | tile face and tile edge |
| TILE_INK | #1B261F | digits and dots on tiles |
| PAPER / INK / SOFT_INK | #F6EEDF / #2B2623 / #5E5249 | sheets |
| ACCENT_INK | #7A4F08 | step numbers, toggles on paper |

Contrast (measured): ON_PAGE on PAGE 12.7:1, MUTED on PAGE 8.9:1, TILE_INK on SAGE 6.7:1, TILE_INK on SAFFRON 8.2:1, PAGE on SAFFRON (key button) 7.9:1, INK on PAPER 13.0:1, SOFT_INK on PAPER 6.6:1, ACCENT_INK on PAPER 6.2:1. `tests/test_contrast.gd` checks live text, also with High contrast on (7:1).

Type: **Lora Bold** (title, headings, step numbers; variable file pinned to weight 700) + **Atkinson Hyperlegible** Regular/Bold (tile digits, UI, body), both OFL in `fonts/`. Atkinson's zero is slashed on purpose (readability); "10" in body text shows it. No other catalog title uses this pairing.

Marks, never colour alone:
- every tile carries its digit and a dice-style dot cluster of the same count (1 to 9);
- **picked tile**: raised, saffron fill, ringed, with a corner notch;
- **hinted tiles**: a dashed ring around both;
- **cleared tile**: an empty outlined slot; faint empty places below the last row show room to grow;
- **adds left**: a filled circle each, a hollow ring when used, and a diamond for the spare (filled while unused).

Every tile and the pip strip carry accessibility names ("7, 7 dots, picked", "Adds left: 3 of 4. Spare add unused.").

## Layout
Header (title, "Board N", the round "?" Help button, Menu), then a full-width grid well that scrolls vertically inside a fixed area as rows grow, then one status line with the add pips, then Undo, Hint and Add rows, always visible. The whole cell is the touch target (46 pt wide at 375 pt, the face is inset 2 pt); tiles never overlap. Wide windows cap tiles at 60 pt and centre the grid.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Pick a tile | pop and raise | static raise |
| Pair clears | tiles lift, grow and fade with a saffron line | instant |
| Rows collapse / new rows | tiles glide to their place in 0.18 s; view scrolls to the new rows | snap |
| Illegal pair | short shake and a reason | reason only |
| Board cleared | restrained burst | none |

## Audio direction
Kit sounds: soft tap, a placed "tock" on a clear, a low error tone, a page turn for Add rows, a flourish for a cleared board. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("18 tiles left.", "No pairs. Add rows.", "Not equal, and not 10."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Accessibility
16 px text floor, Larger text (digits grow too), High contrast (white tiles, black digits), Reduce motion, 44 pt touch targets on all buttons and tiles, safe-area insets, unlimited undo, and a "?" sheet with the rules in three illustrated steps, a key to every mark and "Why?" for the last hint ("5 and 5 are equal", "3 + 7 make 10").

## Known limits
- Not tested on a real device or with players. Age fit is not validated.
- The "every board is clearable" guarantee is for the starting board with at most 3 adds if you play the known line; a different line can strand you. That is what undo, the spare add and "Start this board again" are for.
- The hint points at the legal pair nearest the top; it is not a solver-optimal move.
- Tiles are 46 pt wide at 375 pt wide and 44.7 pt at 360 pt; below about 352 pt wide they fall under 44 pt.
- The scrollbar is a thin always-visible strip at the right edge of the grid, even when the grid does not scroll.
- Icon is a placeholder drawn for the engineering build.
