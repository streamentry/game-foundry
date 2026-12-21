# Spades Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Skills loaded for this build: `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Search-led bet: "spades offline" on the US App Store (see `docs/discovery.json` and `docs/research/top-20-offline-aso-games-2026-12-13.md`). The top ten for that query include apps with 25–344 ratings. The player job: partnership spades against the computer, at your own pace, with no ads, no account and no surprises at scoring time. This is a hypothesis, not proven demand.

## Fantasy & context
A late-evening card table under a warm lamp: deep teal felt, ivory cards, a copper key button and a brass spade that lights when spades are broken. You and a steady computer partner sit across from each other; West and East sit at the sides.

## First 30 seconds
The app opens straight into the first hand's bid, with no splash or menu. The coach line teaches by doing, in three steps:
1. Bid: "Tap a number: the tricks you expect to win."
2. First card: "Follow the suit led. Spades beat other suits."
3. First trick won: "Your bid plus Partner's is your team's goal."

Your first card is about 3 taps in (number, Bid, card). The signature moment comes at the end of each hand: the plaque stamps MADE or SET and the scoring sheet counts the hand line by line.

## Core loop & pacing
Deal, bid (computer seats bid in 0.5 s steps), 13 tricks (0.55 s per computer card, a 0.9 s pause to read a finished trick), score, next hand. A game is 500 points (about 8–12 hands), or 300 for a short game. There is no timer; nothing moves while it is your turn.

## Retention (ethical)
A table record in the menu (games, won, best hand, Nils made). No streaks, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #1D393E | page and table |
| FELT_DEEP | #14292D | table inset, grain |
| ON_FELT | #EAF1EC | text on felt |
| IVORY | #FBF7EE | cards, plaques, sheets |
| INK | #1E2629 | text on ivory |
| US | #1D6A85 | your team |
| THEM | #A4502A | opponents |
| COPPER / COPPER_EDGE | #D9894A / #8E4F22 | key button |
| BRASS | #F2C14E | winning card, broken spades, filled pips |
| CARD_RED / CARD_BLUE / CARD_GREEN | #B3261E / #1F5AA6 / #2E6B3A | suits (blue and green only with four-colour suits) |

Contrast (WCAG): ON_FELT on FELT 10.7:1; INK on IVORY 14.4:1; US on IVORY 5.7:1; THEM on IVORY 5.2:1; INK on COPPER 5.6:1; CARD_RED on IVORY 6.1:1; CARD_BLUE 6.4:1; CARD_GREEN 6.0:1; BRASS on FELT 7.3:1. `tests/test_contrast.gd` checks the live scene, also with High contrast.

Type: **Alegreya** (titles, scores; lining figures) + **Manrope** (UI). Both OFL, in `fonts/`. No other catalog title uses this pairing.

Marks, never colour alone: the winning card is lifted with a gold edge; unplayable cards are faded *and* lowered; bid rings fill with tricks and bags are drawn as small squares; a Nil bid is a "Nil" pill that is crossed out when broken; the spade badge is hollow (not broken) or filled (broken). Every mark has an accessibility name and a line in the "?" key.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Deal | hand staggers in | instant |
| Card played | glides from the seat to the centre in 0.22 s | snaps |
| Trick won | the four cards slide to the winner in 0.35 s | removed instantly |
| Illegal card | small shake, reason in the status line | no shake |
| Hand end | MADE/SET stamp pops; the Us plaque sweeps if made | static stamp |
| Game won | confetti burst | none |
| Last trick opened | sheet fades in; the winner's card is lifted with a gold edge | static sheet |

## Audio direction
Kit sounds: a soft tap, a card place, a chime when your team makes its bid, a low error tone, and a solve flourish for a won game. Sound and Vibration switches are in the menu.

## Accessibility
16 px text floor (`test_text_size`), Larger text and High contrast, Reduce motion, 44 pt or larger targets, four-colour suits, safe-area insets, an undo for every bid and card, and a "?" help sheet with rules, a key to every mark and "Why?" for the last hint.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## Last trick
A drawn icon button (two card outlines and a curved arrow, 48 pt, spoken name "Last trick") sits between Hint and the key button. It is disabled until a trick has been collected this hand. It opens a sheet with the four cards of the last trick in play order, each with its seat name, the winner's card lifted, and "Won by …". The record is saved with the hand, cleared on each deal and restored by undo; a missing or malformed record loads as "no trick yet" (`scripts/last_trick.gd`, `tests/test_last_trick.gd`).

## Events

Defined for later store-provided measurement only; the game sends no game-specific event funnel. Configured native releases send shared MAU statistics.
| Event | Sound | Motion | Status line |
| --- | --- | --- | --- |
| First launch | none | deal | coach step 1 |
| Bid confirmed | tap | bid ring appears | next seat to bid |
| Card played | place | glides to the centre | next seat to play |
| Illegal card | error | small shake | the reason, one line |
| Trick collected | none | cards slide to the winner | who won the trick |
| Last trick opened | tap | sheet | none |
| Hint | chime | hinted card or bid lifts | the hint; "Why?" in the ? sheet |
| Undo | page | table returns to before the action | "Undone." |
| Hand ends | chime when your team makes its bid | MADE/SET stamp | scoring sheet |
| Game ends | solve flourish when you win | confetti | winner line |

## QA modes
`tools/qa_shot.gd` modes (in `scripts/qa_hooks.gd`): `launch`, `bid`, `mid`, `hand`, `win`, `help`, `last`.

## Evidence tests
`tests/test_undo_stress.gd`: 1,557 seeded random actions over 33 hands and 5 games, 566 undos and 188 save → relaunch comparisons of the full state, double taps and corrupt saves. `tests/test_hint_legal.gd`: 200 seeded hands; every hint is legal and every reason is ≤ 16 words, ends with a full stop and has no exclamation mark.

## Languages
- 76 in-game languages: English (master) and 75 machine drafts, all `native review pending` until a reviewer signs them off. No language is claimed as reviewed.
- Every player-visible string (coach, status, hint reasons, help, menu, sheets, seat and card names, accessibility names) goes through `i18n/ui/*.json` → `tools/i18n_build.py` → `i18n/strings.csv` (152 strings). Placeholders keep the English order. Suit glyphs, digits and the title "Spades Table" stay as drawn.
- Menu → Language lists "Device language" first, then each language by its own name. The choice is saved as an optional `lang` key (old saves load with the device language) and switching rebuilds the screen in place, offline.
- Fonts: Alegreya and Manrope draw Latin; a bundled Lato Bold subset (OFL) draws extended Latin, Vietnamese, Greek and Cyrillic. Bundled Noto Sans SC/TC subsets (SIL OFL, `fonts/OFL-NotoSansCJK.txt`, about 140 KB each, cut by `tools/make_cjk_fonts.py`) draw Chinese, because iOS gives Godot no readable Chinese font. Other scripts use device fonts, checked on macOS only. Arabic, Hebrew, Persian and Urdu run right to left; the card table keeps its physical seats.
- Gate: `tests/test_locales.gd` checks every shipped language on the play screen, bid pad, help, menu, last trick, hand end and win sheet at 375×667 and 414×896 with Larger text off and on, and requires more than 30 languages.

## Not doing
Blind Nil, online play, jokers or other house variants, multiplayer, leaderboards or ads.

## Open validation
Age fit with players aged 40+, the AI's feel as a partner, real-device performance, and search demand are all unverified.
