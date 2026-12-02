# The Gateless Gate (MM-006)

Status: **research prototype, not release approved.** Godot 4.7.2, 24 rooms, pure rules, headless tests, and
layout and screenshot audits. Demand is `unknown`. Age fit for adults 40+ is `not validated`. No adult has
played it, and no physical device has run it.

Twenty-four original koan rooms on a 5 by 5 board. Each room is a small paradox where the obvious press
(the goal-seeking one) is what keeps the way shut. The solution comes from a different kind of press: walking
away, sitting, putting something down, shutting a lid, waiting, or stepping back to where you started.

## How to play

- Use the arrow cross (up top, left and right in the middle, down below), or tap a square to step one square toward it.
- SIT, PUT DOWN and WAIT are the other buttons. PUT DOWN sets down whatever your hands hold; stepping onto a thing picks it up.
- Open lid and Shut lid appear beside the status line only in rooms with a chest. Stand beside the chest first.
- A press the room refuses says why, and the figure does not move.
- Rooms unlock in order. Menu lists every room you have reached, lets you change pace, text size and motion, and restarts the room (it asks you to confirm).
- UNDO LAST MOVE takes back your last accepted move (not after a pass, and not past a hint you were shown).
- HINT appears after four refused presses, or after 40 moves with nothing changing. There are two nudges per room.
- The ring at the top of the screen fills while you are still in a stillness room. A move starts it over.
- Nothing is timed against you. Your progress and the room you are in are saved on the device.

## Rooms and their koans

Ordered from one koan to combined koans. Columns: the koan kinds in the room; the number of distinct states the
goal-seeking-only search reaches (it never passes the room); the number of states the full search reaches; and
the length of the shortest solution the full search finds (all presses, including idle time).

| # | Room | Koan kind | Goal-only states | Full-search states | Shortest solution |
| --- | --- | --- | --- | --- | --- |
| 1 | The Gate | gate | 1 | 15 | 3 |
| 2 | The Way In | return | 2 | 45 | 4 |
| 3 | The Stillness | stillness | 24 | 517 | 14 |
| 4 | The Chest | chest | 16 | 438 | 7 |
| 5 | The Guardian | guardian | 6 | 210 | 7 |
| 6 | The Mirror | mirror | 1 | 312 | 10 |
| 7 | The Turning Hall | rotate | 81 | 925 | 9 |
| 8 | The Key | key | 35 | 1018 | 9 |
| 9 | The Echoes | echoes | 2 | 31 | 6 |
| 10 | The Narrow Guard | guardian | 3 | 259 | 9 |
| 11 | The Glass Corner | mirror | 1 | 312 | 10 |
| 12 | The Long Quiet | stillness | 21 | 452 | 14 |
| 13 | The Long Crowd | echoes | 2 | 31 | 6 |
| 14 | The Chest Corner | chest | 2 | 391 | 8 |
| 15 | The Second Glass | mirror | 1 | 312 | 10 |
| 16 | The Second Gate | gate | 2 | 43 | 4 |
| 17 | The Gate Behind You | gate + return | 1 | 15 | 3 |
| 18 | The Lid and the Stillness | chest + stillness | 16 | 1552 | 13 |
| 19 | The Quiet Crowd | stillness + echoes | 2 | 91 | 11 |
| 20 | The Turning Key | rotate + key | 151 | 7271 | 10 |
| 21 | The Glass and the Return | mirror + return | 2 | 187 | 7 |
| 22 | The Key and the Crowd | echoes + key | 2 | 198 | 9 |
| 23 | The Turning Chest | rotate + chest | 78 | 3375 | 11 |
| 24 | The Whole Gate | rotate + stillness + key | 151 | 47065 | 16 |

Ramp: 16 rooms with one koan, 7 with two, and 1 with three (`tests/test_rooms.gd`).

## How the room proof works

- **Goal-seeking presses** are the four moves that bring the figure one square closer to the exit on the room's
  plain map (walls only), plus open lid. SIT, PUT DOWN, shut lid and idle time are the koan verbs, and the
  goal-only search leaves them out.
