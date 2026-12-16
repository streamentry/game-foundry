# Four in a Row Table — design system

Skills loaded for this build: `gamedev:puzzle`, `gamedev:game-ai`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
A calm, offline, ad-free, no-timer "drop discs, get four in a row" game for adults 40+ who already know it, against a computer at three levels or a second person on the same phone. This is a hypothesis to test with players, not proven demand. No discovery entry or store listing is registered yet (see AGENTS.md before registering one). The player job: a quick, fair game on the sofa where every misdrop can be undone and a hint explains itself. The name and every piece of copy are neutral ("Four in a Row"); no third-party brand, name or trade dress is used.

## Fantasy & context
A teal board on a night-blue table: round holes you can see through, coral and cream discs, a gold line when you finish the four.

## First 30 seconds
The app opens straight into game 1 with you to move and a coach line that advances on the real action:
1. "Tap a column to drop your disc." (advances on your first drop)
2. "Line up four in any direction." (advances on your second drop)
3. "Stuck? Try Hint, or Undo a move." (clears when you use Hint or Undo, or when the game ends)

First real move: one tap on a column. Signature moment: the gold line growing through the winning four with a ring around each disc. No splash, streaks, timers, currency or ads.

## Core loop & pacing
Tap a column; the disc drops in 0.34 s (instant with Reduce motion) and the computer replies after 0.7 s (instant with Reduce motion). A marker above the board shows where your disc will fall: it moves to the column you touch, hover over or focus with the keyboard, and rests on the last column played. Lifting your finger outside the column cancels the drop. Nothing is timed. Undo is unlimited: it takes back your move and the computer's reply (one move in two-player mode), and also the winning move. Switching opponent mid-game is allowed and continues the same game.

Rules as built: 7 columns x 6 rows, gravity, four or more in a row across, up and down or on either diagonal wins, a full board with no four is a draw. Odd game numbers open with Player 1 (you), even with Player 2 (the computer).

## Computer levels
Easy: takes a win, blocks a loss, otherwise a seeded random column. Medium: negamax to depth 4. Hard: alpha-beta to depth 7. Both search bitboards, are fully deterministic (ties go to the column nearest the middle) and remember results per position. Verified in `tests/test_rules.gd`: hard and medium both beat easy in every test game, hard is at least as strong as medium.

## Retention (ethical)
A running tally of games won by each seat and "games won against the computer" in the menu, plus a table record: "Wins: Easy 3 · Medium 1 · Hard 0" (wins only, never losses). The first win at each computer level adds one calm line to the end sheet ("First win against Medium."), shown once per level ever, even if the win is undone. Saved under the optional keys `level_wins` and `firsts`; older saves load with zeros. No streaks, daily pressure, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| PAGE | #072228 | page (night teal) |
| PAGE_DEEP | #02100F | grain, hole backing |
| BOARD | #0E3B43 | board face, seat chips |
| BOARD_RIM | #2E7C8A | board edge, hole rims |
| CORAL / CORAL_EDGE | #F26B5B / #A83A2C | solid discs, primary key, pressed |
| CREAM / CREAM_EDGE | #F6EBD3 / #B79F72 | ringed discs, text on page, sheets |
| GOLD | #F2C14E | hint, marker ring, winning line, active seat, counts |
| INK / SOFT_INK | #10242A / #3F5A60 | text on cream |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on. Type: **Arvo Bold** (title, scores, headings; a slab serif with a game-table feel) + **Lato** Regular/Bold (UI and body), both OFL in `fonts/` and static, so no variable-font weight file is needed. No other catalog title uses this pairing (freecell-table: Fraunces/Nunito; gin-rummy-table: IBM Plex Serif/Atkinson).

Marks, never colour alone: player 1 is a **solid** coral disc, player 2 a **ringed** cream disc (ring plus centre dot). The marker above a column is a disc over a gold chevron; a hinted column has a gold outline plus a gold ring on the marker; the winning four get a gold line and a ring on each disc; the active seat has a thick gold outline. The most recent disc carries a small gold ring with a dot and an ink outline (still, no pulse), so the computer's reply is easy to find; it moves on undo and hides on an empty board or a won game. Every column button, seat and control carries an accessibility name ("Column 4, 2 free, suggested, last played", "You, solid disc, 1 won, to move").

