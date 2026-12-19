# DESIGN.md: Twin Frames

## Positioning

A calm, precise puzzle for a player who likes a familiar swipe-to-merge loop and wants one new rule to think about. Two photographic frames of light: swipe to move both, tap a matching coordinate to expose a stronger image. Offline, no timer, no account, no ads, no analytics. Update 2026-12-19: the game now also sends first-party usage telemetry (app opens, sessions, active days and a few coarse events) to our own server; it is on by default and can be turned off in Settings.

Audience: adults aged 40 and older (age band not yet measured; no 40+ player has tested it).

Promise: the rule fits in one sentence, and every tap is a decision.

## Three adjectives

Quiet. Exact. Legible.

## Type scale

System default font (Godot default). Minimum body size 16 px at 100%. Text size can be set to 125% or 150%; every size scales from its base, so 100% is the floor.

| Role | Size | Weight |
| --- | --- | --- |
| Title | 28 px | regular |
| Section heading (How to play, game over) | 24 px | regular |
| Score line | 18 px | regular |
| Button label | 17 px | regular |
| Body, tile label, status, frame label | 16 px | regular |

## Colors (hex)

| Token | Hex | Use |
| --- | --- | --- |
| BG | #12101C | page background |
| PANEL | #1E1B33 | frame and card surface |
| PANEL_EDGE | #3B3760 | neutral borders |
| SLOT | #151226 | empty square |
| BUTTON | #2A2648 | secondary buttons |
| INK | #F3EFE4 | primary text |
| INK_MUTED | #C9C3DC | status text |
| DARK_INK | #12101C | text on light fills and amber button |
| FRAME_A | #7FD6FF | frame A edge and label (cool light) |
| FRAME_B | #FFC45C | frame B edge and label (warm light) |
| LINK | #FF8FB1 | linked-pair ring |
| FOCUS | #FFFFFF | keyboard focus ring |
| Tier 1 fill | #3A4A78 | Pinhole |
| Tier 2 fill | #3D5A8C | Glint |
| Tier 3 fill | #7FA0D6 | Flare |
| Tier 4 fill | #B9D3F0 | Halo |
| Tier 5 fill | #F2D98C | Prism |
| Tier 6 fill | #9FE3C4 | Aurora |
| Tier 7 fill | #C8B4F0 | Eclipse |
| Tier 8 fill | #FFF6D6 | Supernova |

The palette is original and was chosen for the frame metaphor, not sampled from another game.

## Contrast

WCAG ratios, computed from the hex values above.

| Pair | Ratio | Requirement | Result |
| --- | --- | --- | --- |
| INK on BG | 16.37 | 4.5 text | pass |
| INK_MUTED on BG | 11.04 | 4.5 text | pass |
| INK on PANEL | 14.51 | 4.5 text | pass |
| INK_MUTED on PANEL | 9.78 | 4.5 text | pass |
| FRAME_A on PANEL | 10.29 | 4.5 text | pass |
| FRAME_B on PANEL | 10.56 | 4.5 text | pass |
| INK on BUTTON | 12.44 | 4.5 text | pass |
| DARK_INK on FRAME_B button | 11.91 | 4.5 text | pass |
| INK on SLOT | 15.94 | 4.5 text | pass |
| Tier 1 INK on fill | 7.52 | 4.5 text | pass |
| Tier 2 INK on fill | 6.01 | 4.5 text | pass |
| Tier 3 DARK_INK on fill | 7.08 | 4.5 text | pass |
| Tier 4 DARK_INK on fill | 12.21 | 4.5 text | pass |
| Tier 5 DARK_INK on fill | 13.50 | 4.5 text | pass |
| Tier 6 DARK_INK on fill | 12.77 | 4.5 text | pass |
| Tier 7 DARK_INK on fill | 10.07 | 4.5 text | pass |
| Tier 8 DARK_INK on fill | 17.38 | 4.5 text | pass |
| LINK ring on PANEL | 7.79 | 3.0 non-text | pass |
| FOCUS on BG | 18.81 | 3.0 non-text | pass |

## Spacing

4 px grid where it matters, tuned to fit 375 x 812 and 414 x 896 at 100% text without scrolling (checked by `tools/qa_capture.gd`). Screen margins 16 px sides, 10 px top, 14 px bottom. Column gap 6 px; frame gap 6 px; grid gap 4 px; frame title gap 4 px; frame padding 2 px plus a 2 px border. Cell size 88 x 48 px (the 48 px minimum). Buttons are 48 px tall; button rows are grids: four arrows in one row and four action buttons (Undo, Restart, Rules, Suggest) in one row at 100% and 125%, two per row at 150%. "Rules" keeps the spoken name "How to play and settings".

## Touch

- A touch or drag that starts on the board is a board gesture. The release decides: a drag of at least 40 px is a swipe on its dominant axis; a shorter touch is a tap and goes to the cell.
- Drags that belong to a board gesture are consumed in the input stage, so the page never scrolls under a swipe. Drags that start outside the board are left alone and never move a frame.
- A tap needs no drag, so every cell works with one tap.

## Text size and larger text

