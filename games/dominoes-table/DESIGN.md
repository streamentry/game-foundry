# Dominoes Table — design system

Skills loaded for this build: `gamedev:card-game` (turn flow, hidden hands), `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:game-ai`, `gamedev:godot-gdscript-headless-testing`. Third-party skill text was read and adapted, never executed.

## Why this game exists
A calm, offline, ad-free, no-timer game of dominoes (Draw, with an optional Block mode) against a simple computer opponent for adults 40+, who already know the game. This is a hypothesis to test with players, not proven demand; no discovery entry or store listing exists yet (see AGENTS.md before registering one). The player job: a relaxed round at the kitchen table, with tiles you can read at arm's length, undo for a mistaken draw, and hints that explain themselves.

## Fantasy & context
A slate-green table under a low lamp, ivory tiles with a brass pin, an ochre lip on every tile you can play.

## First 30 seconds
The app opens straight into round 1 with you to lead. A coach line teaches by doing and advances on the real action:
1. "Tap any tile to lead." (advances when you play it)
2. "Match a number at either end." (advances on your next play)
3. "No match? Draw from the boneyard." (clears on your first draw, or your third play)

First real move: one tap on a raised tile. Signature moment: the round-end sheet that turns the computer's remaining tiles face up and counts the pips ("Domino. You went out", "+23"). No splash, streaks, timers, currency or ads.

## Core loop & pacing
Play a tile that matches an open number at either end of the chain. If none fits, in Draw mode draw from the boneyard (it lights up) until one does; in Block mode, or with the boneyard empty, pass. Round ends when someone plays their last tile or both pass in a row. The computer replies in under a second (instantly with Reduce motion). Nothing is timed. Undo takes back a draw inside your own turn; it ends when you play a tile.

Rules as built (house rules are in the README): double-six set, 7 tiles each, 14 in the boneyard. Odd rounds you lead with any tile, even rounds the computer leads. No spinner, so every double simply leaves the same number open. Going out scores the pips left in the other hand; a blocked round scores the difference to the lower hand (a tie scores nothing); first to 100 wins.

## Retention (ethical)
A running score and "games won of played" in the menu. No streaks, daily pressure, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use | Contrast |
| --- | --- | --- | --- |
| TABLE | #1F3A33 | page (slate green) | |
| TABLE_DEEP | #14261F | grain, chain panel | |
| SLOT / SLOT_EDGE | #2B4B42 / #8FB3A5 | pressed ghost button, outlines | edge 5.35:1 on TABLE |
| ON_TABLE | #F4EBD3 | text on the table, dashed ends | 10.33:1 on TABLE |
| IVORY | #F6EDD6 | tiles, sheets | |
| THICK | #BDB08C | tile thickness (the lip under each tile) | |
| INK | #1B1F1D | pips, text on ivory and on gold | 14.28:1 on IVORY, 5.63:1 on GOLD |
| SOFT_INK | #46524B | secondary text on sheets | 7.01:1 on IVORY |
| GOLD / GOLD_EDGE | #C9892B / #6B4410 | accent fill, playable edge, primary key | edge 4.15:1 on TABLE (3:1 needed) |
| GOLD_TEXT | #E3AA4C | score numbers on the table | 5.91:1 on TABLE |
| TILE_BACK | #10201B | face-down tiles and the boneyard | |

Contrast of all live text is checked by `tests/test_contrast.gd`, also with High contrast on. Type: **Source Serif 4 Bold** (variable file, weight pinned to 700, optical size set; title, scores, step numbers) + **Lato** Regular/Bold (UI and body), both OFL in `fonts/`. Neither is used by Freecell Table (Fraunces / Nunito) or Gin Rummy Table (IBM Plex Serif / Atkinson).

Marks, never colour alone: a **playable** tile is raised 7 px with a gold edge; a **chosen** tile is raised higher with a thicker edge and the open ends it fits light up (gold fill plus an arrow pointing outward); a **hinted** tile also wears a ring and a gold marker above it; the **last tile played** has a gold bar under it; an **open end** is a dashed square showing the number to match as pips; the **boneyard** is a drawn stack of face-down tiles that raises when drawing is what you must do. Every tile, end, stack and chip carries an accessibility name ("six-four, can play", "Left end, four", "Boneyard, 14 tiles. Tap to draw one", "Pips in your hand: 23").

## Layout
Computer name, score and face-down tiles on top; the chain on a dark rounded panel; a bar with the boneyard (count beside it), your name and score, and your pip total; your seven tiles in one row of up to seven (two rows from eight tiles, three from fifteen), centred. The chain flows in reading order like text and wraps to the board width; its tile size shrinks from 40 to 20 px per half-tile only as far as needed, so a full chain still fits without scrolling. Hand tiles are about 50 by 90 px on a phone, so the whole tile is the tap target and no two tiles overlap. The open-end buttons are 48 px touch targets drawn smaller.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Choose a tile | raise and pop | static raise |
| Play / draw | tile glides to its place in 0.2 s (a drawn tile flies from the boneyard, the computer's from its row) | snap |
| Illegal tap | short shake and a reason | reason only |
| Win the match | celebration burst | none |

## Audio direction
Kit sounds: soft tap, a tile place (card-place sample), a low error tone, a flourish for a won round, a chime otherwise. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("Needs a 3 or a 5.", "Computer played 6-4."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, safe-area insets, undo for a draw inside your turn, and a "?" sheet with the rules in three illustrated steps, a key to every mark and "Why?" for the last hint (it says why the tile, the draw or the pass is right).

## Known limits
- The computer plays from its own hand and the open ends; it is simple and beatable and does not track which tiles you have played.
- There is no spinner and doubles are drawn lengthwise like any tile.
- The chain wraps in reading order, so a long chain's two ends can sit in different rows; the ends are labelled left and right.
- Pips are counted, never typed numerals, so very small chain tiles at the 20 px floor have small pips.
- Undo covers drawing, not playing a tile.
- Public Sans was not available offline in the repo, so Lato is the sans.
- Not tested on a real device or with players. Age fit is not validated.
