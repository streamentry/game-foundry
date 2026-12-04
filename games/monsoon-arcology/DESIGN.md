# DESIGN.md: Monsoon Arcology

Product spec for `games/monsoon-arcology`, built on the root `DESIGN.md` principles. Status: prototype, age fit not validated, demand unknown.

## Positioning

A turn-based sliding merge for adults 40+ who like a familiar swipe puzzle. The player gets an endless run of plant merges, with a calm, legible board and no timer. The climate changes the rules every 15 moves, so the habit that worked last season stops working. The age band (40-49, 50-64, 65+) is not yet validated.

## Three adjectives

Growing. Legible. Patient.

## Type scale (all sizes at least 16 px at 100 percent)

Text size control: 100, 125 or 150 percent, saved on the device. Every size below scales with it, and the UI rebuilds on change. Tile names stop scaling at 125 percent, because an 82 px tile cannot hold 150 percent names without breaking words; the screen-reader name always has the full name.

| Role | Size | Notes |
| --- | --- | --- |
| Title | 22 px | Single line |
| Score | 22 px | Right column |
| Season name | 22 px | Banner |
| Body, rules, labels | 16 px | Wraps |
| Buttons | 17 px | 52 to 56 px tall |
| Tile label | 16 px | Name wraps to two lines; tier badge top-left |

Font: engine default (Open Sans). One family, no custom font file.

## Colours (hex)

| Token | Hex | Use |
| --- | --- | --- |
| Ink | `#1D3A2F` | All body text, borders |
| Paper (Temperate) | `#EEF3E6` | Background |
| Heatwave tint | `#F6E9D0` | Background, Heatwave |
| Monsoon tint | `#DCE9EE` | Background, Monsoon |
| Solar tint | `#F7F0C4` | Background, Solar Bloom |
| Board frame | `#2E4A3D` | Board well |
| Button | `#2F5D4A` with ink `#F4F8EE` | Secondary actions |
| Primary | `#E9A23B` with ink `#1D3A2F` | New run |
| Disabled | `#9FB0A3` with ink `#1D3A2F` | Disabled Undo |
| Focus ring | `#B5561B` | 3 px keyboard focus |
| Water | `#9CCBEF` | Water tiles |
| Tile ramp (tier 1 to 11) | `#D8EEC4`, `#BFE3A0`, `#A3D684`, `#8ACB86`, `#76C3A0`, `#E9C25E`, `#F0A863`, `#92D3CB`, `#8CC9E0`, `#FFD45C`, `#FFF0A8` | Plant tiers |

## Contrast (WCAG 2.x, computed)

Lowest text pair: ink on primary `#E9A23B` at 5.7:1; ink on disabled at 5.4:1; ink on the Grove tile at 5.9:1; button ink on button at 7.0:1. Ink on paper is 11.0:1. Every text pair is above 4.5:1. The board frame and the hover state carry no text in the ink colour.

## Spacing

4 px grid. Screen margin 12 px sides, 10 px top, 12 px bottom. Column gap 10 px. Board tile 82 px with 4 px gaps and 8 px well padding. Targets at least 48 px (buttons 52 px, reduce-motion switch 48 px). Column gap 8 px. Layout: header, season banner, board, one message line, a 3-by-2 action grid (Undo, Tip, New run / How to play, Journal, Settings), one arrow row. Reduce motion, High contrast and Text size sit in the Settings sheet, one tap away, so the whole screen fits a 375 by 812 phone at 100 percent text. tools/qa_capture.gd: 20 shots at 320 to 1024 wide, portrait and landscape, 100 and 150 percent, with no clipping or overlap (issues=0). At 150 percent, buttons stack one per row and the page scrolls.

## Motion

- Newly changed tiles pop from 86 percent scale to 100 percent in 140 ms (back-out ease).
- Season change is a background tint change (instant), not a slide.
- Reduce motion turns off the pop. It is a switch on the main screen and is saved on this device.
- No timers, no looping animation, no shake on failed moves (a text message says why).