## Layout
Header (title, board label "Game 3 · Medium", "?" and Menu), two seat chips, then the board group centred in the free height: a marker row, the 7 x 6 board (round holes cut by a shader, discs fall behind the face so they read as dropping through the board), status line, Undo / Hint (and Play again at the end). Each column is one tap target the full height of the board, 46 to 100 px wide. The board is sized from both the width and the remaining height; on a short window it keeps a 46 px minimum cell and the page scrolls.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Drop | disc falls from above the board and bounces once (0.34 s) | snap |
| Press | small dip | static |
| Full column | marker shakes and a reason shows | reason only |
| Win | gold line grows over 0.45 s, rings appear, celebration burst | line shown at once, no burst |

## Audio direction
Kit sounds: soft tap, disc place, a low error tone, a flourish for a win, a chime otherwise. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("Your turn: tap a column.", "Computer played the middle column."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Hint reasons
`AI.hint_reason()` picks the first reason that is true for the position, in this order: wins; blocks the other player's four; makes two places to win at once; "Play X, not Y: that lets them win" (Y is the column nearest the middle that would hand over a win above it); builds a line of three; every column is risky and this one risks least; holds the middle (columns 3–5 only); gives no quick win. The hinted column is always the depth-6 search's choice. `tests/test_hint_reasons.gd` recomputes each claim over 2,000 seeded positions.

## Languages
The game follows the phone's language, or a choice under Menu › Language (endonyms, "Phone setting" first). 39 languages: English plus 38 machine drafts, all **native review pending**: ar, bg, bn, ca, cs, da, de, el, es, fa, fi, fil, fr, he, hi, hr, hu, id, it, ja, ko, ms, nb, nl, pl, pt_BR, pt_PT, ro, ru, sk, sv, th, tr, uk, ur, vi, zh_CN, zh_TW. Sources are `i18n/src/<code>.json` (100 keys); `python3 tools/build_strings.py` builds `i18n/strings.csv`, and `--check` rejects missing keys, empty cells and placeholder mismatches. The product name stays English. The board never mirrors: in Arabic, Hebrew, Persian and Urdu the header and seats run right to left, but column 1 stays on the left. The bundled fonts are Latin-only; each game font gets explicit Chinese, Japanese and Korean system fallbacks ordered by language (`I18n.fallbacks`), because the engine's automatic fallback chose a kana-only face on macOS. A long seat name steps down from 18 px to fit its chip, never below 16 px. `tests/test_locale.gd` checks every language's table, untranslated-text leaks (pseudo-locale), and that every screen fits at 375×667 and 414×896 with no clipped one-line label.

## Events
| Event | Visible | Sound | Saved |
| --- | --- | --- | --- |
| Drop | disc falls, last-move ring moves | place | moves |
| Computer reply | status names the column, ring on its disc | place | moves |
| Full column / wrong turn | marker shakes, one-line reason | error | — |
| Hint | gold column outline, "Try the lit column." | tap | — |
| Undo | discs removed, ring moves back | tap | moves, undo marks, tallies |
| Win / draw | gold line, end sheet (first-win line once per level) | flourish / chime | tallies, level wins |
| Language change | whole screen rebuilt in the new language | — | lang |

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 px targets, safe-area insets, drops cancel when you let go outside the column, unlimited undo, and a "?" sheet with the rules in three illustrated steps, a key to every mark and "Why?" for the last hint (it says why the column is best).

## Known limits
- The computer is deterministic: the same position always gets the same reply, so a player can learn its replies. Hard is strong but is a depth-7 search with a simple evaluation, not a solver.
- A hint is always the depth-6 search's choice; its reason names one true fact about the column, not the whole search.
- Pass-and-play has no "hand the phone over" screen.
- The 38 translations are machine drafts; no native speaker has reviewed them. Chinese, Japanese and Korean glyphs come from system fonts and are checked on macOS captures only, not on iOS or Android.
- Not tested on a real device or with players. Age fit is not validated.
