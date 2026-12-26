# TriPeaks Table — design system

Skills loaded for this build: `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Search-led bet: offline, no-ads TriPeaks solitaire for adults 40+ (see the top-20 offline ASO scan; no store research is recorded for this title yet, so retention is a hypothesis; #2 for "tripeaks offline" in the U.S. search API on 2026-12-26). The player job: classic TriPeaks at your own pace, with unlimited undo, no timer, no ads and hints that explain themselves.

## Fantasy & context
A lodge table by a window: deep forest-green baize with three pale mountain silhouettes under the cards, ivory cards, a plum card back and an amber lamp for what is lit.

## First 30 seconds
The app opens straight into deal 1. A coach line teaches by doing:
1. "Tap an open card one higher or lower." (advances on the first card played)
2. "Nothing fits? Tap the stock." (advances on the first stock turn)
3. "Clear all three peaks." (clears on the next card played)

The first real move is one tap. Signature moment: the last card flies to the pile and the "Deal cleared" sheet shows the move count. A hint always takes priority over the coach line.

## Signature: Go back
Reviews of the leading TriPeaks games call them rigged or impossible to win (19 of 296 low reviews read on 2026-12-26). In simulation, a casual player is stuck in about half of all winnable deals, and the win was lost a median of 27 moves before the table got stuck. Undo alone cannot help, because nothing shows how far to go. So the game knows: only winnable deals are offered, and a stuck table shows one amber button, "Go back N moves", to the last position that can still be won. It takes the place of the run pips, so nothing on the table moves. While it shows, Next deal is drawn quieter.

## Core loop & pacing
Tap an open card that is one rank from the pile card, or turn the stock. No timer; nothing moves unless you move. Cards glide 0.2 s to the pile. Undo reaches the first card, also after a restart (a deal is at most 51 moves). Stuck is detected (stock empty, nothing fits) and offers Go back, Undo and Next deal.

## Retention (ethical)
Numbered deals with a record of deals won and fewest moves, and a daily deal with a row of the last seven days. A missed day costs nothing and no streak is counted. No currency, energy, notifications or ads. The run pips show the current run only; nothing is scored or carried over.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #123B2B | page |
| FELT_DEEP | #0B2A1E | grain |
| SLOT | #1B5240 | pile slot, panels |
| SLOT_EDGE | #8CC4A8 | pile slot outline, hollow run pips |
| ON_FELT | #EEF6EF | text on felt |
| IVORY | #FBF7EE | cards, sheets |
| INK | #1C2230 | text on ivory, key button text |
| AMBER / AMBER_EDGE | #F2B544 / #8A5E10 | hint outline, lit run pips, key button |
| BACK / BACK_INK | #5B2A3F / #F0DDBB | face-down cards and the stock |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue, green only with four-colour suits) |

Measured contrast (WCAG ratio, same formula as `tests/test_contrast.gd`; the test itself checks every live text control at 4.5:1, and 7:1 with High contrast on):

| Pair | Ratio |
| --- | --- |
| ON_FELT on FELT | 11.31 |
| SLOT_EDGE on FELT | 6.27 |
| SLOT_EDGE on SLOT | 4.54 |
| AMBER on FELT | 6.80 |
| AMBER on SLOT | 4.93 |
| INK on IVORY | 14.87 |
| CARD_RED on IVORY | 6.11 |
| INK on AMBER | 8.68 |
| AMBER_EDGE on IVORY | 5.32 |
| BACK_INK on BACK | 8.53 |
| IVORY on BACK | 10.63 |

Type: **Fraunces** (titles, numbers, ranks) + **Nunito** (UI), both OFL in `fonts/`. The pairing is shared with the other parlor titles by design; identity here comes from the palette, the peak silhouettes, the plum card back and the amber lamp.

Marks, never colour alone: a lit card is lifted with a thick amber outline (shape plus colour), the hinted stock gets a thick outline, face-down cards show a back pattern against open ivory faces, run pips are filled when counted and hollow when not, and the stock carries its count as a number. Every card, the stock and the pile has an accessibility name ("6 of clubs", "Face-down card", "Stock, 23 cards left. Turn the next card.", "Pile card, 7 of hearts", "Run of 3").

## Layout
Cards are 44-64 px wide (47 px on a 414 pt phone), 1.4 times as tall. The bottom row of ten cards overlaps its neighbours by a few pixels, with the card on the right on top, so each card is still a whole tappable rectangle of at least 44 x 44. The visible part of a card that sits under its right neighbour is 7 to 9 px narrower than its button; the rank and suit are in the upper-left corner, always visible. Row spacing grows with the screen height (0.5 to 0.95 card heights), the stock and pile sit at the foot of the board, the run pips on the right.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Play a card | glides to the pile in 0.2 s | snap |
| Turn the stock | card flies from the stock to the pile | snap |
| Hint | card lifts with an amber outline | static lift |
| Illegal tap | short shake and a reason | reason only |
| Deal won | celebration burst | none |

## Audio direction
Kit sounds: soft tap, card place, a low error tone, a flourish for a cleared deal. Sound and Vibration switches are in the menu.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons and cards, four-colour suits, safe-area insets, unlimited undo, and a "?" sheet with rules, a key to every mark and "Why?" for the last hint. Known limit: because ten cards share the width of a phone, neighbouring cards in a row overlap by a few pixels, so the effective tap width of an overlapped card is 37-40 px; tested only in code, not yet with players.
