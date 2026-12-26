# Crazy Eights Table — design system

Skills loaded for 1.1.0 (2026-12-26): `gamedev:card-game`, `gamedev:game-ui-ux`. For the first build: `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:game-ai`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
A calm, offline, ad-free, no-timer Crazy Eights against one to three simple computer players, for adults 40+ who already know the game from the kitchen table. This is a hypothesis to test with players, not proven demand; no discovery entry or store listing exists yet (see AGENTS.md before registering one). The player job: a relaxed hand on the sofa where every card you can play is lifted and lit, so nobody has to read a rulebook.

## Fantasy & context
A card night under a lamp: plum-violet baize, ivory cards, an amber bar of light on whatever you may do next.

## First 30 seconds
The app opens straight into hand 1 with you to lead. A coach line teaches by doing and advances on your real plays:
1. "Tap a raised card to play it." (advances on your first play; if nothing matches, the line says "No match. Tap the stock to draw." and the stock lifts)
2. "An 8 is wild: play it, name a suit." (advances when you play an 8, or after three plays)
3. "Be first to empty your hand." (clears on the next play)

First real move: one tap on a raised card. Signature moment: the suit picker, four large drawn suit buttons with the suit you hold most already in amber, and the end-of-hand sheet that turns every leftover hand face up with its points. No splash, streaks, timers, currency or ads.

## Core loop & pacing
Play a card that matches the top card's suit or rank, or an 8 (wild: play it any time, then name a suit). With no match, draw from the stock until you can play (default) or draw one card and pass (house rule). You may also draw when a card fits (menu switch, on by default): the unconventional but traditional choice of keeping an 8 back. When only an 8 fits, the status line says so: "Play the 8, or draw to save it." The computer players reply one at a time, about 0.8 s each (instant with Reduce motion). Nothing is timed. Undo is unlimited inside your own turn: it takes back every draw and the 8 you just played while you are naming a suit. It stops when the turn passes.

Rules as built (choices are listed in the README): 52 cards, 5 each with two players, 7 each with three or four, the starter card is never an 8, a card must match suit or rank of the top card or the named suit after an 8, empty stock is refilled by shuffling the pile under its top card, everyone in a row passing with nothing left to draw blocks the table and the lowest hand wins; an empty stock that can be refilled stays on the table as the way to draw; a hand that has reshuffled the pile six times is going in circles and ends the same way (blocked table, lowest hand wins). When a hand ends, each player except the winner adds their leftover cards to their score (8 = 50, J Q K and 10 = 10, ace = 1, others their number). Lowest score is best. When anyone reaches 100 the match ends and the lowest total wins. "One hand only" makes a single hand the whole game.

## Retention (ethical)
A running score per player, "games won of played" and "hands won of played" in the menu (a lifetime ledger kept on the device; the hands line appears after your first finished hand). No streaks, daily pressure, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #3A2A5C | page (plum-violet baize) |
| FELT_DEEP | #231838 | grain, table panels |
| SLOT / SLOT_EDGE | #4B3A72 / #B7A6DD | empty slot, outlines, disabled |
| ON_FELT | #F5EEFB | text on felt |
| CREAM | #FBF6E9 | cards, sheets (ivory) |
| INK | #1F1630 | text on ivory, black suits |
| AMBER / AMBER_EDGE | #F2B24A / #8A5A0B | accent, raised-card outline, primary key, score star |
| VIOLET | #4B2F86 | sheet numerals, switches |
| CARD_BACK | #7A2E5A | card backs (berry, away from the felt) |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue and green only with four-colour suits) |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on. Type: **Alegreya Bold** (variable file pinned to weight 700, lining and tabular figures: title, scores, card ranks) + **Lato** Regular/Bold (UI and body), all OFL in `fonts/`. The brief's first choice, Bitter + Open Sans, is not in the repo; this pairing is not used by Freecell (Fraunces/Nunito), Gin Rummy (IBM Plex Serif/Atkinson), Dominoes (Source Serif 4/Lato), Four in a Row (Arvo/Lato) or Mine Sweep (Literata/Figtree). Alegreya is shared with other titles but never with Lato.

Marks, never colour alone: a card you can play is **raised** with an amber outline (shape plus colour) and the cards you cannot play are **dimmed**; the hint adds a black "Try" tab on one raised card (or lights the stock); the current suit is a drawn **suit badge** (the shape of a heart, club, diamond or spade, not a coloured dot) beside the pile; a stock count sits beside the stock; a computer seat shows a fan of face-down cards and a number; the star icon marks a score; whose turn it is gets a thick amber border on that seat. Every card, pile and seat carries an accessibility name ("8 of spades, wild, playable", "Ben, 5 cards, score 12", "Current suit: hearts").

## Layout
Computer seats on top (one wide seat, or two or three side by side), a table panel with the stock (count beside it), the discard pile and the current-suit badge, your row (name, star, score), then your hand sorted by suit (spades, hearts, clubs, diamonds, alternating colours) and rank in two rows of up to six. Bigger hands use three or four rows that overlap by a little so the rank and suit corners stay visible and tappable, and the whole board still fits. Spare height goes to bigger pile cards and air around the table. Wide windows use one row of eleven.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Play a card | glides to the pile in 0.2 s | snap |
| Draw | the new card flies from the stock | snap |
| Computer plays | the card flies from that seat | snap |
| Hint | the marked card pulses | no pulse |
| Illegal tap | short shake and a reason | reason only |
| Win a hand | celebration burst | none |

## Audio direction
Kit sounds: soft tap, card place, a low error tone, a flourish for a won hand, a chime otherwise. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("Match the suit or number.", "Ben played 8, chose hearts."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, four-colour suits, safe-area insets, undo inside your turn, drawn suit icons so no suit depends on a font glyph, and a "?" sheet with the rules in three illustrated steps, a key to every mark and "Why?" for the last hint (it says why that card, or the stock, is the move).

## Local events (nothing is recorded or sent)
Saved on the device only: hand number, scores, settings, `games_played`, `games_won`, `hands_played`, `hands_won`, the current hand and its undo history. No accounts; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## Known limits
- The computer reads only its own hand and the pile. It does not count cards or remember what you drew, so it is simple and beatable.
- A card you tap plays at once (no confirm step). Undo only covers draws and the 8 while you name a suit.
- Dimmed cards use the kit's veil and are lighter than ideal; the raised cards carry the meaning.
- Not tested on a real device or with players. Age fit is not validated.
