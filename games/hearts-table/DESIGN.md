# Hearts Table — design system

Skills loaded for this build: `gamedev:card-game`, `gamedev:game-ui-ux`, `gamedev:godot-ui-control`, `gamedev:game-feel`, `gamedev:godot-gdscript-headless-testing`.

## Why this game exists
Search-led bet: "hearts offline" on the US App Store (see `docs/discovery.json` and `docs/research/top-20-offline-aso-games-2026-12-13.md`). The player job: classic Hearts against three computer players, at your own pace, with no ads, no account, and every point you take shown on the table. This is a hypothesis, not proven demand.

## Fantasy & context
A late card game in a quiet parlour: wine-dark felt, ivory cards, an apricot key button and gold marks. Three steady computer players sit West, North and East. Each plays for itself.

## First 30 seconds
The app opens straight into the first hand's pass. The coach line teaches by doing:
1. Pass: "Tap three cards to pass, then Pass."
2. First card: "Follow the suit led. Avoid hearts and the Q♠."
3. First trick taken: "Low score wins: a heart is 1, the Q♠ 13."

Your first real move is 4 taps in (three cards, then Pass). The signature moment comes at the end of a hand: a clean hand sweeps your plaque in gold, and the scoring sheet ranks the table.

## Core loop & pacing
Deal, pass three cards (left, right, across, then keep), 13 tricks (0.55 s per computer card, a 0.9 s pause to read a finished trick), score, next hand. A game runs to 100 points (about 6–10 hands), or 50 in a short game. There is no timer; nothing moves while it is your turn.

## Retention (ethical)
A table record in the menu (games, won, clean hands, moons shot). No streaks, currency, energy, notifications or ads.

## Visual system
| Token | Hex | Use |
| --- | --- | --- |
| FELT | #3A1D29 | page |
| FELT_DEEP | #2A1420 | grain |
| TABLE | #4A2635 | table inset |
| ON_FELT | #F7ECEF | text on felt |
| IVORY | #FBF7EE | cards, plaques, sheets |
| INK | #2A1F24 | text on ivory |
| ROSE | #B3263F | hearts taken, the Q♠ pill |
| PLUM | #6B2D3E | your name in standings, switches, card back |
| KEY / KEY_EDGE | #E9A46A / #8A4A23 | key button |
| GOLD | #F0C05A | winning card, picked cards, hearts broken, lowest score |

Contrast (WCAG): ON_FELT on FELT 13.1:1; ON_FELT on TABLE 11.2:1; INK on IVORY 14.9:1; ROSE on IVORY 6.0:1; INK on KEY 7.6:1; GOLD on TABLE 7.7:1; PLUM on IVORY 9.5:1; white on ROSE 6.4:1. `tests/test_contrast.gd` checks the live scene, also with High contrast.

Type: **Fraunces** (titles and scores, soft optical style) + **Figtree** (UI). Both OFL, in `fonts/`. No other catalog title uses this pairing.

Marks, never colour alone:
- The winning card and the cards picked to pass are lifted with a gold edge.
- Cards you can't play are faded *and* lowered.
- Points taken are drawn as small hearts, plus a "Q♠" pill for the queen.
- The lowest score's plaque gets a thicker gold border.
- The pass arrow points toward the receiver; a ring with a dot means keep your cards this hand.
- The heart badge is hollow (not broken) or filled (broken).
- A small drawn crescent on a score plaque means that player has every point so far, including at least five hearts, and may shoot the moon; it shows only during play, and the status line names the player once per hand.

Every mark has an accessibility name and a line in the "?" key.

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Deal | hand staggers in | instant |
| Cards received | the three new cards pulse once | none |
| Card played | glides from the seat to the centre in 0.22 s | snaps |
| Trick won | the four cards slide to the winner in 0.35 s | removed instantly |
| Illegal card | small shake, reason in the status line | no shake |
| Clean hand | your plaque sweeps gold | none |
| Game won | confetti burst | none |

## Audio direction
Kit sounds: a soft tap, a card place, a chime for a hint or a clean hand, a low error tone, and a solve flourish for a won game. Sound and Vibration switches are in the menu.

## Accessibility
- 16 px text floor (`test_text_size`), Larger text and High contrast.
- Reduce motion.
- Touch targets of 44 pt or larger.
- Four-colour suits.
- Safe-area insets.
- Undo for every card played. Passing can't be undone, because you have already seen the cards you received.
- A "?" help sheet with the rules, a key to every mark, and "Why?" for the last hint.

## Copy voice
Short, plain and adult. The status line holds at most 10 words. No exclamation marks and no praise for routine moves.

## QA modes
`tools/qa_shot.gd` modes: `launch`, `pass`, `mid`, `hand`, `moon`, `win`, `help`. Add `@<locale>` to capture a mode in one language, for example `mid@ja`.

## Languages
- 76 in-game languages: English (master) and 75 machine drafts, all `native review pending` until a reviewer signs them off. No language is claimed as reviewed.
- Every player-visible string, including card names, seat names, hint reasons and accessibility names, goes through `i18n/ui/*.json` → `tools/i18n_build.py` → `i18n/strings.csv`. Placeholders must keep the English order. Glyphs (♠ ♥ ♦ ♣), digits and the Q♠ pill stay as drawn. The game title "Hearts Table" stays in English.
- Menu → Language lists "Device language" first, then every language by its own name. Picking one rebuilds the screen in place and keeps the hand.
- Fonts: Figtree and Fraunces draw Latin. A bundled Lato Bold subset (OFL) draws Cyrillic, Greek, Vietnamese and Azerbaijani ə (added 2026-12-19), because the macOS device fallback drew them with wide gaps. `tests/test_font_cover.gd` checks that bundled fonts draw every letter of the Latin, Cyrillic, Greek and Vietnamese tables. Bundled Noto Sans SC/TC subsets draw Chinese. Other scripts use device fonts, checked on macOS only. Missing text falls back to English.
- Layout rules for long words: header and action buttons grow to fit their word (up to a cap), then step down to 16 px, then wrap. The key button steps from 20 px to 16 px before wrapping. Plaque names and side seat chips end in "…" when a name is too long, and the score's spoken name always says it in full.
- Gate: `tests/test_locales.gd` checks every language on the menu, mid-hand, pass, help, hand-end and win screens at 375×667 and 414×896, with Larger text off and on (259,443 checks, more than 30 languages required).

## Events
| Event | Sound | Motion | Status line |
| --- | --- | --- | --- |
| Card picked to pass | tap | card lifts, gold edge | "Pick N more" on the key |
| Pass confirmed | place | received cards pulse | "From West: …" |
| Card played | place | glides to the centre | "West to play." |
| Illegal card | error | small shake | the reason, one line |
| Trick taken | none | cards slide to the winner | "West took 2 points." |
| Hearts broken | none | badge fills | "Hearts are broken." |
| Moon watch starts | none | crescent appears, static | "West has every point so far." (once per hand) |
| Hint | chime | hinted card lifts | "Hint: 9♦."; "Why?" in the ? sheet |
| Undo | page | the table returns to before the card | "Undone." |
| Hand ends | chime for a clean hand, page otherwise | your plaque sweeps gold on a clean hand | scoring sheet |
| Game won | solve | confetti | winner line |

## Not doing
Jack of diamonds variants, Black Maria, online play, multiplayer, leaderboards or ads.

## Open validation
Age fit with players aged 40+, how the computer players feel, real-device performance, and search demand are all unverified.
