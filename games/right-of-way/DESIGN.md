# DESIGN.md: Right of Way (GF-108)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Research prototype for the merge-grid variant GF-108 (`docs/ideas/merge-grid-variants-2026-11-29.md` section 3.8). Every name, color, glyph and sentence here is original. Store and product approval are out of scope.

## Positioning

A turn-based sliding merge puzzle for adults who already know the swipe-to-merge loop and want one new rule they can explain in a sentence: every vehicle has an axis, so half the board refuses each swipe. Nothing moves unless the player moves. There is no timer, account, ad or network call.

Audience: adults 40+. No age band (40–49, 50–64, 65+) has been chosen or tested, so no band is claimed.

## Three adjectives

Calm. Legible. Deliberate.

## Type scale

All text is 16 px or larger at 100%. The Text size control (100%, 125%, 150%, saved in `user://settings.json`) scales every size from its base, and the layout scrolls rather than clips at 150%. Sizes in Godot theme overrides (canvas units, at 100%):

| Role | Size |
| --- | --- |
| Title ("Right of Way") | 26 |
| Score | 18 |
| Buttons, checkbox | 17 |
| Overlay titles | 22 |
| Kicker, body, tile name and tier, status, best and moves | 16 |

One family: the engine default sans-serif. Tile names use weight by color, not by a second font. No custom font files are shipped.

Above 100% text the tile names are not drawn: a seven-letter name does not fit the 84 px cell at 150%. The tier number, the glyph and the full name (in the spoken name) remain.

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

Computed with the WCAG relative-luminance formula. Tests in `tests/test_scene.gd` enforce at least 4.5:1 for every text pair, and `tests/test_contrast_7.gd` shows every text pair already meets 7:1 (lowest MUTED on PANEL, 8.45), so the default screen is the high-contrast screen.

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
- Board: 4 by 4 cells of 84 px with 4 px gaps, inside an 8 px frame. Width 364 px at the 414 px design width.
- Arrows: one row of four buttons (Left, Up, Down, Right), 48 px tall, so the whole screen fits a 414 by 896 phone without scrolling at 100%. Action row (Undo, Restart, How to play), Reduce motion and the Text size row are each 48 px tall, so every touch target is at least 48 px.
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
- A refused tile gets three cues at once: a thick alert outline, a red band reading "BLOCKED" (reading "Stuck" above 100% text, where the band is taller), and the status line naming the direction ("Nothing can move right. Try another way."). The spoken name says "blocked". The band replaces the "Tier N" line, so the tier number moves to the top-left corner while the cue is on; nothing is lost. Outline, band and word are the cue; none of it relies on color.
- Axis and override glyphs sit inside the tile with at least 4 px to spare at every text size (`CellView.glyph_fits`, checked in tests/test_access.gd). Above 100% text the glyph is larger, since the tile has no names to make room for.
- A changed swipe reports how many tiles stayed put.
- The roundabout is a teal ring under the tile. It is drawn before the tile, so the tile covers the center and the ring shows at the edges.
- Override is a dark wall with an amber octagon glyph and the word "Override" on it.
- Score, best and moves update on the same frame as the board.
- **Hint** (action row: Undo, Hint, Restart, Rules). `Rules.hint` previews the four swipes and picks the highest merge score, then the most empty cells, then the fewest blocked tiles; ties keep left, right, up, down. The status line says it in words ("Hint: Left merges 2 pairs for 12 points." or "Hint: Up keeps the most room free.") and the arrow gets a 3 px amber outline and the spoken suffix "suggested". It reads only; the next move, undo or restart clears it. Unlimited and unscored.
- **Garage.** The save keeps `top_tier`, the highest vehicle ever reached on this device. The first time a tier above 2 appears, the status line says "New on your street: Tram, tier 6." and that tile gets a 3 px gold ring outside its body for the cue time (no nudge with Reduce motion; the spoken name adds "new vehicle"). How to play lists all eight tiers under "Your garage", locked ones as "Tier N: not reached yet".
- **Unreadable save.** If the save exists but cannot be read, the first status line says so and whether the best score was kept. A missing file (first launch) says nothing.

## Icon brief

A light tile with a double-headed horizontal arrow (the H glyph) sits on a dark night street with a teal roundabout ring. Drawn with PIL by `tools/make_icon.py`. Original art; no stock or AI imagery. `icon_bg.png` is the dark street, `icon_fg.png` is the tile and ring inside the adaptive safe zone.

## Screenshots

No store screenshots exist yet. `docs/screenshots/` holds the 20 QA captures from `tools/qa_capture.gd` (not store frames). They were checked on the desktop renderer and have not been checked on a physical phone.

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
- Every control has an accessibility name (arrows read "Swipe left" and so on). Board cells are named by row, column, tile, tier, axis in words ("moves left-right", "moves up-down", "moves any way") and roundabout; a refused tile adds "blocked" while its cue is on.
- Safe-area insets come from the vendored `safe_area.gd`. The root scroll takes the inset, so a notch or home indicator shrinks the view rather than covering it.
- Not yet checked: VoiceOver reading order, and touch on a real iPhone. The Text size control replaces Dynamic Type.

## Key events (E2)

The build sends no game-specific event funnel. These are the moments a future, opt-in, privacy-reviewed measurement would name; today each one is only visible on screen.

| Event | Where in code | What the player sees |
| --- | --- | --- |
| First launch | `main.gd` `_ready`, no save file | Fresh board, start sentence |
| Save could not be read | `Progress.load_report` reason | Calm note in the status line, best kept when readable |
| Move | `_move` | Pops, blocked cue, "Swiped left. N tiles stayed put." |
| Refused move | `_move`, unchanged board | "Nothing can move right. Try another way." plus cue |
| Hint | `_hint` | "Hint: Left merges 2 pairs for 12 points." and amber outline on that arrow |
| New vehicle reached | `_move`, tier above `top_tier` | "New on your street: Tram, tier 6." and a gold ring |
| Undo | `_undo` | "Undid the last move." |
| Restart | `_restart` after the confirmation | "New game." |
| Game over | `_move`, no legal swipe | Game over card with Undo and New game |

## Known limits

- Saves from before the garage have no `top_tier`; it is derived from the saved board, so a vehicle reached in an earlier, finished game may be noted again once.

- Undo history lives in memory. It survives while the app runs, but not a relaunch; the saved state is the current board only.
- At 150% text the content is taller than the usable height on phones, so the root scroll is needed to reach the last row. Board swipes are consumed before the scroll sees them (tests/test_touch.gd); the scroll itself is unverified on a device.
