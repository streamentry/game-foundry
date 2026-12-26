# Pocket Atlas

Seventeen independent offline score, puzzle and arcade games built in Godot. The source project includes a selection screen. Each desktop PCK contains just its own game module and icon, a small common shell and the first-party telemetry kit. Without a release configuration telemetry is inactive.

## Play

Open project.godot in Godot 4.8 Standard, or run a content pack from a terminal with the same engine, for example `godot --main-pack IslandDuel.pck`. Tap ? for rules. Pause for larger text. Select Stages to replay cleared levels. Progress is local to each game and restores paused. Sound can be muted. Titles are provisional and the playtests are English only.

## Build

Run `python3 build_tools/build.py /absolute/output/folder` from this directory with godot on PATH. Override GODOT to select the executable. The build imports vector icons, packs the 17 games, launches each, checks its icon and exercises every stage with scripted decisions. It also checks persistence, opening and closing help, 300 random pointer interactions per game and button geometry. A failing engine log or test blocks the ZIP.

The tests verify at least one path for each stage. They do not measure fun, human reaction time, real device input latency or native exports. For mobile targets, the project is one collection. Configure signing and the platform-specific settings before shipping. No signing material is included.

[Registry and original reference list](../../docs/ideas/browser-20.md)

## Combined archive

From the repository root, run `python3 tools/browser_trio/collection.py /absolute/output/folder`. This builds the original 20, verifies both sets of stage tests, checks the final archive and launches all 20 extracted packs. The three Ricochet Cove games belong to a separate initiative.

For a full catalog export, exercise every menu button with `godot --headless --main-pack /absolute/path/catalog.pck -s "$PWD/games/pocket-atlas/tests/catalog.gd"`. A content pack does not include an Android or iOS executable.
