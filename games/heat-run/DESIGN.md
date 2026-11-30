# DESIGN.md: Heat Run

## Positioning

A turn-based caper merge puzzle set in the fictional harbour town of Port Saltmere. Every swipe is a turn; nothing moves until the player moves. The rule that breaks the familiar corner habit: your best jobs raise Heat, and Heat sends Patrol cars that walk against your swipe. The tone is light and nobody is hurt: getting caught only knocks a job down a level.

Research status: prototype. Age fit not validated for adults 40+. Demand unknown. See README.md.

## Three adjectives

- **Brisk**: one swipe, one turn, no timer.
- **Legible**: every tile carries a name, a drawn shape and a tier number, and the Heat meter shows a number.
- **Harbour-warm**: navy night water, cream paper tiles and brass trim; a sunset of heat from sand to red.

## Type scale

Font: Godot default (Open Sans-family) for all text. No custom font files, so there is no licence or download to manage.

| Role | Size | Weight | Used for |
| --- | --- | --- | --- |
| Title | 30 px | regular | "Heat Run" |
| Overlay title | 22 px | regular | "How to play", "Run over" |
| Stat | 18 px | regular | Score, Heat number |
| Body / buttons | 16 to 17 px | regular | Subtitle, status, tiles, How-to text, buttons |

Nothing is smaller than 16 px at 100%. Buttons use 17 px.

Text size: 100%, 125% or 150%, chosen on the game screen and saved with the other settings. Every font size is the base size times the choice (`Catalog.px`). Above 100% the score, footer and text-size rows stack and the screen scrolls; the board keeps its 4 by 4 shape, and a tile name shrinks only when one of its words would break mid-word, never below 16 px.

Glyphs: the built-in font has no geometric symbols, so tile shapes are drawn (`scripts/glyph_shape.gd`): circle, square, up and down and side triangles, diamond, star, plus, sparkle. `tests/test_glyphs.gd` checks every displayable character against the built-in font.

## Colors (hex)

| Token | Hex | Use |
| --- | --- | --- |
| BG | #1D2A38 | Harbour night, screen background |
| PANEL | #263649 | Board frame, overlay cards |
| EDGE | #3A4F66 | Hairlines, button border, off heat pips |
| BUTTON | #34495F | Buttons |
| INK | #F5ECDB | Primary text on dark surfaces |
| MUTED | #C9D2DE | Secondary text |
| BRASS | #E8B95A | Title in overlays, special-tile trim, heat pips at low heat |
| TILE_INK | #141C26 | Text on crime tiles |
| EMPTY_FILL | #2A3B50 | Empty square |
| Tier 1 | #F2E8D5 | Petty Theft |
| Tier 2 | #EED9A8 | Smash & Grab |
| Tier 3 | #E8C36B | Joyride |
| Tier 4 | #F0A45A | Boost Car |
| Tier 5 | #E0854A | Jewel Job |
| Tier 6 | #D26A3E | Armored Van |
| Tier 7 | #E0604A | Vault Heist |
| Tier 8 | #F04E4E | Big Score |
| Patrol | #2F5D8A | Patrol car, brass trim |
| Getaway Car | #256A61 | Special, brass trim |
| Driver | #3F6A33 | Special, brass trim |
| Planner | #6B4C8C | Special, brass trim |
| Crew | #8A5A2B | Transient only, never rests on the board |

## Contrast

Measured with the WCAG 2.x relative-luminance formula from the hex values above. Requirement: 4.5:1 for text.

| Pair | Foreground | Background | Ratio | Result |
| --- | --- | --- | --- | --- |
| Cream ink on harbour background (title, status) | #F5ECDB | #1D2A38 | 12.43:1 | pass |
| Muted ink on harbour background (subtitle, best) | #C9D2DE | #1D2A38 | 9.55:1 | pass |
| Brass on harbour background (How-to title) | #E8B95A | #1D2A38 | 8.00:1 | pass |
| Cream ink on panel (score, heat, status) | #F5ECDB | #263649 | 10.49:1 | pass |
| Cream ink on button | #F5ECDB | #34495F | 7.91:1 | pass |
| Muted ink on button (disabled Undo) | #C9D2DE | #34495F | 6.08:1 | pass |
| Cream ink on empty square | #F5ECDB | #2A3B50 | 9.73:1 | pass |
| Dark ink on tier 1 | #141C26 | #F2E8D5 | 14.12:1 | pass |
| Dark ink on tier 2 | #141C26 | #EED9A8 | 12.36:1 | pass |
| Dark ink on tier 3 | #141C26 | #E8C36B | 10.17:1 | pass |
| Dark ink on tier 4 | #141C26 | #F0A45A | 8.30:1 | pass |
| Dark ink on tier 5 | #141C26 | #E0854A | 6.23:1 | pass |
| Dark ink on tier 6 | #141C26 | #D26A3E | 4.80:1 | pass |
| Dark ink on tier 7 | #141C26 | #E0604A | 4.85:1 | pass |
| Dark ink on tier 8 | #141C26 | #F04E4E | 4.82:1 | pass |
| Cream ink on Patrol | #F5ECDB | #2F5D8A | 5.86:1 | pass |
| Cream ink on Getaway Car | #F5ECDB | #256A61 | 5.40:1 | pass |
| Cream ink on Driver | #F5ECDB | #3F6A33 | 5.39:1 | pass |
| Cream ink on Planner | #F5ECDB | #6B4C8C | 5.89:1 | pass |
| Cream ink on Crew | #F5ECDB | #8A5A2B | 5.00:1 | pass |

