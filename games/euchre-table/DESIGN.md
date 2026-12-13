# Euchre Table — design system

Skills loaded for this build: `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Search-led bet: "euchre offline" on the US App Store (see `docs/discovery.json` and `docs/research/top-20-offline-aso-games-2026-12-13.md`). Several top-ten apps for that query have 0–1 ratings. The player job: partnership euchre against the computer, at your own pace, with no ads, no account and clear scoring. This is a hypothesis, not proven demand.

## Fantasy & context
A lakehouse card table at night: navy felt, ivory cards, amber lamplight. You and a steady computer partner sit across; West and East sit at the sides.

## First 30 seconds
The app opens straight into the first hand's trump call. A coach line teaches by doing:
1. "Order up makes this card's suit trump. Or pass."
2. "Follow suit. Trump beats every other suit."
3. "Your side needs 3 of the 5 tricks."

Your first card is about 2 taps in (Order up or Pass, then a card). Signature moment: the plaque stamps MADE, SET or EUCHRE and the scoring sheet shows the hand line by line.

## Core loop & pacing
Deal five each, turn one card, two calling rounds (computer seats decide in 0.6 s), five tricks (0.55 s per computer card, 0.9 s to read a finished trick), score, next hand. A game is 10 points (about 10–16 hands), or 5 for a short game. No timer; nothing moves while it is your turn.

## Retention (ethical)
A table record in the menu (games, won, euchres, marches). No streaks, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #1E2B45 | page |
| FELT_DEEP | #141D31 | grain |
| TABLE | #26375A | table inset |
| ON_FELT | #EAF1F7 | text on felt |
| IVORY | #FBF7EE | cards, plaques, sheets |
| INK | #1C2230 | text on ivory |
| US | #1B5E8C | your team |
| THEM | #9A4A22 | opponents |
| AMBER / AMBER_EDGE | #E8A93C / #8F5E10 | key button, trump badge, winning card, filled rings |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue, green only with four-colour suits) |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on. Type: **Literata** (titles, scores) + **Nunito** (UI), both OFL in `fonts/`. No other catalog title uses this pairing.

Marks, never colour alone: the winning card is lifted with an amber edge; unplayable cards are faded *and* lowered; rings fill with tricks won; the caller's chip carries the trump suit mark; a dash marks the partner sitting out; the trump badge is a hollow ring until trump is named, then a filled amber disc with the suit; a small "1" marks a lone caller. Every mark has an accessibility name and a line in the "?" key.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Deal | hand staggers in | instant |
| Card played | glides from the seat in 0.22 s | snaps |
| Trick won | the cards slide to the winner in 0.35 s | removed |
| Illegal card | small shake, reason in status | no shake |
| Hand end | stamp pops; Us plaque sweeps on a good hand | static stamp |
| Game won | confetti burst | none |

## Audio direction
Kit sounds: soft tap, card place, a chime on a good hand, a low error tone, a flourish for a won game. Sound and Vibration switches are in the menu.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets, four-colour suits, safe-area insets, undo for every call and card, and a "?" sheet with rules, a key to every mark and "Why?" for the last hint.
