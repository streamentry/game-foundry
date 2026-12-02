# Dust & Gold

Godot 4.7.2 prototype for research, not a release. Demand, 40+ age fit and player sessions are **not validated**.

Concept MM-001 from `docs/ideas/mindful-mechanics-2026-11-29.md`: a garden where every tile ages, fades to grey dust, and locks the garden when enough squares hold dust. A Sweep clears the garden and banks points; the points unlock palettes.

## Status

- Playable web build from the Web Playtest preset (`export_presets.cfg`). Not submitted to any store.
- 60 gardens in six stages; each has a banking target and a placement budget. Progress, settings and the attempt in progress are saved on the device.
- Store draft in `docs/store/` (not release approved). Five-minute playtest script in `docs/playtest.md` (not run).
- QA status for every checklist item: `docs/game-qa-master-checklist.md`. Verdict: not ready.

## How to play

- Choose Stone, Reed or Pool, then tap an empty square to place it. Each placement is one turn, and every tile ages one turn.
- Tiles show their age in words: new, aging, then dust. Dust blocks its square.
- The chips above the board show the garden, beauty now, the best beauty so far, banked points against the target, placements left, and dust against the lock count.
- Undo takes back the last placement (one step; not a Sweep).
- Tap Sweep once, then again to confirm. The Sweep clears every tile and all dust and banks points.
- Each garden has a target and a limited number of placements. Reach the target to pass it; a gold seam card marks the pass, and a tap closes it. When placements run out the garden is taken as it stands.
- Gardens have names and sit in six groups; the Gardens page says what is new in each group.
- A short how-to overlay opens on the first launch and can be reopened from the Menu.
- Menu: gardens list, How to play, Restart this garden (two taps), Pace (Slow or Normal; only the fade speed), text size 100/125/150%, Strong contrast, reduce motion, and palette.

## Credits

Literata by The Literata Project Authors, SIL Open Font License 1.1 (fonts/OFL.txt).

## Verify

Run from this folder (`G` is the Godot 4.7.2 binary):

```
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 400 $G --headless --path . --script res://$t; echo "exit $?"; done
```

Screenshots (needs a window, about two minutes):

```
timeout 500 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- $PWD/docs/screenshots
```

Test files:

- `test_rules.gd`: board, placement, ageing, beauty, lock, banking, sweep, validation, hints, garden attempts.
- `test_levels.gd`: for every garden, sweeping near the peak passes and clinging fails; prints the difficulty ramp and checks that it rises.
- `test_progress.gd`: round trip, resume, corrupt and wrong-typed data, version 1 migration, pass and fail bookkeeping.
- `test_copy.gd`: how-to text has no hidden-rule phrase, no benefit claims; hints wait for two failures; Slow pace never stricter than Normal.
- `test_scene.gd`: controls, text scale, touch (tap places one tile, drags never scroll), two-tap Sweep, reduce motion, hints, pass and fail flows.
- `test_pages.gd`: all three pages fit at 320 to 1366 px, portrait and landscape, at 100% and 150%.
- `test_fold.gd`: board and controls fully on the first screen at 100% on all ten viewports; 40% of the board visible at 150%.
- `test_seam.gd`: pass-card seam is deterministic, eases to exactly 1, and is complete at once with Reduce motion.
- `test_strong_contrast.gd`: every text pair in Strong contrast reaches 7:1; layout margins unchanged.
- `test_symmetry.gd`: no two gardens open the same under rotation or reflection.
- `test_layout.gd`, `test_contrast.gd`: shared audits, unchanged from the kit.


## Difficulty ramp

Measured by scripted players (`tests/sim_policies.gd`), not people. "Sweep margin" is the sweep-near-peak result with the full budget divided by the target. "Sweep late" sweeps once the garden has fallen to 75% of its peak; it passes when it reaches the target.

| Gardens | Target share | Sweep margin (mean) | Sweep-late passes | Cling max banked |
| --- | --- | --- | --- | --- |
| 1–10 | 0.30 | 3.36× | 8 of 10 | 12 |
| 11–20 | 0.33 | 3.06× | 6 of 10 | 20 |
| 21–30 | 0.37 | 2.72× | 5 of 10 | 11 |
| 31–40 | 0.38 | 2.65× | 2 of 10 | 12 |
| 41–50 | 0.40 | 2.50× | 1 of 10 | 5 |
| 51–60 | 0.42 | 2.39× | 0 of 10 | 12 |

Clinging (never sweeping until locked or out of placements) never reaches a target. The margin and the late-policy pass count both fall from stage to stage.

## Not validated or not built

- Adult 40+ playtest (five-minute unguided session, age band recorded): not run.
- Real phone check, notched-device screenshots, frame timing, airplane mode: not run; no device or iOS Simulator available for this build.
- Sound, haptics, a 7:1 high-contrast option, screen-reader testing with VoiceOver or TalkBack.
- Undo deeper than one placement; sound or haptics on a pass; a daily garden; breather gardens.
- Store listing: draft only; no keyword-demand evidence; not reviewed by the account owner.
- Targets are a calibrated table; if the rules change, rerun `tests/sim_policies.gd` and update `TARGETS` in `scripts/gardens.gd`.