- Text size is 100%, 125% or 150%, set under How to play and saved with the game. An unknown or missing value is 100%.
- At 125% and 150% the tier name is left out of each cell (glyph, number and LINK stay). The name remains in the cell's spoken name. This keeps 88 px cells from overflowing.
- Above 125% the button rows change to two columns, and the page scrolls when the content is taller than the screen.

## Glyphs

Every character the game shows exists in Godot's built-in fallback font (checked by `tests/test_glyphs.gd`). Tier glyphs are Latin-1 (`·`, `*`, `+`, `o`, `%`, `~`, `@`, `#`). No SystemFont is used.

## Motion

| Event | Motion | Duration and easing | Reduce motion |
| --- | --- | --- | --- |
| New or changed tile | scale 90% to 100% | 160 ms, back-out | off (snaps) |
| Expose (the cell that climbed) | scale 118% to 100% plus a warm flash (self_modulate 1.35/1.25/1.0 to white) | 280 ms back-out; 400 ms sine-out | off (snaps) |

Slides snap. A new tween on the same cell and property replaces the old one, and every tween ends exactly at scale 1 and white (`tests/test_wiring.gd`, `tests/test_access.gd`). No motion carries meaning on its own: the status line states every event.

## Sound and haptics

Quiet "glass" set from Kenney's CC0 packs, built by `tools/store_catalog/sfx.py` (filtered to the mid range, credits in `assets/sfx/CREDITS.txt`). Played through the vendored `scripts/feedback.gd`: place on a changing slide, chime on an expose, page on a new game, tap on Undo and on the first Suggest press, and a gentle error on a blocked slide or a non-matching tap. Matching short haptics. Sound and Vibration switches sit under Reduce motion and are saved in `user://feedback.json`. Headless runs never play audio.

## Event list (E2, proposed; nothing is sent anywhere)

Update 2026-12-19: the game now also sends first-party usage telemetry (app opens, sessions, active days and a few coarse events) to our own server; it is on by default and can be turned off in Settings.

The game is offline and records no analytics. If measurement is ever approved, these are the events the build already distinguishes: `game_start`, `slide`, `slide_blocked`, `expose`, `expose_refused`, `undo`, `suggest_named`, `suggest_played`, `tier_first_this_game`, `tier_first_ever`, `game_over`, `new_game`, `setting_changed`. Update 2026-12-19: the game now also sends first-party usage telemetry (app opens, sessions, active days and a few coarse events) to our own server; it is on by default and can be turned off in Settings.

## Puzzle feedback

- A linked pair (same tier, same coordinate) shows a 4 px rose border and the text LINK on both frames' cells. Shape and text carry the signal; color is not the only cue.
- A tap on a non-matching square changes the status line to say so.
- A swipe that moves nothing reports that in the status line and spawns nothing.
- An expose shows the new tile and the status line message; the tile is named in the accessibility label.
- Game over opens a card that states the score and the light log, and offers Undo or a new game.
- **Who is stronger:** each frame title shows its tier total, and the frame that would climb on the next expose says "stronger" (ties go to A). The rule that decides every expose is visible instead of mental arithmetic.
- **Moment line:** after an action, the status line names what happened, in this order: first tier of this game ("First Halo this game."), new best score, a change of stronger frame, the expose itself, else the slide message (`scripts/events.gd`).
- **Suggest:** the first press names one move and why ("Swipe Left: it lines up 1 pair.", or a row and column to tap) and changes nothing; a second press plays it through the normal path, so Undo and saving work. Free, unlimited, no penalty copy. The one-ply score (`scripts/hint.gd`) weighs points, open squares, ready pairs, the brightest tile and avoiding game over, and never sees the random spawn. Over the 200 seeds in `test_hint.gd` it reaches a median of 60 moves (random play: 29). The best tier is still Flare (3) at the median.
- **Light log:** a lifetime record in its own file (`user://twin-frames_records.json`; the v1 game save is unchanged): tiers reached, drawn as eight squares (filled and numbered when reached, outlined when not), games finished and best score, under Rules and on the game-over card. "First Prism ever." is added the first time a tier is reached, only once a log exists. No streaks or dates.

## Icon brief

Original abstract mark: two offset rounded frames, cool (#7FD6FF) and warm (#FFC45C), crossing over a dark violet field, with a rose link dot at the intersection and two small four-point glints. Generated by `tools/make_icon.py` with Pillow. No stock, AI or third-party artwork. Store listing and clearance not yet run.

## Screenshots

None captured yet. Headless runs cannot draw the UI. Planned: 414 x 896 portrait captures of the start board, a linked pair, a game-over card and the How to play panel, on a real iPhone.

## Accessibility

- Text at least 16 px. Tiles show glyph, tier number and name, so no tile depends on color alone.
- Touch targets: cells 88 x 56 px and arrow buttons 52 px tall, both above 48 px.
- Four on-screen arrow buttons plus arrow keys and WASD; swipe is not the only control.
- Undo is unlimited. Restart asks for confirmation. There is no timer.
- Reduce motion toggle under How to play. The How to play panel explains the rule in plain words; Escape closes it.
- Each cell has a spoken label with frame, row, column, tile name, tier and link state.
- Not yet tested with VoiceOver or with adults aged 40+.
