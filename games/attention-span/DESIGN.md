# Attention Span: design system v0.1 (paper and teal)

## 1. Positioning and emotional promise

A quiet merge puzzle about the difference between noise that rots and work that lasts. Playful satire of feed culture; it makes no claim to train attention, memory or health. The board never hurries the player: nothing moves unless they move.

**Three adjectives:** calm · legible · slightly wry.

**Signature interaction:** a swipe that slides every tile at once, then the countdowns on noise tiles tick down together. A focus tile visibly "pauses" its neighbours with a heavy amber outline and the word *paused*.

## 2. Colour tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#F4F1E9` | Page background |
| `surface` | `#E6E0D2` | Board frame, how-to panel |
| `surface_alt` | `#D8D1C0` | Secondary buttons, game-over panel |
| `ink` | `#1F2933` | Body text, tile text on pale fills |
| `ink_muted` | `#4B5563` | Captions and empty-square text |
| `accent` | `#0F5E58` | Primary button, kicker line, focus tiles |
| `accent_ink` | `#FFFFFF` | Text on `accent` |
| `empty` | `#ECE7DB` | Empty square |
| `noise_1` | `#FBF1D2` | Clip |
| `noise_2` | `#F7DCC4` | Meme |
| `noise_3` | `#F1C7C0` | Hot Take |
| `thread` | `#DCEBE6` | Thread (tier 4, no countdown) |
| `focus_5` | `#9FD3C6` | Essay |
| `focus_6` | `#5FA89A` | Book |
| `focus_7` | `#2A7568` | Long Read |
| `focus_8` | `#0F5E58` | Deep Focus |
| `doom` | `#BDB6A8` | Doomscroll fill |
| `doom_ink` | `#2F2A24` | Doomscroll text |
| `aura` | `#9A4A07` | Outline on tiles paused by a focus tile (non-text) |
| `aura_ink` | `#7A3E06` | "paused" text on noise tiles |
| `edge` | `#8A8170` | Hairline borders |

**WCAG contrast (computed by `tools/contrast.py`):**

| Pair | Ratio | Requirement |
| --- | --- | --- |
| `ink` on `bg` | 13.07 : 1 | ≥ 4.5 pass |
| `ink` on `surface` | 11.21 : 1 | ≥ 4.5 pass |
| `ink_muted` on `surface` | 5.74 : 1 | ≥ 4.5 pass |
| `ink` on `noise_1` / `noise_2` / `noise_3` | 13.08 / 11.23 / 9.61 | ≥ 4.5 pass |
| `aura_ink` on `noise_1` / `noise_2` / `noise_3` | 7.39 / 6.35 / 5.43 | ≥ 4.5 pass |
| `ink` on `thread` | 11.99 : 1 | ≥ 4.5 pass |
| `ink` on `focus_5` | 8.86 : 1 | ≥ 4.5 pass |
| `ink` on `focus_6` | 5.31 : 1 | ≥ 4.5 pass |
| `accent_ink` on `focus_7` | 5.46 : 1 | ≥ 4.5 pass |
| `accent_ink` on `focus_8` / primary button | 7.60 : 1 | ≥ 4.5 pass |
| `doom_ink` on `doom` | 7.05 : 1 | ≥ 4.5 pass |
| `ink` on `empty` | 11.96 : 1 | ≥ 4.5 pass |
| `accent` on `bg` (kicker) | 6.74 : 1 | ≥ 4.5 pass |
| `aura` on `surface` (outline) | 4.75 : 1 | ≥ 3 : 1 non-text pass |

**State is never colour-only.** Tile identity uses name + glyph + tier (`■ ◆ ▲ ∞ ¶ § ≡ ☀`, `×` for Doomscroll). Countdown uses drawn pips and the number. Focus uses a heavy outline and the word *paused*. Doomscroll is a grey block with the words "Doomscroll" and "dead block".

## 3. Typography scale

Godot default face. Every text line is at least 16 px.

