# Attention Span: design system v0.1 (paper and teal)

## 1. Positioning and emotional promise

A quiet merge puzzle about the difference between noise that rots and work that lasts. Playful satire of feed culture; it makes no claim to train attention, memory or health. The board never hurries the player: nothing moves unless they move.

**Audience:** adults aged 40+ (age band not validated; no playtest yet). Demand unmeasured.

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

**High-contrast palette (saved switch, "High contrast", default off).** Source of truth: `scripts/palette.gd`; `tests/test_palette.gd` recomputes every pair. Text is pure black (`#000000`) on every pale fill, 18.6:1 on `bg` and 7.55:1 on `focus_6`. The focus-7 fill darkens to `#1F5B53` so white text reaches 7.84:1; `focus_8` stays `#0F5E58` at 7.60:1. Secondary "muted" text is `#1F2933` (11.2:1 on `surface`). The kicker uses `accent_text` `#0B4F4A` (8.3:1 on `bg`, 7.15:1 on `surface`). Tile edges go to 2 px `#4A4336` (7.4:1 on `bg`). Pause outline is `#7A3E06`. Only colour changes; shapes, names and sizes are identical.

**State is never colour-only.** Tile identity uses a drawn shape + name + tier number. Shapes are drawn, not typed (`board_view.gd` `TierMark`): square, diamond, triangle, ring, two bars, book, three bars, sun; a cross for Doomscroll. No displayed character depends on the font (`tests/test_glyphs.gd`). Countdown uses drawn pips and the number. Focus uses a heavy outline and the word *paused*. Doomscroll is a grey block with the words "Doomscroll" and "dead block".

## 3. Typography scale

Godot default face (the fallback font, Open Sans). Every text line is at least 16 px at 100%.

**Text size control:** 100%, 125% or 150% (a 48 px selector, "Text size"). Every size above is multiplied by the chosen scale. Saved as `text_scale`; a save without it loads at 100%. Tiles keep their 90 px width so the board stays four columns wide. Tile lines are hand-split strings (no engine word wrap), and tile text stops growing at 22 px so "paused" fits with spare width; every other label scales in full. `tests/test_fit.gd` checks each line with 6 px spare. The mark beside "tier N" stays 16 px so "block" still fits.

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
- Board: 4 × 4 cells, 90 × 94 px each at 100% (height grows with text size), 4 px gap. The frame has 4 px inner padding on all sides, so no tile touches the frame edge; the grid is 372 px wide, the frame 380 px.
- Arrow row: four 88 px buttons (Left, Up, Down, Right) in one row. Action row: Undo, Restart, How to play. Settings row: Pace and Text size. Rows wrap (flow layout) instead of overflowing at 150%.
- Vertical budget at 100%: the whole column fits 375 × 812 and 414 × 896 with notch insets (`qa_capture.gd` audit). Page gutter 12 px sides, 8 px top and bottom.
- Touch targets: every button ≥ 48 px tall; arrow buttons ≥ 48 px in both axes.
- No horizontal scroll at 414 × 896. The column scrolls vertically on short screens.

## 5. Components

- **Noise tile:** pale fill, 1 px `edge`, name, drawn mark and tier, 6 pips and a count ("3 left").
- **Thread:** pale teal fill, "no countdown".
- **Focus tile:** deep teal fill, white text from tier 7, "focus: pauses neighbours".
- **Paused noise tile:** 4 px `aura` outline, count reads "3 left, paused".
- **Doomscroll:** grey fill, "Doom-scroll" (breaks at the hyphen when needed) and a drawn cross with "dead block".
- **Empty square:** `empty` fill, "empty".
- **Arrow buttons:** `surface_alt` fill, word labels (Left, Up, Down, Right), focus ring off so arrow keys reach the board.
- **Secondary buttons (Undo, Restart, How to play):** `surface_alt`, 1 px `edge`, 3 px amber focus ring.
- **Today's board:** a third choice in the Restart dialog ("Today's board", beside "New run"), and a button on the run-over panel under "New run". The board is seeded from the local calendar date, so it is the same for everyone on that date. It has no timer and no streak. The dialog keeps "New run" as its confirm button.
- **Switches row:** "Reduce motion" and "High contrast" share one wrapping row (48 px tall each). Splitting them into two rows pushed the 375 × 812 portrait layout past its safe height, so they stay together.
- **Primary button (New run):** `accent` fill, `accent_ink` text.
- **Status line notice:** one calm sentence in the status line. It shows when a saved file could not be read (see §8), and for Today's board. The next move, undo or new run clears it.
- **Dialogs:** Godot `ConfirmationDialog` for restart and pace change.

## 6. States

- **Idle:** the board at rest.
- **Changed cells:** cells that changed on the last move scale 1.07 → 1 over 160 ms.
- **No-op swipe:** status line says "That swipe changes nothing." The board does not change and nothing spawns.
- **Newly paused noise:** when a move creates a focus tile, the noise tiles it newly pauses pulse like changed cells, so the pause is seen happening. Already-paused tiles do not pulse again.
- **Unreadable save:** the game starts fresh and the status line says: "Saved progress could not be read, so this device starts fresh. Your best score was reset." A missing save is a first launch and shows nothing. The fresh save is written back at launch, so the notice does not repeat on the next launch.
- **Game over:** the run-over panel appears under the board; arrow buttons disable. Undo still works.
- **Focus present:** status line explains the pause.

## 7. Motion system

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| pulse | cell changed by a move, or noise newly paused by a focus tile | 160 ms | BACK out | `scale` 1.07 → 1 |

Only one motion. Reduce motion turns it off completely. No timers drive play; the countdown is in moves, not seconds.

## 8. Reduced motion

The switch is saved in `user://attention-span_v1.json` as `reduced_motion`. When on, no tween runs on the board and the state changes instantly. High contrast is saved as `high_contrast` (missing or non-boolean loads as off). Changing it rebuilds the screen at once.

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
4. Headless tests pass: `test_rules`, `test_progress`, `test_scene`, `test_safe_area`, `test_sim`, `test_greedy_sim`, `test_glyphs`, `test_touch`, `test_access`, `test_fit`, `test_palette`, `test_features`, `test_undo_fuzz`.
5. Layout holds at every size in `tools/qa_capture.gd` with `issues=0` (100% text); 150% text scrolls (allowed) with no horizontal overflow.
6. Still to do on real devices: touch swipe feel, Dynamic Island safe-area inset, 150% text.
