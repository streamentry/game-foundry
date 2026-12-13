# Pyramid Table — design system

Skills loaded for this build: `gamedev:card-game`, `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Classic Pyramid solitaire (pair cards that add up to 13) for adults who want a quick, familiar offline game with undo, no timer, no ads and hints that explain themselves. Demand is a hypothesis to test, not proven; see the repo's discovery process before any release.

## Fantasy & context
An evening card table under a saffron lamp: deep indigo baize, ivory cards, and one warm light that marks what you touch.

## First 30 seconds
The app opens straight into deal 1. A coach line teaches by doing:
1. "Tap two free cards that add up to 13." (advances on the first removal)
2. "A king is 13. Tap it alone." (advances when a king is removed)
3. "No pair? Tap the stock for a card." (done when a card is turned)

The first real move is two taps. Signature moment: the last card leaves the pyramid and the "Deal cleared" sheet shows the move count.

## Core loop & pacing
Select a free card, tap its partner (or tap a king), turn the stock when nothing pairs. No timer; nothing moves unless you move. Cards glide 0.2 s. Undo has no limit inside a session (150 steps, 40 kept across launches). Turning a card and recycling the waste each count as a move.

## Retention (ethical)
Numbered deals with a record of deals won and fewest moves. No streaks, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #1D2455 | page |
| FELT_DEEP | #121738 | grain |
| SLOT | #2A3472 | stock and waste slots |
| SLOT_EDGE | #9AA6E6 | slot outlines, empty pips |
| ON_FELT | #EEF0FB | text on felt |
| IVORY | #FBF7EE | cards, sheets |
| INK | #1C2230 | text on ivory |
| SAFFRON / SAFFRON_EDGE | #F5A524 / #7A4E06 | selection, hint ring, pips, key button |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue, green only with four-colour suits) |
| CARD_BACK / CARD_BACK_INK | #4B3F9E / #D9D2FA | face-down stock card |

Measured contrast (WCAG ratio, same formula as `Skin.contrast`; `tests/test_contrast.gd` also checks live text, including with High contrast on):

| Pair | Ratio |
| --- | --- |
| ON_FELT on FELT | 12.88:1 |
| ON_FELT on SLOT | 10.09:1 |
| SLOT_EDGE on SLOT | 4.90:1 |
| SLOT_EDGE on FELT | 6.25:1 |
| INK on IVORY | 14.87:1 |
| INK on SAFFRON (key button) | 7.79:1 |
| SAFFRON on FELT (hint ring, pips) | 7.17:1 |
| SAFFRON_EDGE on IVORY | 6.73:1 |
| SOFT_INK (#454C7A) on IVORY | 7.65:1 |
| SLOT (#2A3472) on IVORY | 10.72:1 |
| CARD_RED on IVORY | 6.11:1 |
| CARD_BACK_INK on CARD_BACK | 5.81:1 |
| SAFFRON on IVORY (selected-card outline) | 1.91:1 |

The last row is low on its own, so a selected card is never marked by colour alone: it also lifts 10 px with a deeper shadow. Type: **Fraunces** (titles, numbers, card ranks) + **Nunito** (UI), both OFL in `fonts/`. Palette and pairing differ from FreeCell Table (teal and coral) and the other catalog titles.

Marks, never colour alone: a lifted card is selected; a saffron ring around cards (or the stock) is the hint; three pips (filled or hollow) count the passes left through the stock, with the cards left in the stock as a number; a drawn arrow circle shows an empty stock that can be turned over. Every card and slot has an accessibility name ("Waste, 7 of spades", "Stock, 24 cards", "Passes left: 2 of 3").

## Layout
Rows overlap: each row sits 54 to 80 percent of a card height below the one above (more on a tall screen) so every card's rank and suit stay visible. Card width is 36 to 56 px and fills the width (7 cards across, 4 px gaps): 47 px at 375 pt, 52 px at 414 pt. The whole card rectangle is the tap target, and no control passes the screen edge (`test_ui_sweep`).

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Select | card lifts 10 px | static lift |
| Turn a card | card glides from stock to waste in 0.2 s | snap |
| Illegal tap | short shake and a reason | reason only |
| Deal won | celebration burst | none |

## Audio direction
Kit sounds: soft tap, card place, a low error tone, a flourish for a cleared deal. Sound and Vibration switches are in the menu.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, four-colour suits, safe-area insets, unlimited undo, and a "?" sheet with rules, a key to every mark and "Why?" for the last hint. Covered cards are only marked by overlap and a "That card is covered" note when tapped; this is a known limit to test with players.