| Role | Size | Notes |
| --- | --- | --- |
| Title | 28 px | Two lines allowed |
| Kicker | 16 px | Caps, accent colour |
| Body and status | 16 px | Autowrap |
| Tile name, tier line, counts | 16 px | Tile is 94 × 112 px; longest unbreakable word "Doomscroll" is 88 px |
| Button label | 17 px | Min 54 px tall |
| Arrow glyph | 24 px | 72 × 56 px button |

## 4. Spacing and layout

- Base unit 4 px. Page gutter 12 px sides, 20 px top, 24 px bottom.
- Board: 4 × 4 cells, 94 × 112 px each, 4 px gap. Frame has no padding; the grid is 388 px wide on a 390 px column.
- Arrow pad: 72 × 56 px buttons, 6 px gap, centred.
- Touch targets: every button ≥ 48 px tall; arrow buttons ≥ 48 px in both axes.
- No horizontal scroll at 414 × 896. The column scrolls vertically on short screens.

## 5. Components

- **Noise tile:** pale fill, 1 px `edge`, name, glyph and tier, 6 pips and a count ("3 left").
- **Thread:** pale teal fill, "no countdown".
- **Focus tile:** deep teal fill, white text from tier 7, "focus: pauses neighbours".
- **Paused noise tile:** 4 px `aura` outline, count reads "… paused".
- **Doomscroll:** grey fill, "Doomscroll" and "× dead block".
- **Empty square:** `empty` fill, "empty".
- **Arrow buttons:** `surface_alt` fill, `ink` glyphs, focus ring off so arrow keys reach the board.
- **Secondary buttons (Undo, Restart, How to play):** `surface_alt`, 1 px `edge`, 3 px amber focus ring.
- **Primary button (New run):** `accent` fill, `accent_ink` text.
- **Dialogs:** Godot `ConfirmationDialog` for restart and pace change.

## 6. States

- **Idle:** the board at rest.
- **Changed cells:** cells that changed on the last move scale 1.07 → 1 over 160 ms.
- **No-op swipe:** status line says "That swipe changes nothing." The board does not change and nothing spawns.
- **Game over:** the run-over panel appears under the board; arrow buttons disable. Undo still works.
- **Focus present:** status line explains the pause.

## 7. Motion system

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| pulse | cell changed by a move | 160 ms | BACK out | `scale` 1.07 → 1 |

Only one motion. Reduce motion turns it off completely. No timers drive play; the countdown is in moves, not seconds.

## 8. Reduced motion

The switch is saved in `user://attention-span_v1.json` as `reduced_motion`. When on, no tween runs on the board and the state changes instantly.

## 9. Sound, haptics, icon and screenshots

- **Sound:** none. **Haptics:** none.
- **Icon brief:** deep teal ground; a cream live tile inside a pale teal focus ring; two grey dead blocks with crosses at either side; two amber pips on the tile. Original geometry from `tools/make_icon.py`. No feed logos, no platform marks.
- **Screenshots:** none committed. A windowed capture at 414 × 896 was checked during build for layout (stats row, board fit, tile labels).

## 10. Accessibility checklist

- Every tile has an accessibility name with its name, tier and paused state.
- Arrow buttons are named "Swipe up/down/left/right".
- Text ≥ 16 px; contrast figures in section 2.
- Swipe, arrow buttons, arrow keys and WASD all work. Swipe is never the only route.
- Undo is unlimited; Restart asks first; no timer.
- Visible "How to play" explains the rule in plain words.

## 11. QA checklist

1. A swipe that changes the board moves tiles, decrements only eligible countdowns, rots zeros to Doomscroll and spawns one tile.
2. A swipe that changes nothing leaves the state identical.
3. Focus tiles pause the neighbours and clear Doomscroll beside them on creation.
4. Headless tests pass: `test_rules`, `test_progress`, `test_scene`, `test_safe_area`, `test_sim`.
5. Layout holds at 414 × 896 with no clipped tile names and no horizontal scroll.
6. Still to do on real devices: touch swipe feel, Dynamic Island safe-area inset, 150% text.
