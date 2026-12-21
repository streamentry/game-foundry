# Euchre Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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
A table record in the menu (games, won, euchres, marches) and "This game": one line per finished hand, newest first, the last 12 shown (for example "Hand 3 · ♠ · our call · Us +2"; a set hand adds "euchre"). The ledger holds at most 40 hands, is cleared by a new game and saved as an optional `ledger` key; a missing or malformed value loads as empty. No streaks, currency, energy, notifications or ads.

## Last trick
A 48 pt icon button in the action row (two drawn card outlines, accessibility name "Last trick") opens a short sheet with the cards of the trick just collected, in play order, each with its seat name; the winning card is lifted with an amber edge and the sheet says "Won by …". It is disabled until the first trick of a hand is collected, cleared at each deal, and saved inside the hand snapshot (`last_trick`, optional) so undo and resume restore it. The "?" key explains the icon.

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

## Events (E2)
| Event | Sound | Motion | Status line |
| --- | --- | --- | --- |
| Tap a card | tap | card lifts | — |
| Call (order up, name suit, pass) | tap | badge fills when trump is named | "<seat> is deciding." for computer seats |
| Card played | place | glide from the seat | "Your turn." / "<seat> to play." |
| Illegal card | error | small shake | the reason |
| Trick collected | place | cards slide to the winner; Last trick button lights | "Your lead." / "<seat> leads." |
| Hint | chime | hinted card lifted, call button outlined | "Hint: …"; reason in "?" → Why? (≤ 16 words, tested) |
| Undo | page | table returns to the earlier state | "Undone." |
| Hand end | chime (good) / error (bad) | stamp pops | "Hand over." |
| Game won | solve | confetti (not with Reduce motion) | "Your team won 10–7." |

No game-specific event-funnel analytics events are recorded. Gameplay needs no network; configured native releases send shared MAU statistics.

## Evidence (headless, 2026-12-16)
- `test_undo_stress`: 3,458 random-action undo comparisons and 50 save → relaunch comparisons, 0 mismatches.
- `test_hint_legal`: 2,006 hinted positions (221 first-round calls, 43 second-round, 43 stuck-dealer, 192 discards, 1,550 plays); every hint legal, every reason ≤ 16 words.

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
