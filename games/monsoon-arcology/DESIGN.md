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

4 px grid. Screen margin 12 px sides, 10 px top, 12 px bottom. Column gap 10 px. Board tile 82 px with 4 px gaps and 8 px well padding. Targets at least 48 px (buttons 52 px, reduce-motion switch 48 px). Column gap 8 px. Layout: header, season banner, board, one message line, Undo / New run / How to play, Reduce motion / Text size, one arrow row. tools/qa_capture.gd: 20 shots at 320 to 1024 wide, portrait and landscape, 100 and 150 percent, with no clipping or overlap (issues=0). At 150 percent, buttons stack one per row and the page scrolls.

## Motion

- Newly changed tiles pop from 86 percent scale to 100 percent in 140 ms (back-out ease).
- Season change is a background tint change (instant), not a slide.
- Reduce motion turns off the pop. It is a switch on the main screen and is saved on this device.
- No timers, no looping animation, no shake on failed moves (a text message says why).

## Sound and haptics

None. The game is silent and has no haptic calls. Feedback is visual text.

## Puzzle feedback

- Every changing move shows a one-line message: season arrival, wilted plants, mudslide crushes, Arcology grown, points gained.
- A swipe that moves nothing says "Nothing moves <direction>", spawns nothing and does not advance the season.
- The banner always shows: season name with an emblem, the season rule in words, and the forecast ("Next: Heatwave in 3 moves").
- Game over and win are full overlays with text, not colour alone.

## Icon brief

`icon.png`, 1024 by 1024, drawn by `tools/make_icon.py`. A dark teal rain-streaked sky, a terraced arcology of five greened stages under a glass dome, a sun disc, and a water band at the base. Original geometry; no stock, trace or generated art.

## Screenshots

`docs/screenshots/`: 20 shots from tools/qa_capture.gd (windowed Godot), issues=0. Contact-sheet review found and fixed overlapping tile labels at 150 percent. A grayscale check of the 375 by 812 shot still shows every tile state. Real-phone screenshots (notch, Dynamic Island) are still required before any release.

## Accessibility

- Tiles show a tier number in a small ink badge, a shape glyph and a name. Colour is never the only cue. Water is a wave shape. Each cell has a screen-reader name such as "Row 2, column 3: Sprout, tier 2", with words for a Heatwave plant at risk of wilting.
- Input: swipe (at least 40 px, dominant axis), four arrow buttons (52 px), arrow keys, WASD. A drag that starts on the board never scrolls the page.
- Text size control (100, 125, 150 percent). Every button and board cell has a name (tests/test_access.gd).
- Undo is unlimited. Restart asks for confirmation. How to play explains each season.
- Reduce motion switch. No timers. No sound-only cues.
- Focus ring on buttons. Text at least 16 px.
- Not yet tested with VoiceOver, Dynamic Type or adults 40+ (open).