- For every room `tests/test_rooms.gd` checks that:
  1. goal-seeking presses alone never pass it;
  2. with its koan requirements already met (the stillness reached, the glass cleared, the key on the pad), plain moves can walk the figure to the exit, so the layout is not blocked;
  3. the full set of presses passes it, and the shortest solution uses the room's declared koan (a walk away, SIT, PUT DOWN, lid, or idle time);
  4. for pure idle-time rooms, moves alone never pass, and moves with idle time do;
  5. no riddle contains a solution word for its own room.
- `tests/test_rules.gd` also compares a goal-seeking policy with a letting-go policy level by level: 0 of 24 levels for the first, 24 of 24 for the second.

## Verify

```
cd games/gateless-gate
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
timeout 300 $G --headless --path . --script res://tests/test_rules.gd
timeout 300 $G --headless --path . --script res://tests/test_rooms.gd
timeout 300 $G --headless --path . --script res://tests/test_progress.gd
timeout 300 $G --headless --path . --script res://tests/test_scene.gd
timeout 300 $G --headless --path . --script res://tests/test_contrast.gd
timeout 300 $G --headless --path . --script res://tests/test_layout.gd
timeout 300 $G --headless --path . --script res://tests/test_layout_play.gd
timeout 300 $G --headless --path . --script res://tests/test_fold.gd
for t in undo gate_light reflection board_description journey scene_journey; do timeout 300 $G --headless --path . --script res://tests/test_$t.gd; done
# screenshots (needs a GPU, not headless; about 2 minutes)
timeout 400 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- "$PWD/docs/screenshots"
```

Each test prints a summary line such as `Gateless Gate rules: 146 checks, 0 failures` and exits 0 only when there are no failures.
Last run: `test_rules` 146 checks, `test_rooms` 322, `test_progress` 40, `test_scene` 56, `test_contrast` 12, `test_layout` 290,
`test_layout_play` 4668, `test_fold` 254. All exit 0 with no SCRIPT ERROR lines.

`test_layout_play.gd` is this game's addition: the kit's `test_layout.gd` audits only the first-run state, so this copy
runs the same audit again after `capture_play_state()`. The kit file itself is unchanged.

Screenshots: `docs/screenshots/` (ten sizes at 100% and 150%, first run and play state). The play state is room 1 after
two presses. These are review captures, not store screenshots.

## Layout

- Portrait stacks the header (room name, ring, Menu), the board, a three-line status area, and the controls.
  At 320 by 568 and 100% text, every primary control is on the first screen.
- Landscape puts the board on the left and the header and controls on the right.
- While an overlay (How to play, Menu) is open, the page underneath is inert: the controls and Menu are hidden.
  The board and room name stay visible behind the dim layer.
- Button labels fit on one line at 100%. At 150% the page scrolls vertically. The board stays on screen.
- Safe-area insets (from one-path) apply to the window root only. Embedded viewports used by the audits have no device insets.

## Not validated, not built

- **Demand and the 40+ fit:** no keyword data, no competitor table, no playtest with adults 40+ in 40–49, 50–64 or 65+ (`docs/playtest.md` has the script and a blank results table: "not run").
- **Devices:** no physical iPhone or Android phone, and no iOS Simulator run (the Godot 4.7.2 simulator library is x86_64-only here). Cold-start time, notch placement, VoiceOver and TalkBack are untested.
- **Benefit:** the game makes no claim about mood, health, memory or thinking ability.
- **Not built:** sound and haptics, translations, a daily set, a level generator, store icon and screenshots, and a web export that has been run in a browser. `export_presets.cfg` holds only the Web Playtest preset.
- **Store:** `docs/store/en-US.json` and `STORE.md` are drafts, not release approved. The English review is not done, and the account owner has not confirmed the privacy declaration or the rating.
- **Content scale:** 24 hand-authored rooms are a prototype, not a launch catalogue.

## Credits

Alegreya by The Alegreya Project Authors, SIL Open Font License 1.1 (fonts/OFL.txt).
