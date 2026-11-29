# DESIGN.md: Right of Way (GF-108)

Research prototype for the merge-grid variant GF-108 (`docs/ideas/merge-grid-variants-2026-11-29.md` section 3.8). Every name, color, glyph and sentence here is original. Store and product approval are out of scope.

## Positioning

A turn-based sliding merge puzzle for adults who already know the swipe-to-merge loop and want one new rule they can explain in a sentence: every vehicle has an axis, so half the board refuses each swipe. Nothing moves unless the player moves. There is no timer, account, ad or network call.

## Three adjectives

Calm. Legible. Deliberate.

## Type scale

All text is 16 px or larger. Sizes in Godot theme overrides (canvas units):

| Role | Size |
| --- | --- |
| Title ("Right of Way") | 26 |
| Score | 18 |
| Buttons, checkbox | 17 |
| Overlay titles | 22 |
| Kicker, body, tile name and tier, status, best and moves | 16 |

One family: the engine default sans-serif. Tile names use weight by color, not by a second font. No custom font files are shipped.

## Colors (hex)

| Token | Hex | Use |
| --- | --- | --- |
| BG | #0C1419 | Night asphalt, screen background |
| PANEL | #132029 | Help and game-over panels |
| ROAD | #16232C | Board frame |
| ROAD_CELL | #1D303C | Empty cell |
| INK | #E9F1F4 | Primary text on dark |
| MUTED | #A9BCC7 | Secondary text on dark |
| ACCENT | #FFC857 | Kicker, overlay titles, primary button, focus ring |
| DARK_INK | #0C1419 | Text on light tiles and buttons |
| ALERT | #FF8A7A | Blocked outline, band and cue |
| RING | #5FD4C4 | Roundabout ring |
| BUTTON | #24404F | Secondary buttons |
| OVERRIDE_FILL | #2B2118 | Override wall |
| Tier fills 1 to 8 | #FFE08A, #B9F2A6, #A9E4FF, #CDB8FF, #FFC2A6, #F7F3A1, #9DE8D6, #FFFFFF | Vehicle body by tier |

Tier colors are decoration only. Every tile also carries its name, its tier number and its axis glyph.

## Contrast

Computed with the WCAG relative-luminance formula. Tests in `tests/test_scene.gd` enforce at least 4.5:1 for every text pair.

| Text on surface | Ratio |
| --- | --- |
| INK on BG | 16.25 |
| MUTED on BG | 9.48 |
| ACCENT on BG | 12.08 |
| DARK_INK on ACCENT (primary button) | 12.08 |
| DARK_INK on the lightest tier fill (#FFFFFF) | 18.59 |
| DARK_INK on the lowest tier fill (#CDB8FF, tier 4) | 10.53 |
| DARK_INK on ALERT (blocked band) | 8.12 |
| INK on BUTTON | 9.55 |
| INK on ROAD_CELL | 11.92 |
| INK on OVERRIDE_FILL | 13.76 |
| ALERT outline on ROAD_CELL (non-text cue) | 5.95 |

## Spacing

- Screen gutter 16 px on each side; top margin 12; column gap 10.
- Board: 4 by 4 cells of 88 px with 4 px gaps, inside an 8 px frame. Width 380 px at the 414 px design width.
- Arrow pad: 112 by 48 px buttons with 6 px gaps. Action row and checkbox: 48 to 52 px tall, so every touch target is at least 48 px.
- Tile: 4 px inset inside its cell, 12 px corner radius.

## Motion

| Event | Motion | Duration |
| --- | --- | --- |
| Tile arrives (spawn or merge) | Scale pop 1.12 to 1.0, back-out | 180 ms |
| Refused tile | Elastic nudge of 6 px to rest | 250 ms |
| Blocked cue | Outline, band and "BLOCKED" text stay on | 900 ms |

Reduce motion turns off every tween. The cue, outline and text still appear, and they are static. Reduce motion is saved to `user://settings.json`.

## Sound and haptics

None. The prototype is silent and has no vibration. Sound would be a later decision, not a default.

## Puzzle feedback

- Arrivals pop. Merged tiles pop with their new tier number, so a merge is visible even with motion reduced.
- A refused tile gets three cues at once: a thick alert outline, a red band reading "BLOCKED", and the status line naming the direction ("Nothing can move right. Try another way.").
- A changed swipe reports how many tiles stayed put.
- The roundabout is a teal ring under the tile. It is drawn before the tile, so the tile covers the center and the ring shows at the edges.
- Override is a dark wall with an amber octagon glyph and the word "Override" on it.
- Score, best and moves update on the same frame as the board.

## Icon brief

A light tile with a double-headed horizontal arrow (the H glyph) sits on a dark night street with a teal roundabout ring. Drawn with PIL by `tools/make_icon.py`. Original art; no stock or AI imagery. `icon_bg.png` is the dark street, `icon_fg.png` is the tile and ring inside the adaptive safe zone.

## Screenshots

No store screenshots exist yet. Windowed renders of the 414 by 896 layout were checked during build: a full board with a refused cue, and the How-to-play panel. Both were checked on the desktop renderer. They have not been checked on a physical phone.

## Glyph set

- H: double-headed horizontal arrow (the "left and right" axis).
- V: double-headed vertical arrow (the "up and down" axis).
- F: both arrows crossed (the free axis).
- Override: a solid octagon.

Glyphs are drawn with `draw_line` and `draw_colored_polygon`, not font characters, so they render the same on every platform. Each tile also has its accessible name, which says the axis in words.

## Accessibility

- Text is 16 px or larger. Contrast is at least 4.5:1 on every text pair.
- Tile identity uses name, tier number and glyph. Color is never the only cue.
- A refused move uses outline, text and position, not color alone.
- Reduce motion is available from the main screen and saved.
- Unlimited Undo. Restart asks first.
- Input: swipe (40 px minimum, dominant axis), four arrow buttons, arrow keys, WASD. A swipe is never the only route.
- Every control has an accessibility name. Board cells are named by row, column, tile, tier, axis and roundabout.
- Safe-area insets come from the vendored `safe_area.gd`. The root scroll takes the inset, so a notch or home indicator shrinks the view rather than covering it.
- Not yet checked: VoiceOver reading order, Dynamic Type, and touch on a real iPhone.

## Known limits

- Undo history lives in memory. It survives while the app runs, but not a relaunch; the saved state is the current board only.
- On small phones with a notch and home indicator, the content is taller than the usable height, so the root scroll is needed. Swipes that start on the board may fight the scroll on touch screens. This is unverified on a device.
