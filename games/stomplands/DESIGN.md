# DESIGN.md — Stomplands (GF-104)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Positioning

A calm, turn-based merge puzzle where your own friendly Giant walks through your city and crushes it into rubble to grow stronger. Nothing moves unless the player moves. Prototype only: `age fit not validated`, demand unknown.

## Three adjectives

Chunky. Readable. Unhurried.

## Type scale

| Role | Size | Weight | Use |
| --- | --- | --- | --- |
| Score | 26 px | regular | HUD score |
| Section title | 24 px | regular | "How to play", "Game over" |
| Best | 18 px | regular | best score |
| Body and labels | 16 px | regular | status lines, cell names, button text is 17 px |
| Tier number and glyph | 22 px | regular | bottom of each building cell |
| Giant power | 40 px | regular | number on the Giant panel |

Font: Godot default (one family). Minimum text size is 16 px everywhere (checked in `tests/test_scene.gd`).

## Colors (hex)

| Token | Hex | Use |
| --- | --- | --- |
| PAPER | #FFF4DC | app background, light text on dark fills |
| INK | #1E1A14 | body text, borders of Giants |
| ACCENT_TEXT | #7A3B24 | "Best" label |
| FRAME | #8A6E4B | board frame, control borders |
| CELL | #E9DFC7 | empty cell |
| TIER_1 | #F6E3A6 | Hut |
| TIER_2 | #EDC66E | Suburb |
| TIER_3 | #E2A24C | Downtown |
| TIER_4 | #D9803D | Tower |
| TIER_5 | #7A3B24 | Skyscraper |
| RUBBLE | #5B5246 | Rubble |
| YOUR_GIANT | #2A6F62 | player Giant |
| WILD_GIANT | #8E2C4E | Wild Giant |
| BUTTON | #2A5F86 | primary buttons |
| BUTTON_ALT | #E9DFC7 | secondary buttons |
| FOCUS | #D17A00 | keyboard focus ring |

## Contrast

Every text pair is at least 4.5:1, checked in `tests/test_scene.gd`. The lowest pairs are about 5.4:1 (paper on Your Giant) and 5.9:1 (ink on Tower). Color is never the only cue: each tile has a name, a glyph and a tier number, and each Giant has a title and a number.

## Spacing

4 px gap between board cells. 16 px side gutters. 8 px between controls. Buttons and arrows are at least 52 px tall (minimum 48 px required). Cell corner radius 10 px; control corner radius 12 to 14 px.

## Core loop

```
read the city -> swipe / arrow / key (or tap Suggest first)
      -> slide + merge -> your Giant steps -> Wild Giants step -> spawn
      -> moment line names what happened -> records update -> read the city
blocked swipe -> gentle nudge + "Nothing can slide that way" (no turn used)
```

## Motion

| Moment | Motion | Duration | Easing | Reduce motion |
| --- | --- | --- | --- | --- |
| Changing move | board fades in from 90% | 0.12 s | cubic ease-out | off |
| Blocked move | board nudges 6 px toward the swipe and back (drawn offset, layout never moves) | 0.16 s | cubic out, then in-out | off; the text note still shows |
| Hatch, won fight, power up | gold (FOCUS) 3 px outline around your Giant until the next move | static | none | unchanged (static) |

Reduce motion is stored in `user://stomplands_settings.json`. No timers, no looping animation. Covered by `tests/test_motion.gd`.

## Moment line, hint and records

- **Moment line** (`scripts/events.gd`): one calm sentence under the status lines after a hatch, won fight, fallen Giant, Wild Giant arrival, power up, first Skyscraper or cleared Rubble. Empty on quiet moves, cleared by Undo and Restart.
- **Suggest** (`scripts/hint.gd`): looks one move ahead with no spawn and no randomness, picks a side and says why ("Try Left: two Suburbs merge."), and focuses that arrow. Free, unlimited, never changes the game. Over 100 seeds, following it gives a median score of 1137 against 1017 for random play (`tests/test_hint.gd`); it is a nudge, not a solver.
- **City records** (`scripts/records.gd`, own file `user://stomplands_records.json`, the v1 save is untouched): tallest building, Giants hatched, Wild Giants defeated, games finished. Shown on the game-over panel and under How to play. Records only grow; a first Downtown, Tower or Skyscraper adds "New record: first …" to the moment line. Known limit: undoing out of a finished game and finishing again counts a second finish.

## Event list (E2)

No game-specific event-funnel analytics exist in the build; these are the in-game events a future, consented measurement would use, as produced by `Events.describe`: `hatch`, `fight_won`, `giant_fell`, `wild_arrived`, `power_up`, `first_skyscraper`, `rubble_cleared`, plus `move`, `blocked_move`, `undo`, `restart`, `suggest`, `game_over`.

## Sound and haptics

None. The prototype is silent and sends no haptics.

## Puzzle feedback

- A move that changes nothing is ignored and spawns nothing.
- Score and Best update on every changing move.
- The Giant panel shows its power as a number; the status line says when a Wild Giant is due ("Wild Giant in N moves").
- Game over shows a panel with the final score and Best.

## Icon brief

An original 1024 px icon drawn by `tools/make_icon.py`: a daylight city of five stacked building tiers, a rubble heap, and a chunky teal Giant with a power badge. No text, no stock or AI art, and no resemblance to any monster or film character.

## Screenshots

`docs/screenshots/` holds 20 layout captures from `tools/qa_capture.gd` (five widths, portrait and landscape, at 100% and 150% text). They show real play after 12 seeded moves. Real-device screenshots (compact iPhone and a large iPhone, portrait) are still required before any playtest.

## Accessibility

- Input: swipe (40 px minimum, dominant axis), four arrow buttons at 52 px, keyboard arrows and WASD. A blocked swipe gets a nudge and a text note, so it never feels missed.
- Actions: Undo, Restart, Rules (spoken as "How to play") and Suggest in one row at 100% text, two columns at 125% and 150%.
- Unlimited Undo; Restart asks for confirmation first.
- How-to-play panel explains the rules in plain words.
- Reduce-motion toggle.
- Text size control: 100%, 125% or 150%. It scales every font size; cell names shrink only to fit their cell and never go below 16 px.
- Each board cell is a screen reader item (for example "Row 2, column 3: Suburb, tier 2"). A Giant is described once, on its top-left cell.
- No timer, account or ads. No network is needed to play. Configured native releases send minimal first-party usage statistics to count monthly active devices; turn them off in Settings.
- Labels at 16 px or larger at 100%; contrast at least 4.5:1.

## Originality notes

Rules, names and art are original. Working title "Stomplands" is not cleared by trademark search (`not run`).
