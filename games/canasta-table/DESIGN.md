# Canasta Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Skills loaded for 1.1.0 (2026-12-25): `gamedev:card-game`, `gamedev:game-ui-ux`.

Skills loaded for the first build: `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:game-ai`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
A calm, offline, ad-free, no-timer game of classic two-player Canasta against a simple computer opponent, for adults 40+ who already know the game. This is a hypothesis to test with players, not proven demand; no discovery entry or store listing exists yet (see AGENTS.md before registering one). The player job: a relaxed hand of canasta on the sofa, with undo inside your own turn, hints that show the move and say why, and the frozen-pile rules written down in the "?" sheet instead of argued about.

## Fantasy & context
A card room late in the evening: deep evergreen baize, a brass lamp, ivory cards, oxblood card backs. The brass crown on a canasta is the one prize on the table.

## First 30 seconds
The app opens straight into hand 1 with you to move. A coach line teaches by doing and advances on the real action:
1. "Draw a card: tap the stock." (advances on your first draw)
2. "Tap a card to lift it." (advances when you lift a card)
3. "Three of a rank? Lift them, tap Meld." (clears on your first discard)

First real move: one tap on the stock. Signature moment: the brass crown settling on a seven-card canasta, then the end-of-hand sheet that totals melds, canastas, red 3s, the going-out bonus and the cards left in hand. No splash, streaks, timers, currency or ads.

## Core loop & pacing
Draw one card from the stock (a red 3 is set aside and replaced at once) or take the discard pile. Lift cards of one rank and tap Meld, or tap one of your groups to add the lifted cards. Lift one card and tap Discard to end the turn. The computer replies in under a second (instant with Reduce motion). Nothing is timed. Undo is unlimited inside your own turn (it takes back the draw, the pile and every meld) and stops when you discard.

Rules as built, all of them also in the "?" sheet and README:
- 108 cards (two decks and four jokers), 15 each, one natural upcard (4 to ace) starts the pile. Red 3s are set aside and replaced automatically; each is worth 100, all four 800, and they count against a side with no melds.
- A group is three or more cards of one rank (no sequences). It needs at least two natural cards and holds at most three wild cards (2s and jokers). 3s cannot be melded (house rule: black 3s are discards that block the pile).
- Seven or more cards is a canasta: natural 500, mixed 300. A canasta takes no more wild cards.
- Opening minimum for your first melds in a hand: 50 points, 90 from a game score of 1500, 120 from 3000 (15 below zero). The cards of every group laid that turn count, including the pile's top card. Until you reach it you cannot discard (Undo is always there, so this is never a dead end).
- The pile: a black 3 or a wild card on top blocks it. A wild card inside the pile, or having no melds yet, freezes it: you need two natural cards that match the top card. An unfrozen pile can also be taken with one natural plus one wild card, or by adding the top card to your own group of that rank. The whole pile joins your hand.
- Going out needs a canasta; out scores 100. Without one you must keep two cards in hand, so the last card is never stuck. No concealed-hand bonus.
- Cards left in hand count against you (joker 50, 2 and ace 20, 8 to king 10, 3 to 7 five). The game goes to 5,000; "One hand only" in the menu plays a single hand and the higher score wins. When the stock runs out the hand goes on only if the next player has already opened and can take the pile; otherwise it ends with no going-out bonus.

## Hand and Foot (1.1.0)
Audience: people who search for "hand and foot card game" and know it from the kitchen table. Their complaints about the leading app are deals that feel rigged and coins that run out (`docs/research/aso-daily/20261225.md`). Ours has neither, and says plainly what you still need.
- **Signature interaction: the going-out strip.** Three marks sit where the opening gauge was: a face-down card (your foot), a filled crown (a clean canasta), an outlined crown (a dirty canasta). Each has an empty ring, then a check in a filled disc. It replaces "why can't I go out?" with a glance.
- **Choosing the game.** Before the first move of a new game one button beside Hint offers the other game; it leaves once play starts. The menu always offers it. The game you leave is kept.
- **The foot** is a second card back beside the computer's hand; yours is the first mark of the strip.
- The snowflake stays lit in this game, because the pile always needs two natural cards; when the top card blocks the pile only the block mark shows.
- Rules: see README.

## Retention (ethical)
A running game score and "games won of played" in the menu. A quiet table ledger sits under it: hands played, canastas made and your best hand, kept on this device only and never reset by New game. No streaks, daily pressure, currency, energy, notifications or ads.

