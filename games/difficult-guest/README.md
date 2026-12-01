# The Difficult Guest (MM-010)

Status: playtest-ready research prototype, Godot 4.7.2. Not release approved. Demand, adults 40+ age fit and store readiness are **not validated**. See `docs/game-qa-master-checklist.md` for the item-by-item status and `docs/playtest.md` for the session script (not run yet).

A late-night tea stall. Guests come one at a time, and each visit is a short conversation. Three nights, fifteen original guests, and regulars who come back and remember how their last visit ended.

## How to play

- Tap one of the four replies under a guest's line. The reply order changes from beat to beat, so position does not tell you what a reply does.
- **Pour tea** is always in the header. It takes no turn.
- The **Menu** has night select, Continue, typing pace, text size, reduce motion, How to play, and the Ledger of the night (who opened up, walked out or left, and what the regulars remember).
- When a visit ends, press **Next guest**. When a night ends, press **Start night N** to go on.
- Progress saves after every reply, so you can close the app and continue the same conversation.

## Nights and difficulty

Visits per night are fixed. Beats needed is the number of listening replies a guest takes to open up (threshold minus starting openness); every guest is 4 to 7. Numbers below come from `tests/test_guests.gd` (policy table) run on this build.

| Night | Visits (beats needed) | Mean beats needed | Listening policy: opened up | Witty 1 in 3: opened up | Witty 1 in 3: mean beats |
| --- | --- | --- | --- | --- | --- |
| 1, easy hour | Tomas 4, Nell 4, Pip 4, Marek 5, Corin 5, Harlan 6 | 4.7 | 6 of 6 | 3 of 6 | 9.0 |
| 2, strangers | Ines 6, Dev 6, Ama 6, Joss 7, Corin 5 (return), Bea 6 | 6.0 | 6 of 6 | 0 of 6 | 10.0 |
| 3, regulars | Harlan 6 (return), Bea 6 (return), Felix 7, Rosa 7, Teodor 6, Iris 7 | 6.5 | 6 of 6 | 0 of 6 | 10.0 |

- "Witty 1 in 3" is a fixed policy: every third beat of a visit is the first witty reply, the rest are the first listening reply (the policy reads each reply's kind from the data, not the screen). A visit that runs out of beats (10) ends as "left".
- Totals: 15 unique guests, 18 visits. Returning regulars: Corin (night 1 to 2), Harlan (night 1 to 3), Bea (night 2 to 3). Their opening line changes after a walk-out or an opening (`openers` in each guest's data).

## Files

- `scripts/guests.gd` (roster and schedule), `guests_night1.gd`, `guests_night2.gd`, `guests_night3.gd` (dialogue), `guest_builder.gd` (constructors).
- `scripts/guest_rules.gd` (pure rules: nights, replies, tea, hints, resume), `copy.gd` (onboarding and hint text, hidden-rule word list).
- `scripts/progress.gd` (save v2 with v1 migration), `main.gd` (scene), `stall_board.gd` (drawn board), `theme_builder.gd`, `palette.gd`, `safe_area.gd`.
- `docs/store/` (draft store copy), `docs/playtest.md`, `docs/game-qa-master-checklist.md`, `docs/screenshots/` (captures; `*_play.png` show a real visit).
- `tools/make_icon.py` (regenerates `icon.png`, `icon_bg.png`, `icon_fg.png`), `fonts/` (Source Serif 4 and its OFL licence).

Credits: Source Serif 4 by The Source Serif 4 Project Authors, SIL Open Font License 1.1 (fonts/OFL.txt).

## Verify

```
cd /Volumes/SANDISK-Data/mm-wt/difficult-guest/games/difficult-guest
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 300 $G --headless --path . --script res://$t; echo "exit $?"; done
# screenshots (needs a window, not headless; about two minutes)
timeout 400 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- $PWD/docs/screenshots
```

Test scripts: `test_rules.gd` (night flow, tea, hints, copy, typing, resume, memory), `test_guests.gd` (every guest, every memory state: listening-only paths reveal in 4 to 7 beats; reactive-only and tea-then-reactive paths never reveal; schedule, returning regulars, ramp), `test_progress.gd` (save round trip, corruption, wrong types, v1 migration, resume), `test_scene.gd` (real controls, text size, reduce motion, nights, resume, touch over the board), `test_fold.gd` (playable without scrolling), `test_layout.gd` (10 viewports, 100% and 150% text), `test_contrast.gd` (every text pair at least 4.5:1), `test_feel.gd` (pointer glide, ending pictures, cup kinds), `test_plan.gd` (night plan, returning regulars, no repeated lines).

## Not validated or not built

- Playtests with adults 40+. `docs/playtest.md` is written; no session has been run.
- Device checks (iPhone, Android, landscape on a phone). Headless only; the Godot iOS simulator library is x86_64-only.
- Store screenshots, a Web export build, and any translation. English only. The app icon is generated but not checked on a device.
- Sound, music and haptics: none. The only motion is the lantern glow and the pointer glide after a reply; reduce motion turns both off.
- The hidden rule is intentionally not taught. Whether players find it unaided is the open question.