- First growth of a stage (ever, on this device): a ring of six ink leaves blooms from the tile, 0.6 to 1.25 scale while fading, 450 ms, TRANS_BACK / EASE_OUT. It is a child of the tile, so the tile's own scale is untouched. Off under Reduce motion.

## Sound and haptics

None. The game is silent and has no haptic calls. Feedback is visual text.

## Puzzle feedback

- Every changing move shows a one-line message: season arrival, wilted plants, mudslide crushes, Arcology grown, points gained.
- A swipe that moves nothing says "Nothing moves <direction>", spawns nothing and does not advance the season.
- The banner always shows: season name with an emblem, the season rule in words, and the forecast ("Next: Heatwave in 3 moves").
- Weather warnings (2026-12-04): during a Heatwave, and in the last 3 moves before one, every top-row plant that would wilt carries an orange `#B5561B` inner border and a "!" mark; during a Monsoon every Seed a Down swipe would crush carries the border and a drop mark. While a warning applies, the banner's rule line is replaced by the count in words ("1 plant at risk of wilting: touch Water or move it down."), so the banner keeps its height. `Rules.at_risk_cells` mirrors `wilt_top_row` and `crush_seeds` exactly (tests/test_risk.gd, 500 boards).
- Tip (2026-12-04): unlimited and free. It suggests one direction with a reason ("Try Left: it merges plants for +16 and nothing wilts.") and fills that arrow button amber. `scripts/hint.gd` simulates each direction like `apply_move` without spawning and never reads the random state; when four or fewer cells are empty it counts, for every empty cell, whether a Seed or Water landing there would leave no move. Following the tip lasts a median 73 changing moves over 200 seeds, against 64 for random swipes and 106 for the spawn-peeking greedy policy. It is a nudge, not a solver.
- Growth journal (2026-12-04): all 11 stages, each with its glyph and "First grown on move N", "Already grown" or "Not grown yet", plus "N of 11 stages grown". The first time a stage is ever grown the message adds "First Greenhouse grown. It is in your journal." The win overlay shows the drawn Arcology tile.
- A save that cannot be read is kept as `monsoon-arcology_v1.json.bad`, and the player sees: "Your saved run could not be read, so a fresh board is ready. Your text and motion choices are back to default."
- Game over and win are full overlays with text, not colour alone.

## Icon brief

`icon.png`, 1024 by 1024, drawn by `tools/make_icon.py`. A dark teal rain-streaked sky, a terraced arcology of five greened stages under a glass dome, a sun disc, and a water band at the base. Original geometry; no stock, trace or generated art.

## Screenshots

`docs/screenshots/`: 20 shots from tools/qa_capture.gd (windowed Godot), issues=0. Contact-sheet review found and fixed overlapping tile labels at 150 percent. A grayscale check of the 375 by 812 shot still shows every tile state. Real-phone screenshots (notch, Dynamic Island) are still required before any release.

## Saved data

`user://monsoon-arcology_v1.json`, version 1. Keys added on 2026-12-04 are optional, and a missing or malformed value falls back without discarding the save: `high_contrast` (bool, default false) and `journal` (tier string to first-grown move; seeded from `best_tier` for older saves).

## Accessibility

- Tiles show a tier number in a small ink badge, a shape glyph and a name. Colour is never the only cue. Water is a wave shape. Each cell has a screen-reader name such as "Row 2, column 3: Sprout, tier 2", with words for a Heatwave plant at risk of wilting.
- Input: swipe (at least 40 px, dominant axis), four arrow buttons (52 px), arrow keys, WASD. A drag that starts on the board never scrolls the page.
- Text size control (100, 125, 150 percent). Every button and board cell has a name (tests/test_access.gd).
- Undo is unlimited. Restart asks for confirmation. How to play explains each season.
- Reduce motion switch. No timers. No sound-only cues.
- High contrast switch (Settings): board well `#0F1F18`, 4 px ink tile borders, white hollow empty cells, tile names on a white plate (ink on white 12.3:1; every tile fill against the well at least 8.2:1). Saved on the device. tests/test_contrast.gd computes every pair.
- Focus ring on buttons. Text at least 16 px.
- Not yet tested with VoiceOver, Dynamic Type or adults 40+ (open).
