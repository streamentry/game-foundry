# Made by Hand: design system v0.1 (pencil and paper)

## Positioning

A turn-based merge puzzle for adults who like a familiar swipe-to-merge loop, with one new rule to read: some tiles are fakes. You merge by ability to notice, not by swiping fast. Nothing claims to train memory or health. The product idea is a hypothesis; age fit is not validated.

**Three adjectives:** tactile · candid · unhurried.

**Signature interaction:** every tile shows a tell (a tilted name and stroke marks) only if it is a Slop. A tap-free swipe still lets you spot it before you commit. The board never animates a slide; each changed tile pops once, and nothing hurries the player.

## Colour tokens

| Token | Hex | Use |
| --- | --- | --- |
| `paper` | `#F5F0E6` | Page background |
| `tray` | `#E9E1D0` | Board tray, disabled buttons |
| `card` | `#FFFDF7` | Buttons, help and game-over panels, real tile tier 1 |
| `ink` | `#23211D` | All text, glyphs, outlines of emphasis |
| `ink_muted` | `#4F473D` | Captions, kicker, slop explanation |
| `edge` | `#6B5E4F` | Button and tile outlines |
| `accent` | `#F2C14E` | Primary button (New board) |
| `focus` | `#1F5FAD` | Keyboard focus ring (3 px) |
| `alert` | `#9B2C2C` | Reserved for error text (never color-only) |
| `good` | `#2F6B3B` | Reserved for positive text, always with words |
| Real tiers 1–7 | `#FFFDF7` `#FFF4D2` `#FFEAAE` `#FFDD85` `#F9CC66` `#F0B94A` `#E2A032` | Warming fill by tier; the tier number and name carry meaning |
| `slop` subtle | `#F3F7E8` | Slop fill at Subtle and Labeled (hue shifted toward green) |
| `slop` clear | `#E4F1CC` | Slop fill at Clear |
| `bait` | `#E7E0D5` | Engagement Bait fill |
| `bloat` | `#E2DDEF` | Bloat fill |
| `slot` | `#DDD3BF` | Empty cell |

## Contrast (computed WCAG 2.x ratios)

| Pair | Ratio | Requirement |
| --- | --- | --- |
| `ink` on `paper` | 14.15 : 1 | ≥ 4.5 pass |
| `ink` on `tray` | 12.36 : 1 | ≥ 4.5 pass |
| `ink` on `card` | 15.80 : 1 | ≥ 4.5 pass |
| `ink_muted` on `tray` | 7.02 : 1 | ≥ 4.5 pass |
| `ink` on `accent` | 9.58 : 1 | ≥ 4.5 pass |
| `ink` on tier 7 fill | 7.12 : 1 | ≥ 4.5 pass |
| `ink` on slop subtle | 14.75 : 1 | ≥ 4.5 pass |
| `ink` on slop clear | 13.59 : 1 | ≥ 4.5 pass |
| `ink` on bait | 12.26 : 1 | ≥ 4.5 pass |
| `ink` on bloat | 12.11 : 1 | ≥ 4.5 pass |
| `alert` on `tray` | 5.79 : 1 | ≥ 4.5 pass |
| `good` on `tray` | 4.91 : 1 | ≥ 4.5 pass |
| `focus` on `tray` | 4.89 : 1 | ≥ 3 : 1 non-text pass |

## Type scale

Godot's default font, one family. Sizes: kicker 16 px (caps), title 28 px, score row 18 px, body and status 17 px, labels and tile text 16 px, arrow glyphs 26 px, tile glyph 34 px. **No text is below 16 px.** Buttons are at least 52 px tall.

## Spacing

Base 4 px. Page gutter 12 px left and right, 16 px top, 28 px bottom. Column rhythm 12 px. Tiles are 96 px squares with 2 px gaps: the 4×4 board is exactly 390 px wide on a 414 px screen. Arrow pad: 96 × 56 px keys, 6 px gaps. Settings rows are 48 to 52 px tall.

## Components

- **Tile:** 12 px corner radius, 2 px `edge` outline, tier label top-left ("T3"), glyph centred, name bottom-centre at 16 px. Bait and Bloat use the names `BAIT` and `BLOAT` and the glyphs `!` and `%`.
- **Slop tell (Subtle):** glyph tilted about 3° and offset 1 px, one extra stroke at the glyph's right side, slightly shifted fill.
- **Slop tell (Clear):** tilt about 7°, offset 2 px, three strokes, stronger fill shift.
- **Slop tell (Labeled):** Subtle cues plus a dark `AI?` pill at top-right.
- **Buttons:** `card` fill, 2 px `edge`, hover lightens 6 %, pressed darkens 8 %. Primary is `accent` fill.
- **Arrow pad:** four keys at 96 × 56 px, labelled with arrow glyphs and named "Move left" and so on for screen readers.

## States

- **Idle:** the board at rest.
- **Changed tile:** scale pulse 0.92 → 1 over 160 ms, skipped under reduce motion.
- **No-op swipe or arrow:** the tray dims for 140 ms, skipped under reduce motion, and the status line says nothing moved.
- **Game over:** the panel shows "No tile can move" with final and best score, and a New board button.
- **Focus:** a 3 px `focus` ring on every control.

## Motion

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| pulse | changed tile | 160 ms | back out | `scale` 0.92 → 1 |
| bump | no-op move | 140 ms | linear | `modulate` to 0.9 grey and back |

No slide tween ships in this prototype: tiles update in place. Reduce motion disables both effects. The setting persists in the save file.

## Sound and haptics

None. No audio asset ships. A future haptic must be a single short tap on a merge, and it must respect the system haptics setting.

## Puzzle feedback

- Merge: the status line names the result and its points.
- Bait: the status line says it appeared and never moves or merges (−20 points).
- Bloat formed or ejected: the status line says so with points.
- Fake spotted: nothing is said. The player only sees the tell by looking.
- Forecast: the "Next Slop tile after N more changing moves" line updates after every move.

## Icon brief

A hand-drawn yellow pencil crossing out a tile with a fake tier-glyph inside, on warm paper. Original art drawn by `tools/make_icon.py`. No trade dress, no letters, no stock imagery. Android foreground sits inside the central 66 %. The iOS icon is a full square; iOS applies the mask.

## Screenshots

Not captured. The intended set: the opening board; one legal merge with the status line; a Slop tile at Subtle and at Clear (the same board, side by side); a Bait and a Bloat; the game-over panel. Capture on a real iPhone before any store work.

## Accessibility

- Text is 16 px or larger; tiles use tier number, name and glyph, never colour alone.
- Every arrow, the tell selector, reduce motion and the help toggle have accessibility names. Tiles expose a label of name, tier number, and "Engagement bait" or "Bloat" when relevant.
- **Open problem:** a Slop's tells are visual only. The label gives a screen-reader user the same mimic name and tier as a real tile, so the fake cannot be found without sight. See README for the strongest criticism.
- Keyboard: arrow keys and WASD move; Tab reaches the buttons.
- Touch targets: arrows 96 × 56 px, buttons 52 px, switches 48 px.
- No timer. Undo is unlimited. Restart asks first.
- Contrast is checked for every text pairing above.
