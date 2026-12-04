# Made by Hand: design system v0.1 (pencil and paper)

## Positioning

A turn-based merge puzzle for adults who like a familiar swipe-to-merge loop, with one new rule to read: some tiles are fakes. The working audience is adults 40+; no age band has been chosen. You merge by ability to notice, not by swiping fast. Nothing claims to train memory or health. The product idea is a hypothesis; age fit is not validated.

**Three adjectives:** tactile · candid · unhurried.

**Signature interaction:** every tile shows a tell (a tilted glyph and stroke marks) only if it is a Slop. A tap-free swipe still lets you spot it before you commit. The board never animates a slide; each changed tile pops once, and nothing hurries the player.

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

## High contrast (setting on, measured by tests/test_high_contrast.gd)

| Pair | Ratio | Requirement |
| --- | --- | --- |
| ink on paper | 14.15 : 1 | ≥ 7 : 1 pass |
| ink on tray | 12.36 : 1 | ≥ 7 : 1 pass |
| ink on card | 15.80 : 1 | ≥ 7 : 1 pass |
| ink on accent | 9.58 : 1 | ≥ 7 : 1 pass |
| ink on real fill #FFFDF7 (tier 1) | 15.80 : 1 | ≥ 7 : 1 pass |
| ink on real fill #FFF4D2 (tier 2) | 14.63 : 1 | ≥ 7 : 1 pass |
| ink on real fill #FFEAAE (tier 3) | 13.49 : 1 | ≥ 7 : 1 pass |
| ink on real fill #FFDD85 (tier 4) | 12.19 : 1 | ≥ 7 : 1 pass |
| ink on real fill #F9CC66 (tier 5) | 10.60 : 1 | ≥ 7 : 1 pass |
| ink on real fill #F0B94A (tier 6) | 8.99 : 1 | ≥ 7 : 1 pass |
| ink on real fill #E2A032 (tier 7) | 7.12 : 1 | ≥ 7 : 1 pass |
| ink on slop subtle | 14.75 : 1 | ≥ 7 : 1 pass |
| ink on slop clear | 13.59 : 1 | ≥ 7 : 1 pass |
| ink on bait | 12.26 : 1 | ≥ 7 : 1 pass |
| ink on bloat | 12.11 : 1 | ≥ 7 : 1 pass |
| badge `#FFFDF7` on ink | 15.80 : 1 | ≥ 7 : 1 pass |

## Type scale

Godot's default font, one family. Sizes at 100%: title 28 px, score row 18 px, body, status and buttons 17 px, labels, forecast and tile text 16 px, tile glyph 34 px. **No text is below 16 px at 100%.** Text size 125% and 150% scale every size (`Ui.scaled`). A long tile name shrinks only when it must, to 12 px at the smallest. Buttons and dropdowns are 52 px tall.

Glyphs are ASCII only, or drawn shapes. `tests/test_glyphs.gd` checks every displayed character against the built-in font, so no system font fallback is needed.

## Spacing

Base 4 px. Page gutter 12 px left and right, 8 px top, 12 px bottom. Column rhythm 6 px. Tiles are 88 px squares with 2 px gaps: the 4×4 board is 358 px wide. The arrow row is four 52 px buttons. Settings rows are 52 px tall. The board, forecast and gallery lines sit 2 px apart. At 375×812 portrait and 100% text the content column is 767 px and the page with gutters 787 px (headless, `tests/test_gallery.gd`). With notch insets the windowed audit (`tools/qa_capture.gd`) reports `QA_LAYOUT_DONE shots=20 issues=0`, so 375×812 and 414×896 portrait fit without scrolling at 100% text.

## Components

- **Tile:** 12 px corner radius, 2 px `edge` outline, tier label top-left ("T3"), glyph centred, name bottom-centre at 16 px. A long name wraps at a hyphen (tier 7 shows as "Master-piece"). Bait and Bloat use the names `BAIT` and `BLOAT` and the glyphs `!` and `%`.
- **Slop tell (Subtle):** glyph tilted about 3° and offset 1 px, one extra stroke at the glyph's right side, slightly shifted fill.
- **Slop tell (Clear):** tilt about 7°, offset 2 px, three strokes, stronger fill shift.
- **Slop tell (Labeled):** Subtle cues plus a dark `AI?` pill at top-right.
- **Buttons:** `card` fill, 2 px `edge`, hover lightens 6 %, pressed darkens 8 %. Primary is `accent` fill.
- **Arrow row:** four buttons labelled Left, Up, Down and Right, named "Move left" and so on for screen readers. Dropdowns and the Reduce motion switch use the same ink and button style.

## States

- **Idle:** the board at rest.
- **Changed tile:** scale pulse 0.92 → 1 over 160 ms, skipped under reduce motion.
- **New tier on this board:** the merged tile shows an inset 3 px ink frame until the next move, and the status line starts "First <name> on this board." A spawned Zine with no merge also gets the frame.
- **No-op swipe or arrow:** the tray dims for 140 ms, skipped under reduce motion, and the status line says nothing moved.
- **Game over:** the panel shows "No tile can move" with final and best score, and a New board button.
- **Focus:** a 3 px `focus` ring on every control.

## Motion

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| pulse | changed tile | 160 ms | back out | `scale` 0.92 → 1 |
| merge pulse | merged tile | 240 ms | back out | scale 0.86 → 1 |
| bump | no-op move | 140 ms | sine out | `modulate` to 0.9 grey and back |

No slide tween ships in this prototype: tiles update in place. Reduce motion disables both effects. The setting persists in the save file.