The tier 6 to 8 fills sit close to 4.8:1. They pass, but only just; any future palette edit must re-run this table.

## Spacing

- Screen gutter 16 px on each side. Column separation 6 px.
- Board: 4 by 4 squares of 86 px with 6 px gaps, inside a 6 px frame. The board is 374 px wide so the screen never scrolls sideways at phone width, scrollbar included.
- Controls: arrow buttons 68 by 50 px (touch target above 48 px). Side buttons 50 px tall.
- Full-screen layout at 100% text needs 770 px of content (title, score row, board, status, controls, text size, footer). The tightest phone canvas (375 by 812) leaves 793 px after safe-area insets; `qa_capture.gd` checks this.

## Motion

- Slide: none. The board changes on the turn; this keeps the turn readable. (Each move has a short pop on tiles that changed.)
- Pop: changed tiles scale from 84% to 100% over 160 ms with a back-out ease.
- No-op swipe: board tints warm and fades back over 200 ms (sine ease-out).
- Every tween ends at its exact rest value (`tests/test_access.gd`).
- Reduce motion: switches off pop and tint. The Reduce-motion toggle sits on the footer row and persists.
- No looping animation, no screen shake, no particles.

## Sound and haptics

None. The prototype has no audio and no haptic calls. Players rely on the status line and the tile names.

## Puzzle feedback

- Every move writes one plain-language line in the status area: merges, busts, Crew sweeps, Getaway collisions, Heat gained or cooled, and Patrols rolling in.
- A swipe that cannot move anything says "Nothing can slide <direction>. Try another way." and does not spawn.
- Heat shows as a number ("Heat 3 of 5") with five pips. The pips are decorative; the number carries the meaning.
- Game over shows a card on a dimmed board, with Undo and New run.

## Icon brief

Original abstract mark, drawn by `tools/make_icon.py` with Pillow primitives only. A harbour-navy field (#1D2A38 fading to a deeper navy) carries a brass patrol beacon: a dome with a cream lamp core, sitting on a slate base, with two translucent amber sweep beams turning outward. Beneath it, a five-bar heat meter rises from Joyride gold through Boost Car and Jewel Job orange to Vault Heist red, with the fifth bar still cold in slate. The motif reads as heat rising while the patrol sweeps. No tile grid, no text, no characters, no police insignia, no weapons, no stock or AI imagery. `icon_bg.png` is the navy field alone; `icon_fg.png` is the beacon and meter on transparency, scaled to sit inside the Android adaptive-icon safe zone.

## Screenshots

Captured by `tools/qa_capture.gd` in a windowed run: 20 PNGs in `docs/screenshots/` (five phone and tablet sizes, portrait and landscape, at 100% and 150% text). Both contact sheets were reviewed by eye. The How-to and game-over cards were rendered once at 414 by 896 and checked by eye; they are not in the 20 shots. Not captured: a notched iPhone or Android device.

## Accessibility

- Text 16 px or larger at 100%; a Text size control (100%, 125%, 150%) with 48 px targets.
- Tiles use name, drawn shape and tier number. Color is never the only cue; Special tiles also carry a brass border, and the selected text size has a brass border.
- Every button has a screen-reader name. Each board cell is named by row, column and content, for example "Row 2, column 3: Joyride, tier 3" or "Row 1, column 1: empty" (`tests/test_access.gd`).
- Debug builds only: `QA_AUTOPLAY=<n>` drives n real touch swipes for simulator checks; it is inert otherwise.
- Swipe is never the only route: on-screen arrows (68 by 50 px) and keyboard arrows or WASD also work. Undo is unlimited; Restart asks first.
- No timer, no account, no ads, no network.
- Reduce motion toggle; the core game needs no motion to read.
- How-to panel explains each rule in plain words.
- Not tested with VoiceOver or TalkBack on a device.
