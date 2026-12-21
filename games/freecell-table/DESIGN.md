# FreeCell Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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

Milestone seals (`scripts/milestones.gd`): the 1st, 10th, 25th, 50th, 100th, 250th and 500th deal won shows a pressed seal with the number and one calm line ("Tenth deal won.") on the win sheet, once, and the menu shows the seals earned. Seals derive from `games_won`, so there is no new save data and nothing to lose. A reloaded or replayed win never shows a seal again.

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

Marks, never colour alone: a lifted card with a coral edge is selected; a coral outline marks where a hint goes; while a card is selected, a dashed outline with a small notch marks each place it can go (menu switch "Show where cards fit"); each foundation carries its suit glyph; empty cells and columns are drawn slots. Every card and slot has an accessibility name ("Free cell 2, empty", "Hearts foundation, 3 cards").

## Motion language
| Event | Motion | Reduce motion |
| --- | --- | --- |
| Select | card lifts 6 px | static lift |
| Move | cards glide to the slot in 0.2 s | snap |
| Illegal tap | short shake and a reason | reason only |
| Deal won | celebration burst | none |

## Audio direction
Kit sounds: soft tap, card place, a low error tone, a flourish for a cleared deal. Sound and Vibration switches are in the menu.

## Hints
A hint lights the first move of a winning line that the built-in solver finds from the current position (`scripts/hint_search.gd`). The solver sends safe cards home after every move, as the table does. Each search is capped at 1,000 steps and 400 ms, so the table never stalls. While the player follows the line, later hints reuse it with no new search. If no line is found, the hint falls back to the best one-move guess, and "Why?" says "No sure way out found from here; Undo may help." A position where the search failed is not searched again. Undo, restart and a new deal clear the line. Evidence: `tests/test_hint_path.gd` (pressing only Hint wins 7 of the 8 deals 1–8; every hint is legal; the fallback note appears only when unsure) and `tests/test_deals.gd` (the solver wins 37 of the first 40 numbered deals at 40,000 steps; deals 8, 21 and 35 are not solved within that budget, which does not prove they cannot be won).

## Events (E2)
There are no game-specific event-funnel analytics in the game. Store consoles provide installs and crashes; shared first-party telemetry provides monthly active device counts. These are the moments a future, opt-in measurement would name; none is recorded or sent today: first launch, deal start (numbered or daily), deal won (moves, hints used), deal restarted, hint shown (sure or guess), undo, language changed, a daily deal cleared.

## Accessibility
16 px text floor, Larger text, High contrast, Reduce motion, 44 pt targets on all buttons, four-colour suits, safe-area insets, unlimited undo, and a "?" sheet with rules, a key to every mark and "Why?" for the last hint. Cards are 43–50 px wide on a phone, which is smaller than the 44 pt button target; the slot and card taps use the whole card rectangle and Larger text does not enlarge cards. This is a known limit, to be tested with players.

## Languages
The game follows the phone's language, or a choice under Menu › Language (endonyms, "Phone setting" first). 39 languages: English plus 38 machine drafts, all **native review pending**: ar, bg, bn, ca, cs, da, de, el, es, fa, fi, fil, fr, he, hi, hr, hu, id, it, ja, ko, ms, nb, nl, pl, pt_BR, pt_PT, ro, ru, sk, sv, th, tr, uk, ur, vi, zh_CN, zh_TW. Sources are `i18n/src/<code>.json` (110 keys, each a complete sentence or label); `python3 tools/build_strings.py` builds `i18n/strings.csv`, and `--check` rejects missing keys, empty cells and placeholder mismatches. The product name "FreeCell Table" stays English in every language. Card names are built from translated rank and suit words, so "ace of hearts" reads in each language's own order. The word count of the game is unchanged. Fonts fall back to bundled ones first: Fraunces titles and numbers to Nunito, then a bundled Greek subset of Lato (OFL, `fonts/OFL-Lato.txt`; `scripts/font_chain.gd`), because Nunito has no Greek and the device fallback drew Greek, and Russian titles, with broken letter spacing and detached accents (2026-12-19). Chinese, Japanese and Korean glyphs then use explicit system fallbacks (`I18n.fallbacks`), ordered by language. `tests/test_font_cover.gd` checks that bundled fonts draw every letter of the Latin, Cyrillic, Greek and Vietnamese tables. `tests/test_locale.gd` checks every language's table, untranslated-text leaks (pseudo-locale), that every screen fits at 375×667 and 414×896, and that a lit hint is translated.
