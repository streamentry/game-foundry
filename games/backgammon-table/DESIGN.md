# Backgammon Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Skills loaded for this build: `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:game-ai`, `gamedev:godot-gdscript-headless-testing`, `gamedev:puzzle` (undo and rules checking).

## Why this game exists
A calm, offline, ad-free, no-timer Backgammon against a computer at three levels, for adults 40+ who already know the game. This is a hypothesis to test with players, not proven demand; no discovery entry or store listing exists yet (see AGENTS.md before registering one). The player job: a relaxed game of backgammon on the sofa, with unlimited undo inside your own turn, hints that explain themselves, and a board a thumb can read.

## Fantasy & context
A walnut board in lamplight: deep wood, teal and rust points, bone checkers against ebony ones with a bone ring, a brass line round the frame.

## First 30 seconds
The app opens straight into game 1. The opening roll decides who plays first. A coach line teaches by doing and advances on the real action:
1. "Tap one of your checkers." (advances when you pick one up)
2. "Tap a lit point to move it." (advances on your first move)
3. "Use both dice. Head for home." (clears at the end of your first turn)

First real move: two taps (a checker, a lit point). Signature moment: the dice tumble on each roll and a hit sends a gold-ringed checker flying; a win opens the tray sheet. No splash, streaks, timers, currency or ads.

## Core loop & pacing
Your dice are rolled for you at the start of each turn (no decision exists before rolling). Tap a checker, tap a lit point; each die moves one checker. Tap a die first to choose which die plays. When only one legal move exists it is played for you (a switch in the menu turns that off). When you cannot move, the turn passes by itself. After your last die there is a short pause in which Undo still works, then the computer rolls. Undo is unlimited inside your turn. The computer shows its dice and plays one checker at a time with a short pause between (no pauses in headless tests).

Rules as built (house simplifications are in the README): 24 points, 15 checkers each, doubles give four moves, hit to the bar, enter from the bar before anything else, bear off when all 15 are home (exact die, or a larger die from the highest point), play as many dice as you can and the larger die when only one can be played. A single game wins; "Gammon counts double" is an option (default off). No doubling cube.

## Retention (ethical)
A running score and "games won of played" in the menu. No streaks, daily pressure, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| WALNUT | #4A2E1F | page |
| WALNUT_DEEP | #2B1A11 | board frame, grain |
| BAR_WOOD / TRAY_WOOD | #5A3826 / #3D2619 | bar, bear-off trays |
| ON_WALNUT | #F3E9D6 | text on wood |
| BONE / BONE_EDGE | #EADFC8 / #8E7B5C | your checkers, your dice |
| EBONY / RING | #1D1109 / #E9DCC3 | computer checkers, computer dice, ring |
| TEAL / RUST | #2F7F86 / #C25A32 | points, alternating |
| GOLD / GOLD_EDGE | #E3B04B / #7C5A14 | lit moves, selected, hint, primary key |
| PARCHMENT / INK / SOFT_INK | #F6EEDD / #2A1A12 / #5A4234 | sheets |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on. Type: **Alegreya** (variable, pinned at weight 700 through `Look.font`; title, numbers, badges) + **Atkinson Hyperlegible** Regular and Bold (UI and body), both OFL in `fonts/`. No other catalog title uses this pairing (Alegreya appears with Nunito and Figtree, Atkinson with IBM Plex Serif, Fraunces and Literata).

Marks, never colour alone: your checkers are SOLID bone discs, the computer's are RINGED ebony discs; a legal landing point has a gold outline AND a gold diamond; the picked-up checker is larger with a gold ring; the hint is a gold star on the checker and on the landing point; more than five checkers on a point show five and a number badge; a die you have chosen is raised with a gold ring. Every point, the bar and your tray carry an accessibility name ("Point 8, 3 of your checkers, legal move here").

## Layout
A portrait phone cannot hold twelve points in a row at a finger-sized width, so the board stands up: two columns of twelve points, each a wedge pointing at the middle. Your checkers start bottom left, run up the left column, cross at the top and come down the right column to your home board at the bottom right. The middle column holds the computer's tray (top), the bar (computer above, you below) and your tray (bottom). Every point is at least 44 pt wide and tall; the whole row is the tap target. Under the board: one status line, then the dice and Undo and Hint. At 375 x 667 the page fits without scrolling (`tests/test_fit.gd`). Wide windows cap the page at 560 pt.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Pick a checker | pop | none |
| Move | the checker glides 0.22 s | snap |
| Hit | glide plus a pop on the point | snap |
| Refused tap | short shake and a reason | reason only |
| Roll | dice tumble 0.5 s | none |
| Win | celebration burst | none |

## Audio direction
Kit sounds: soft tap, checker place, a low error tone, a chime for a hit, a flourish for a won game. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words and one line ("Your move. Tap a checker.", "Computer hit your checker."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, shape plus colour for every mark, safe-area insets, undo inside your turn, and a "?" sheet with the rules in three illustrated steps, a key to every mark and "Why?" for the last hint (it says why the move is good).

## Event list (checklist E2)
Events the build reacts to, each with one feedback; this local event list is not sent: `roll` (dice tumble, soft tap), `pick` (pop), `move` (glide, place sound), `hit` (gold-ringed glide, chime), `enter` (glide from the bar), `bear_off` (glide to the tray), `refuse` (shake, low tone, one-line reason), `undo` (snap back), `hint` (gold star, tap), `cpu_turn_done` (small ringed dots on where the computer moved from and diamonds where it landed, cleared on your first tap; not saved), `turn_pass` (status line "Turn done." or no legal move), `game_won`/`game_lost` (sheet, celebration only on a win). This local log is never sent; the separate anonymous usage statistics can be turned off in Settings.

## Pip count (on demand)
The menu sheet shows "Pips to go: you N, computer M" and the game-end sheet shows pips left. A pip is one point of distance a checker still has to travel; a checker on the bar counts 25. It is never on the play screen, so the text budget is unchanged.

## Computer level ladder (checklist G6)
Easy plays a random legal step per die (learn the rules without pressure). Medium scores whole-turn plays (hits, made points, blots, bar, primes). Hard re-ranks Medium's best four by the player's best reply over all 21 rolls. Rule set is identical at every level; only the opponent changes. Not validated against strong players.

## Known limits
- The computer plays from the visible position with a hand-made score; it is simple and beatable, not a strong player. Hard looks one reply ahead for its best few candidates; it has not been tested against strong players.
- A move is one die at a time; there is no tap-once combined move.
- In the "Gammon counts double" option a backgammon scores 2, the same as a gammon; there is no tripling.
- Not tested on a real device or with players. Age fit is not validated.
