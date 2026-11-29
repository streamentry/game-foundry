# DESIGN.md: Heat Run

## Positioning

A turn-based caper merge puzzle set in the fictional harbour town of Port Saltmere. Every swipe is a turn; nothing moves until the player moves. The rule that breaks the familiar corner habit: your best jobs raise Heat, and Heat sends Patrol cars that walk against your swipe. The tone is light and nobody is hurt: getting caught only knocks a job down a level.

Research status: prototype. Age fit not validated for adults 40+. Demand unknown. See README.md.

## Three adjectives

- **Brisk**: one swipe, one turn, no timer.
- **Legible**: every tile carries a name, a glyph and a tier number, and the Heat meter shows a number.
- **Harbour-warm**: navy night water, cream paper tiles and brass trim; a sunset of heat from sand to red.

## Type scale

Font: Godot default (Open Sans-family) for all text. No custom font files, so there is no licence or download to manage.

| Role | Size | Weight | Used for |
| --- | --- | --- | --- |
| Title | 30 px | regular | "Heat Run" |
| Overlay title | 22 px | regular | "How to play", "Run over" |
| Stat | 18 px | regular | Score, Heat number |
| Body / buttons | 16 to 17 px | regular | Subtitle, status, tiles, How-to text, buttons |

Nothing is smaller than 16 px. Buttons use 17 px.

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
| Tier 1 | #F2E8D5 | Pickpocket |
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
- Board: 4 by 4 squares of 88 px with 6 px gaps, inside a 6 px frame.
- Controls: arrow buttons 68 by 50 px (touch target above 48 px). Side buttons 50 px tall.
- Full-screen layout fits 783 px of content at phone width, under the 896 px canvas minus the iPhone safe-area insets.

## Motion

- Slide: none. The board changes on the turn; this keeps the turn readable. (Each move has a short pop on tiles that changed.)
- Pop: changed tiles scale from 84% to 100% over 160 ms with a back-out ease.
- No-op swipe: board tints warm for 200 ms.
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

Original abstract mark, drawn by `tools/make_icon.py` with Pillow. Harbour-navy field with a subtle vertical gradient. Four rounded job tiles in a 2 by 2 grid (cream, brass, rust, teal), each with a navy inner square. A rust arc and a brass arc frame the grid to suggest heat and the patrol siren. No text, no characters, no stock or AI imagery. `icon_bg.png` is the navy field alone; `icon_fg.png` is the four tiles on transparency for Android adaptive icons.

## Screenshots

Not captured. This environment runs headless and has no GPU or display to render frames, so no screenshots exist yet. Capture set required before any review: compact iPhone, large iPhone, Android phone, plus How-to and game-over overlays. Tests verify layout arithmetic, not appearance.

## Accessibility

- Text 16 px or larger. Contrast table above.
- Tiles use name, glyph and tier number. Color is never the only cue; Special tiles also carry a brass border.
- Swipe is never the only route: on-screen arrows (68 by 50 px) and keyboard arrows or WASD also work. Undo is unlimited; Restart asks first.
- No timer, no account, no ads, no network.
- Reduce motion toggle; the core game needs no motion to read.
- How-to panel explains each rule in plain words.
- Button accessibility names are set for screen readers. Not tested with VoiceOver or TalkBack.
