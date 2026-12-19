# DESIGN.md: Spark & Ore

## Positioning

A calm, turn-based forge puzzle for adults aged 40 and older who already like sliding-merge games. Age bands (40-49, 50-64, 65+) are not yet separated or tested. The new hook: elements react, so the corner strategy of plain merging stops working. Original theme: a workshop forge. No franchise, fantasy kingdom or trade dress.

## Three adjectives

Warm. Exact. Unhurried.

## Type scale

- Eyebrow: 16px, accent, caps.
- Title: 26px.
- Tile shape: 26px, drawn with `_draw()` (`scripts/element_glyph.gd`), because the Godot fallback font lacks the usual geometric symbols. Tile name and tier/timer: 16px (min).
- Body and buttons: 16px. Panel heading: 22px. Game-over text: 18px.
- Nothing below 16px at 100%. Font is the Godot default. Text size (100%, 125%, 150%) scales every font size and rebuilds the screen.

## Colours (hex)

| Role | Hex |
| --- | --- |
| Background | #2B2622 |
| Tray | #2F2823 |
| Empty cell | #4E443B |
| Cell edge | #6A5C50 |
| Button | #4B4039 |
| Ink | #F4EBDD |
| Ink dark | #1E1712 |
| Muted | #D9CBB8 |
| Accent (ember) | #F0A03C |
| Focus | #FFE27A |
| Wood | #C8A26B |
| Iron | #AEB9C2 |
| Fire | #E9703F |
| Water | #6DB3DB |
| Lightning | #F4E07A |
| Charcoal | #14100E |
| Steam | #E4EEF2 |
| Shock | #B9A2E8 |
| Steel | #7F8B97 |
| Lodestone | #6B4C8A |
| Sapling | #A8D27E |
| Tool | #E0B84C |
| Machine | #C98A4A |
| Engine | #8A4E2E |
| Airship | #8FB0D6 |
| Wonder | #F2C4E6 |

High contrast (option, `scripts/palette.gd`): background #0E0B09, ink #FFFFFF, muted #EADFCF, accent #FFB347, 2 px light cell edges, tile fills tuned so every tile's text is at least 7:1 (lowest: Steel #929DA7, 7.60:1). `tests/test_palette.gd` checks every text pair: 7:1 in high contrast, 4.5:1 in the default palette.

## Contrast

