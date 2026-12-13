# FreeCell Table — design system

Skills loaded for this build: `gamedev:card-game`, `gamedev:puzzle`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Search-led bet: "freecell offline" and "freecell no ads" on the US App Store (see `docs/discovery.json`, `docs/research/top-20-offline-aso-games-2026-12-13.md`). The player job: classic FreeCell at your own pace, with undo, no timer, no ads and hints that explain themselves. This is a hypothesis, not proven demand.

## Fantasy & context
A sunroom table in the afternoon: deep teal baize, ivory cards, a coral lamp for what you tap.

## First 30 seconds
The app opens straight into deal 1. A coach line teaches by doing:
1. "Tap a card, then tap where it goes." (advances when you select a card)
2. "Build down, alternating colours." (advances on the first move)
3. "Send aces up first. Clear the table." (advances on the first foundation move)

The first real move is two taps. Signature moment: the last card flies home and the "Deal cleared" sheet shows the move count.

## Core loop & pacing
Select a card or run, tap the destination, safe cards go home. No timer; nothing moves unless you move. Moves are instant (cards glide 0.2 s). Undo has no limit inside a session (120 steps, 40 kept across launches).

## Retention (ethical)
Numbered deals with a record of deals won and fewest moves. No streaks, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #0E3D4A | page |
| FELT_DEEP | #082A33 | grain |
| SLOT | #14505F | free cells, foundations, empty columns |
| SLOT_EDGE | #7FB3BC | slot outlines and glyphs |
| ON_FELT | #EAF5F5 | text on felt |
| IVORY | #FBF7EE | cards, sheets |
| INK | #1C2230 | text on ivory |
| CORAL / CORAL_EDGE | #F08A5D / #9A4A2B | selection, hint, key button |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue, green only with four-colour suits) |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on. Type: **Fraunces** (titles, numbers) + **Nunito** (UI), both OFL in `fonts/`. No other catalog title uses this pairing.

Marks, never colour alone: a lifted card with a coral edge is selected; a coral outline marks where a hint goes; each foundation carries its suit glyph; empty cells and columns are drawn slots. Every card and slot has an accessibility name ("Free cell 2, empty", "Hearts foundation, 3 cards").

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Select | card lifts 6 px | static lift |
| Move | cards glide to the slot in 0.2 s | snap |
| Illegal tap | short shake and a reason | reason only |
| Deal won | celebration burst | none |

## Audio direction
Kit sounds: soft tap, card place, a low error tone, a flourish for a cleared deal. Sound and Vibration switches are in the menu.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, four-colour suits, safe-area insets, unlimited undo, and a "?" sheet with rules, a key to every mark and "Why?" for the last hint. Cards are 43–50 px wide on a phone, which is smaller than the 44 pt button target; the slot and card taps use the whole card rectangle and Larger text does not enlarge cards. This is a known limit, to be tested with players.
