# Codeword Press — design system

> **Emotional promise:** the cracking-the-code rush — one confident letter, and suddenly the whole grid starts speaking.

## Why this game exists
Codeword (cipher crossword) fans 40+ play tiny newspaper grids or ad-heavy apps with fiddly keyboards. Our improvement: **a night-press look with huge numbered cells, a cipher key that always shows what you've decoded, and a big A–Z keyboard; every assignment ripples through the grid at once**. Hypothesis only.

## Fantasy & context
After hours at a letterpress print shop: charcoal slate, cream paper slips, copper type. You're the typesetter decoding tomorrow's puzzle. Distinct from Daily Fill-In (daytime newsprint) by being a **dark, warm theme**. Sessions 3–8 minutes.

## First 30 seconds
1. Opens on Press 01 with two given codes already showing letters. Coach: *"Every number is one letter. Tap a numbered square."*
2. All squares with that number glow copper. Coach: *"Choose a letter below — it fills every square with that number."*
3. Coach: *"The cipher key at the top tracks every code you've cracked."*

## Core loop & pacing
Select number → assign letter (ripple fill) → words emerge → word bank chips tick off when a whole bank word appears in the grid → solved. Filling an empty code moves the selection to the next open code (by number, wrapping); replacing or moving a letter keeps the selection. Action row: Undo / Clear / Hint / Check. Undo reselects the code it changed. Check counts wrong codes, doesn't name them. **Hint** (free, unlimited, not counted or saved) fixes the first wrong code if there is one, otherwise fills the empty code in the word closest to complete (`rules.gd hint()`); note: "Hint: code 7 is R." Hardware keyboard: A–Z fills the selected code, Backspace/Delete clears, Ctrl/Cmd+Z undoes; arrows and Tab step through codes only when no button holds focus (Godot focus navigation takes them otherwise), so the menu only promises letters and Backspace. Letters already used elsewhere are marked on the keyboard (dot + "used" in name) but still allowed (reassigning moves it — with a note).

## Retention (ethical)
Menu shows **Today · Press NN · printed/open** (`rules.gd daily_index(day)` = `(day×7+3) mod 16`, so consecutive days differ; repeats every 16 days) above the archive of 16 with "printed" marks. No timers, streaks or reminders.

## Visual system (dark theme by design)
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `SLATE` | `#1E242B` | full-bleed background + `Look.grain(#FFF, .03)` | |
| `SLATE_RAISED` | `#2A323B` | panels, keyboard tray | |
| `SLIP` | `#F3EBDD` | grid cells (cream paper slips) | INK on SLIP 13:1 |
| `INK` | `#1E242B` | letters on cells | |
| `COPPER` | `#D08A4E` | selected code wash, primary key | INK on COPPER 6.4:1 |
| `COPPER_SOFT` | `#F0C9A2` | same-number cells highlight | |
| `CREAM_TEXT` | `#EDE4D3` | text on SLATE | 13.6:1 |
| `DIM_TEXT` | `#AEB6BF` | secondary text on SLATE | 7.6:1 |
| `GIVEN` | `#6B5B4A` | given letters (with "given" in name) | 5.6:1 on SLIP |

**Type:** Literata (`games/dust-and-gold/fonts/Literata-Variable.ttf`) 700 for cell letters and title; Atkinson Hyperlegible (`games/karma-ripples/fonts/`) for code numbers (bold, 16 px, top-left of cell — hyperlegible digits matter here) and all UI.

**Layout:** title row "Codeword Press" + Menu; **cipher key** — a 2×13 strip of tiny slots 1–26 showing decoded letters (≥32 px wide each, scrolls horizontally only inside itself is NOT allowed → wrap to 2 rows of 13 at ≥ 26 px font 16); **grid** — cream slips on slate with 3 px gaps, cells sized to width (≥46 px), number top-left, letter centered 60% of cell; **word bank** (beginner assist) — small cream chips with strike when found; **keyboard** — QWERTY 3 rows, keys ≥ 44×52 (use 10/9/7 layout with Clear + Undo on row 3), copper primary state for the selected code's current letter.

**Iconography:** numbered slip cells, copper type. App icon: three cream slips on slate reading "C O D" with tiny numbers, copper highlight on one.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Select code | all cells with that number `pulse` copper in reading order (20 ms stagger) | tap |
| Assign letter | letter `pop` ripples across every matching cell (30 ms stagger) | place |
| Word completed (bank word appears) | its cells `sweep` copper; chip strikes | chime |
| Reassign conflict | old cells `shake`, note "R moved from 7 to 12" | error |
| Solved | grid sweep → copper **PRINTED** stamp, `celebrate` copper/cream, summary + **Next press** | solve |

## Audio
Soft piano set (generated).

## Accessibility
Numbers in hyperlegible bold 16 px; letters 24+ px; cell names "Code 7, letter R, 3 of 5 in row 2". High contrast works on dark (Display handles). Keyboard keys 52 px tall.

## Key events (E2, definitions only — nothing is recorded or sent)
| Event | Where in code |
|---|---|
| First launch | `_load()` with an empty save → coach step 0 |
| Press start | `level(i)` / `_open_press()` |
| Code assigned | `put(c)` (also via keyboard and Hint) |
| Hint | `hint()` |
| Press printed (solve) | `put()` completion branch → `_celebrate()` |
| Press quit / switch | `level(i)` from the menu while unsolved |
| Daily press opened | menu `TodayButton` → `level(today_index())` |

## Copy voice
Quiet craftsman. "Code 7 is now R." "That letter was on 12 — it's moved to 7."

## QA modes
`mid`, `win`, `menu`.

## Not doing
Timers, ads, hint economy.

## Open validation
Dark theme preference among adults 40+ unknown — test against a light variant if players report glare/eye strain.
