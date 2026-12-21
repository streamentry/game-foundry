# Gin Rummy Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Skills loaded for this build: `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:game-ai`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
A calm, offline, ad-free, no-timer Gin Rummy against a simple computer opponent for adults 40+, who already know the game. This is a hypothesis to test with players, not proven demand. The player job: a relaxed hand of gin on the sofa, with undo inside your own turn and hints that explain themselves.

## Fantasy & context
A card room in the evening: deep burgundy baize under a brass lamp, cream cards, a brass bar under every group you have built.

## First 30 seconds
The app opens straight into hand 1 with you to move. A coach line teaches by doing and advances on the real action:
1. "Draw a card: tap the stock or the pile." (advances on your first draw)
2. "Tap a card to pick it, then Discard." (advances when you pick a card)
3. "Make runs and sets. Knock at 10 or less." (clears on your first discard)

First real move: one tap on a pile. Signature moment: the end-of-hand sheet that turns both hands over, groups them, shows the layoffs and the points ("Gin", "You knocked", "Undercut"). No splash, streaks, timers, currency or ads.

## Core loop & pacing
Draw (stock or top discard), pick a card, Discard, or Knock/Gin when the cards you keep carry 10 or fewer deadwood points. The computer replies in under a second (instant with Reduce motion). Nothing is timed. Undo is unlimited inside your own turn (it takes back the draw) and stops when you discard.

Rules as built (house simplifications are listed in the README): 10 cards each, 52-card deck, aces low, runs never wrap, layoffs onto the knocker's groups are applied automatically for the defender, gin 25 bonus plus the other hand's deadwood, undercut 25 bonus plus the difference, first to 100, the hand is a draw when the stock falls to two cards.

## Retention (ethical)
A running game score, "Games won X of Y" and "Hands won X of Y · Gins Z" in the menu only (saved on the device; old saves load zeros; a drawn hand counts as played, not won). No streaks, daily pressure, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #4A1426 | page (burgundy baize) |
| FELT_DEEP | #2B0A16 | grain, table panel |
| SLOT / SLOT_EDGE | #611F37 / #D69AA7 | empty pile slot, outlines |
| ON_FELT | #F8EAE2 | text on felt |
| CREAM | #FAF3E4 | cards, sheets |
| INK | #241018 | text on cream |
| BRASS / BRASS_EDGE | #D9A441 / #7C5A14 | accent, run bar, lit outline, primary key |
| SAGE | #9CCFB2 | set bar |
| CARD_BACK | #1F3A4D | card backs |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue, green only with four-colour suits) |

Contrast is checked live by `tests/test_contrast.gd`, also with High contrast on. Type: **IBM Plex Serif Bold** (title, numbers, card ranks) + **Atkinson Hyperlegible** Regular/Bold (UI and body), both OFL in `fonts/`. Both are static files, so no variable-font weight file is needed. No other catalog title uses this pairing.

Marks, never colour alone: a **run** is a brass bar with three rising steps, a **set** is a sage bar with three equal dots, deadwood has no bar; the selected card is raised with a brass outline, a hinted card or pile has the outline without the raise; the deadwood chip is a drawn slashed card plus a number. When some discard leaves 10 or fewer deadwood, a static brass rounded frame surrounds the slashed card (a ring would read as a "not allowed" sign), the chip is named "Deadwood 6, you can knock" ("you can go gin" at 0) and, with no card picked, the status line reads "You can knock: pick a card." or "You can go gin: pick a card.". It says that a knock exists, never which card; the hint still does that. The "?" key lists the frame. Every card, pile and chip carries an accessibility name ("7 of hearts, in a run", "Stock, 31 cards. Tap to draw", "Deadwood 6").

## Layout
Computer's face-down hand on top, a table panel with the stock (count beside it) and the discard pile, your row (name, score, deadwood), then your hand in two rows of up to six, groups kept together and never split across rows. Wide windows use one row of eleven. Cards are 55 to 70 px wide on a phone, so the whole card is the tap target and no two hand cards overlap.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Pick a card | pop and raise | static raise |
| Draw / discard / sort | cards glide to the slot in 0.2 s (a drawn card flies from the stock) | snap |
| Illegal tap | short shake and a reason | reason only |
| Win a hand | celebration burst | none |

## Audio direction
Kit sounds: soft tap, card place, a low error tone, a flourish for a won hand, a chime otherwise. Sound and Vibration switches are in the menu.

## Copy voice
Short, plain, adult. The status line holds at most 10 words ("Your turn: draw a card.", "Computer took the 7 of clubs."). No exclamation marks, no praise for routine moves, no brain or health claims.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, four-colour suits, safe-area insets, undo inside your turn, and a "?" sheet with the rules in three illustrated steps, a key to every mark and "Why?" for the last hint (it says why the discard or the pile is best).

## Local events (E2; these stay on the device)

| Event | Where | Effect |
| --- | --- | --- |
| draw (stock / pile) | `_take` | undo point pushed, coach step 1 |
| pick a card | `tap_card` | selection, coach step 2 |
| discard | `_discard` | undo cleared, computer turn |
| knock / gin | `knock` | hand ends |
| hand end | `_end_hand` | scores, hands/gins ledger, games ledger, end sheet |
| hint | `hint` | lit card or pile, "Why?" text |
| undo | `undo` | restores the pre-draw table |

These are local code paths, not the telemetry events; the game sends only first-party usage telemetry (app opens, sessions, active days; switch in Settings).

## Evidence tests (2026-12-17)
`test_undo_stress` (1,006 actions, 277 undos, exact restore), `test_meld_oracle` (independent brute-force deadwood oracle, 2,000 + 500 hands), `test_hint_legal` (300 hands, 4,080 hints legal, why ≤ 15 words), `test_knock_cue`, `test_ledger`.

## Known limits
- The computer plays from its own hand and the visible pile; it is simple and beatable, not a strong player. It does not track your discards.
- Layoffs are automatic for the defender; there is no manual layoff screen.
- No first-turn pass rule: the player to move may take the upcard or draw.
- Not tested on a real device or with players. Age fit is not validated.