Checked with the WCAG formula. Ink on background 12.7:1. Muted on background 9.4:1. Accent on background 7.0:1. Dark ink on every light element fill is 5.1:1 or higher (lowest: Steel 5.09). Light ink on Charcoal 16:1, Lodestone 5.9:1, Engine 4.5:1 (after darkening Engine to #8A4E2E). Colour is never the only signal: each element has its own glyph shape and name.

## Spacing

Screen gutter 16px. Vertical rhythm 10px between blocks. Board cells 84px, 6px gaps, 8px tray padding. Buttons 54px tall, 8px gaps. Rows: arrows; Undo / Hint / Restart; How to play / Forge book / Display (Display wraps to its own row above 100% text). Toggles 48px.

## Motion

- A changed cell pops from 90% to 100% scale over 0.14s, ease-out with a small overshoot. Every tween ends at exactly 100%.
- Reward tiers: every changed tile pops; a tile that becomes Machine or higher (value 32+) or an element forged for the first time also gets an ember frame that traces the tile edge, grows to 112% and fades over 0.45 s, then frees itself (`scripts/ember_ring.gd`). It never covers tile text and never blocks input.
- A first forge also puts "First forged: Steel." at the start of the log line. That text stays with Reduce motion on.
- Reduce motion (saved to `user://spark-and-ore_settings.json`) removes the pop and the ember frame.
- No timers, no ambient animation.

## Sound and haptics

None. The prototype is silent. No haptics.

## Puzzle feedback

- Each move shows a one-line log: the reactions and their result, e.g. "Fire + Wood -> Charcoal, 2 Wood ignited".
- Steam and Sapling show "Left: N" on the tile.
- A pending Lodestone gets a thick gold edge, "Pulling" text, and a banner.
- A move that changes nothing says so and costs nothing.
- Game over shows a panel with the final score.
- Hint (`scripts/hint.gd`): unlimited and free. It scores each swipe with `Rules.resolve` only, so it never sees the next random spawn, outlines the suggested arrow in gold and gives a reason ("Hint: Up. Lightning + Water -> Shock (+6)"). Over seeds 1000-1199 the hint policy's median run is 50 moves against 39 for random play (simulation only).
- Forge book: a lifetime list of the 16 elements in forge order. Found elements show their tile, name and recipe; others show "Not yet forged" and the recipe as a goal, under a "7 of 16 forged" count. Saved as an optional `found` list in the same v1 save file, so older saves load and derive it from their board.
- If a save file exists but cannot be read, the game starts a fresh board and says so: "The saved board could not be read, so a fresh board is ready."

## Events (E2)

| Event | Feedback |
| --- | --- |
| Changing swipe | Tiles slide, changed tiles pop, log line names the reactions |
| Swipe that changes nothing | "No tile moves that way." No cost |
| Lodestone pending | Gold edge, "Pulling", banner |
| Value 32+ forged / first forge | Ember frame; "First forged: X." for a first |
| Hint | Gold outline on one arrow, reason on the log line |
| Undo | "Undid the last move." |
| Game over | Panel with final score and New board |
| Unreadable save | Calm note, fresh board |

## Icon brief

Dark forge field with a warm radial glow. A four-point ember spark upper-left of centre, a faceted iron-ore chunk lower-right, three small echo sparks. Drawn by `tools/make_icon.py`, no stock or AI art.

## Screenshots

Captured by `tools/qa_capture.gd` into `docs/screenshots/`: 20 PNGs at 100% and 150% text, five phone and tablet widths, portrait and landscape. The audit reports `issues=0`. Real-device checks are still required.

## Accessibility

- Touch targets at least 48px (arrows 54px, toggles 48px, text size 54px).
- Text size 100%, 125% or 150%, Reduce motion and High contrast sit in the Display panel, one tap from the game screen (moved off the main column in run 20261207-1203 so the 100% portrait screen fits without scrolling).
- A press that starts on the board never scrolls the page (`_board_pointer` consumes the touch and drag).
- Swipe, arrow buttons, keyboard arrows and WASD all work. Swipe is never the only route.
- Undo is unlimited. Restart asks for confirmation.
- "How to play" lists every reaction in plain words.
- Reduce motion toggle.
- No timers that can end a game, no accounts, no ads; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).
- Every visible button and every board cell has an accessible name, updated on each render, e.g. "Row 2, column 3: Fire, tier 1" or "Row 1, column 1: empty". Steam and Sapling say how many moves are left.

## Rule decisions (spec ambiguities)

- Board size: 4x4 (the spec gives none for this game).
- Spawn: each new tile is uniform over Wood, Iron, Fire, Water, Lightning, placed in a uniform random empty cell. Two tiles at start.
- "Tier number" shown on a tile is its listed value (base elements show 1).
- Score: each reaction adds the value of the tile it creates. Ignition, Shock's water removal, Sapling growth and Lodestone conversion add nothing.
- Steam and Sapling timers count changing moves only.
- Lodestone: pulls along the swipe axis only (row for Left/Right, column for Up/Down). Pulled Iron and Steel are walls for that slide. The pull is not a reaction, so Iron never merges during it. Other tiles on that line follow the swipe.
- A Lodestone created by a move becomes pending for the next move; a pending one converts after the next changing move.
- Identical base elements and any unlisted pair bump. Identical forge goods merge up the ladder. Wonder bumps with Wonder.
- Undo history lives in memory only and is not saved; closing the app clears it.