## Key events (local only, never transmitted)
The game reacts to these moments in its own state: first launch, hand start, draw, meld, canasta made, hand end, game end, hint used, undo used. No user content is sent anywhere, and no user content is logged beyond the game's own save. The ledger holds only three counters (hands, canastas, best hand).

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #0F4630 | page (evergreen baize) |
| FELT_DEEP | #082A1C | grain, table panel |
| SLOT / SLOT_EDGE | #17583E / #8FC7A8 | empty slot, outlines |
| ON_FELT | #F3EBD3 | text on felt |
| CREAM | #F8F1DE | cards, sheets, group tiles |
| INK | #1B1A14 | text on cream |
| BRASS / BRASS_EDGE | #CFA24A / #7A5A12 | accent, lit outline, crown, primary key |
| PALE | #CFE3D4 | pair mark |
| CARD_BACK | #6B1D2A | card backs (oxblood) |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue, green only with four-colour suits) |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on. Type: **Source Serif 4 Bold** (title, numbers, card ranks; variable file pinned to wght 700 with lining, tabular figures) + **Atkinson Hyperlegible** Regular/Bold (UI and body), both OFL in `fonts/`. No other catalog title uses this palette with this pairing (Spades teal, Hearts plum, Euchre navy, Crazy Eights violet, Gin Rummy burgundy).

Marks, never colour alone: a **wild card** carries a drawn star; a **group tile** shows its rank, its card count and a star when it holds wild cards; a **canasta** wears a crown, filled brass for a natural canasta and outlined for a mixed one; a **frozen pile** shows a snowflake and a **blocked pile** a bar in a circle; under cards of one rank in your hand a pill shows three dots (enough for a group) or two dots (a pair); the selected card is raised with a brass outline, a hinted card or pile has the outline without the raise; red 3s are a small card with a red 3 and a pip; the opening gauge is a gate icon with laid and needed points. Every card, tile, pile and gauge carries an accessibility name ("9 of hearts, selected", "Nines, 4 cards, 1 wild", "Pile frozen: two natural cards needed").

- **What the computer did**: a brass dot marks a computer group it laid or grew on its last turn (accessibility suffix ", new"), and the card it threw is named ", just thrown". Marks clear on your next draw and are not saved.

## Layout
Top to bottom: the computer's row (score, red 3s, face-down hand with its count) and its group tiles; a table panel with the stock (count beside it) and the discard pile (count, snowflake and block marks beside it); your group tiles; your row (name, score, red 3s, opening gauge while you still have to open); your hand sorted jokers, twos, then 4 to king and ace, then black 3s, in rows of 7 on a phone (up to 14 on a tablet). Cards are 44 to 66 px wide, so the whole card is the tap target and no two cards overlap. When the table would not fit the screen the rows compress (smaller tiles, shorter cards); a longer hand scrolls.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Lift a card | pop and raise | static raise |
| Draw / discard / sort | cards glide to the slot in 0.2 s (a drawn card flies from the stock) | snap |
| Illegal tap | short shake and a reason | reason only |
| Canasta made | chime and a small brass burst | chime only |
| Win a hand | celebration burst | none |

## Audio direction
Kit sounds: soft tap, card place, a low error tone, a chime for a canasta, a flourish for a won hand. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("Your turn: draw or take the pile.", "Computer took the pile and melded."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons and cards, four-colour suits, safe-area insets, undo inside your turn, and a "?" sheet with the rules in three illustrated steps, a key to every mark (sixteen entries), the house rules, and "Why?" for the last hint (the move in one plain sentence).

## Known limits
- The computer is simple and beatable: it takes the pile whenever it legally can and can still open, melds everything it can, and throws the card it needs least (black 3s first, wild cards last). It does not track your discards or count cards.
- House rules differ from some published Canasta rules: black 3s cannot be melded (so no "go out with black 3s"), no concealed-hand bonus, going out needs only one canasta, the opening minimum counts every card laid in the turn, and a canasta takes no more wild cards.
- Cards are still the kit's drawn faces (index and one large pip). The founder's real-deck rule (2026-12-20) is not met: the shared deck library is not built and its licence check is open.
- No return nudges: no game has a native notification bridge.
- In-game text is English only.
- Hints are the computer's own plan for your hand; they are sensible, not optimal.
- Undoing your draw does not restore the computer-turn marks.
- Not tested on a real device or with players. Age fit is not validated.
