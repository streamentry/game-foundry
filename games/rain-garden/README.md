# Rain Garden

IR-604 · [Design](DESIGN.md) · [Intake](../../docs/ideas/browser-20.md)

Route rain down a terraced garden, pass through dew gates and bloom every flower without crossing streams.

Run from this directory with Godot 4.8 using `godot --path .`. Tap ? for the controls, H for a hint and Z for undo. Pause to adjust sound, text size or motion. Stages unlock in sequence. The app saves its action history locally and replays it on resume. Reset affects the current round. A damaged save starts a fresh session.

Run `godot --headless --fixed-fps 120 -s tests/check.gd` here. From the repository root use `python3 tools/browser_trio/build.py /absolute/output/directory` to package and exercise all three builds.

Tests exercise each of 24 stages using solver-selected controls and the next-stage button. The randomized sweep covers six logical layouts at two text sizes. Tests use a separate local progress file. The factory telemetry kit is inactive without a configured release build. English playtest only. Device rendering, mobile exports, store metadata and player demand remain unverified.