## Sound and haptics

None. No audio asset ships. A future haptic must be a single short tap on a merge, and it must respect the system haptics setting.

## Puzzle feedback

- Merge: the status line names the result and its points.
- Bait: the status line says it appeared and never moves or merges (−20 points).
- Bloat formed or ejected: the status line says so with points.
- Fake spotted: nothing is said. The player only sees the tell by looking.
- Forecast: the "Next Slop tile after N more changing moves" line updates after every move.
- Gallery: one line under the forecast names how many of the seven tiers you have ever made on this device and the next one to make. A new entry replaces the "First … on this board" line in the status.
- First Slop lesson: the first time a Slop arrives on this device, the status line names its row and column and the tells to look for. Shown once (`slop_taught` in the save).

## Event list

Every status line the player can see, the trigger, and its source. The status shows one line at a time. Priority for a changing move: lesson, then gallery entry, then first tier on this board, with the event line last; the unsaved suffix is added to any of them.

| Status line | Trigger | Source |
| --- | --- | --- |
| "Spot the fake before you merge it. Swipe the board or tap an arrow to begin." | Start, before the first move | `main.gd` COPY `start` |
| "Moved. No merge this time." | A changing move with no merge, bait or bloat | COPY `moved` |
| "Merged into the next tier (+N points)." | A merge, with its points | COPY `merge` |
| "Engagement Bait appeared. It never moves or merges (-20 points)." | A Slop meets a real tile of the same tier | COPY `bait` |
| "A Bloat slid off the edge (+30 points)." | A Bloat leaves the board at the edge you swipe toward | COPY `eject` |
| "Two Slop tiles became a Bloat. It slides but never merges." | Two Slop tiles meet | COPY `bloat` |
| "Nothing moved that way. Try another direction." | A swipe or arrow that changes nothing | COPY `no_change` |
| "Undid one move. The spawn is undone too." | Undo | COPY `undo` |
| "New board. Every third changing move brings a Slop tile." | Start a new board (restart confirmed, or New board) | COPY `new_board` |
| "No tile can move. Start a new board to keep playing." | A swipe or arrow after game over | COPY `over_blocked` |
| "No tile can move. Final score N, best N." | Game over, shown in the game-over panel (not the status line) | COPY `over` |
| "Try <Direction>: a Bloat slides off the edge for 30 points." | Hint, when a Bloat leaves the edge | `hints.gd` `reason` |
| "Try <Direction>: real tiles merge and no Bait is made." | Hint, merge without Bait | `hints.gd` `reason` |
| "Try <Direction>: two Slop tiles become a Bloat, which you can slide off later." | Hint, Bloat formed | `hints.gd` `reason` |
| "Try <Direction>: it avoids making Bait." | Hint, another direction would make Bait | `hints.gd` `reason` |
| "Try <Direction>: it keeps the most empty squares." | Hint, default reason | `hints.gd` `reason` |
| "No direction can move. Start a new board to keep playing." | Hint on a finished board | COPY `no_hint` |
| "First <Tier name> on this board." (prefix) | A tier appears on the board for the first time | `moments.gd` `first_line` |
| "New in your gallery: <Tier name>." (prefix) | The device's gallery tier rises | `gallery.gd` `new_entry_line` |
| "A Slop just arrived at row R, column C. Look for its tilted glyph and the extra stroke beside it. Merging it into a real tile makes Bait." | The first Slop arrival on this device only | `lesson.gd` `message` |
| " Progress could not be saved on this device." (suffix) | The save file could not be written | COPY `unsaved` |

The forecast line ("Next Slop tile after N more changing moves") and the gallery line ("Gallery: N of 7 made. Next to make: <Tier name>.") sit under the board, not in the status line.

## Icon brief

A hand-drawn yellow pencil crossing out a tile with a fake tier-glyph inside, on warm paper. Original art drawn by `tools/make_icon.py`. No trade dress, no letters, no stock imagery. Android foreground sits inside the central 66 %. The iOS icon is a full square; iOS applies the mask.

## Screenshots

Layout captures: `docs/screenshots/` (20 PNGs from `tools/qa_capture.gd`, portrait and landscape at 100% and 150% on phone and tablet widths). Not yet captured: a real iPhone or simulator frame, the game-over panel, and the Clear and Labeled tells side by side. Capture those on a real device before any store work.

## Accessibility

- Text is 16 px or larger at 100%, and Text size goes to 125% and 150%. Tiles use tier number, name and glyph, never colour alone.
- Every arrow, the tell selector, reduce motion and the help toggle have accessibility names. Tiles expose a label of name, tier number, and "Engagement bait" or "Bloat" when relevant.
- **Known limitation:** a Slop's tells are visual only. Its screen-reader name matches a real tile's, so a screen-reader user cannot find the fake. Only the Labeled setting adds ", marked AI?" to the name. The fake is not findable by sound or touch. See README for the strongest criticism.
- Keyboard: arrow keys and WASD move; Tab reaches the buttons.
- Touch targets: arrow buttons, dropdowns and buttons 52 px tall, the Reduce motion switch 52 px tall. Tiles are not targets; a swipe starts on the board.
- No timer. Undo is unlimited. Restart asks first.
- Contrast is checked for every text pairing above.
- **High contrast (Settings, Row B):** every control and tile outline becomes solid ink, 3 px wide, instead of the 2 px edge; muted caption text becomes ink; Slop stroke marks go 3 px. Every pair in the high contrast table reaches 7 : 1. The switch is 52 px tall and saves with the other settings.
