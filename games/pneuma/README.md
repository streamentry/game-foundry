# Pneuma

Status: Godot 4.7.2 playtest candidate (MM-003). Not release approved. Demand is unknown, and fit for adults aged 40 and over is not validated. No device run, no player session and no store submission has happened.

A paper kite flies through gaps between poles, seen from the side. The only input is holding: press and hold (on the board or the large button, or Space on a keyboard) to lift the kite; let go to glide forward and sink. Sixty original courses narrow their gaps, add crosswinds from course 16, and change the drop between gates. Each switch between holding and letting go stirs the air; the Air bar shows it.

Mindful-mechanics concept MM-003: `docs/ideas/mindful-mechanics-2026-11-29.md` in the repository root. The game makes no health, calm, breathing-benefit or cognitive claims.

Credits: Nunito by The Nunito Project Authors, SIL Open Font License 1.1 (fonts/OFL.txt).

## How to play

- Press and hold anywhere on the board, or the large HOLD button, to lift. Let go to glide and sink.
- Fly through each gap without touching the ground, the ceiling or a gap edge. The next gap is outlined thicker.
- Finish a course to open the next one. Menu, then Courses, lists all 60 with Cleared, Open and Locked.
- Restart course is in the Menu and asks for confirmation first, so a slipped hold cannot lose a run. A lost run resumes after you close the app.
- Menu: Courses, Settings (text size 100, 125 or 150 percent; pace, where Slow stretches the whole flight; reduce motion, which stills the guide ring and removes the kite halo) and How to play.
- No sound, no microphone, no account; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

The first-run How to play is a centred overlay with a Start flying button. The hidden rule is not explained anywhere in the game; hints appear only after repeated losses on the same course.

## Verify

```
cd /Volumes/SANDISK-Data/mm-wt/pneuma/games/pneuma
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 300 $G --headless --path . --script res://$t; echo "exit $?"; done   # tests/flight_policies.gd is a helper, not a test
timeout 400 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- $PWD/docs/screenshots
```

Results are under "Test status" below. The screenshot run needs a display and is not headless; its PNGs are in `docs/screenshots/`.

## Test status

Run on 2026-11-29 on macOS, Godot 4.7.2, with the commands above. Each line is the summary printed by that test.

| Test | Summary line | Exit |
|---|---|---|
| test_contrast.gd | `Contrast: 7 checks, 0 failures` | 0 |
| test_fold.gd | `Fold audit: 140 checks, 0 failures` | 0 |
| test_layout.gd | `Layout audit: 360 checks, 0 failures` | 0 |
| test_levels.gd | `Pneuma levels: 715 checks, 0 failures` | 0 |
| test_onboarding.gd | `Pneuma onboarding: 31 checks, 0 failures` | 0 |
| test_progress.gd | `Pneuma progress: 65 checks, 0 failures` (2026-12-05) | 0 |
| test_rules.gd | `Pneuma rules: 97 checks, 0 failures` (twist: `letting go beats chattering on 23 of 30 level and seed pairs`) | 0 |
| test_scene.gd | `Pneuma scene: 47 checks, 0 failures` | 0 |
| test_views.gd | `Pneuma views: 1746 checks, 0 failures` | 0 |
| test_bloom.gd (2026-12-05) | `Pneuma bloom: 453 checks, 0 failures` | 0 |
| test_haptics.gd (2026-12-05) | `Pneuma haptics: 53 checks, 0 failures` | 0 |
| test_records.gd (2026-12-05) | `Pneuma records: 281 checks, 0 failures` | 0 |
| test_wiring.gd (2026-12-05) | `Pneuma wiring: 27 checks, 0 failures` | 0 |

No `SCRIPT ERROR`, `Parse Error` or `ERROR:` lines in any run, and no leak warnings at exit.

## Layout

- `scripts/kinematics.gd`: shared vertical and forward motion (pure).
- `scripts/breath_rules.gd`: flight rules (pure): `new_course`, `new_flight`, `step`, `turbulence`, `wind_at`, `lift_share`, `breath_level`, `passed_gates`, `crashed`, `finished`.
- `scripts/courses.gd` and `scripts/course_gen.gd`: five handmade courses, then 45 generated courses from the level index (deterministic).
- `scripts/hints.gd`: hint ladder (none, question after 2 losses, plainer after 4).
- `scripts/copy.gd`: every onboarding, hint and status string; `HIDDEN_RULE_WORDS` and benefit-word checks read from here.
- `scripts/progress.gd`: version 2 save at `user://pneuma_v1.json` with migration from version 1, settings, fail counts and a resumable run; corrupt or wrong-typed data falls back to defaults.
- `scripts/palette.gd` and `scripts/theme_builder.gd`: colours, text-pair list and the one Theme; `apply_text_scale` rescales every font.
- `scripts/kite_board.gd`: board drawing and press and drag input; accepts gestures so a hold never scrolls the page.
- `scripts/main.gd`: the screen (compact header, play area, centred first-run overlay, Menu panel, `capture_play_state()`); `scripts/course_select.gd`, `scripts/settings_panel.gd`: menu views; `scripts/safe_area.gd` insets the content.
- `tests/`: `test_rules.gd`, `test_levels.gd`, `test_progress.gd`, `test_onboarding.gd`, `test_scene.gd`, `test_views.gd`, `test_fold.gd`, `test_layout.gd`, `test_contrast.gd`, `capture_screens.gd` (all from the shared kit or kit-based), and `flight_policies.gd` (test-only player policies).

## Difficulty ramp (measured, not player data)

Best steady-policy margin is the widest slack, in world units, between the kite centre and a gap edge at the moment of crossing, for the best of the three balanced rhythms (1 s hold and 2 s release, 1.5 s and 3 s, 2 s and 4 s), flown at Normal pace with wind seed 1. Air peak is the highest Air value that rhythm reaches.

| Courses | Min gap (world units) | Best steady margin | Peak air, steady | Crosswind zones |
|---|---|---|---|---|
| 1–10 | 9.85 | 1.96 (courses 3–10; courses 1–2 are too wide to test) | 0.26 | 0 |
| 11–20 | 9.48 | 1.23 | 0.26 | 3 |
| 21–30 | 9.11 | 1.17 | 0.26 | 5 |
| 31–40 | 8.74 | 1.05 | 0.26 | 5 |
| 41–50 | 8.37 | 1.04 | 0.26 | 5 |
| 51–60 | 8.00 | 0.85 | 0.26 | 5 |

What rises: the gap narrows, the best margin shrinks, and crosswinds appear (asserted in test_levels.gd). What does not rise: the Air peak of the steady rhythm stays at about 0.26, because steady holds keep the air quiet at every level. The ramp therefore comes from geometry and wind, not from heavier air. Chattering and fast switching lose every course tested.

## What is validated, and what is not

- Validated by headless tests: every course can be finished by a steady rhythm at Normal and at Slow; switching every 0.1, 0.2 or 0.3 s fails every course tested; letting go is never worse than chattering on the first ten courses and beats it on 23 of 30 level and seed pairs; hints, progress, resume, text scale and layout at 10 phone and tablet sizes.
- Not validated: whether adults aged 40 and over find the hidden rule without help, what they call it, whether they like it, and whether the layout works for them. See `docs/playtest.md`.
- Not run: any physical iPhone or Android device; the iOS Simulator (the Godot 4.7.2 simulator library is x86_64-only); VoiceOver and TalkBack; any profiler; a notch or Dynamic Island.
- Not built: sound, a daily mode, analytics. Haptics exist from 1.0.2 but have not been felt on a device.
