# Ricochet Cove

Three original one-finger games, each with 12 stages. Open project.godot and press F5, or run one of these from the repository root.

```sh
godot --path games/ricochet-cove -- Tide
godot --path games/ricochet-cove -- Quarry
godot --path games/ricochet-cove -- Pearls
```

| Game | First move | Win condition |
| --- | --- | --- |
| Tidewheel (IR-601) | Tap to move inward. The striped inlet launches the marble. Wait outside to change the entry angle. | Light three buoys within five launches. Try Slow for a longer timing window. |
| Lantern Quarry (IR-602) | Tap a mirror and fire. Follow the dotted path after a miss. | Light all three lamps with a single spark. Later stages introduce chalk that reflects once and then disappears. |
| Pearl Diver (IR-603) | Tap above the pearl to aim. Dive for shells, avoiding crossed drains. | Bank 20 to 42 pearls in three runs depending on stage. Each deeper dive doubles new values and adds a drain. The fourth safe dive banks automatically. |

Tabs preserve each round. Tap the stage number to replay an unlocked board. Options controls sound and larger type. Space triggers the main action and Escape pauses. Each stage uses a deterministic layout. The project saves locally to user://cove.dat and rejects damaged payloads. A rejected save starts fresh. The shared factory telemetry client stays inactive without release configuration.

## Build three direct-entry games

From this directory, run `python3 build_tools/release.py /absolute/output/directory` with Godot on PATH. Set GODOT to the executable path if needed. The script tests the source, builds three separate PCK files and plays a round through each packaged scene before writing RicochetCove.zip. Use the same engine version for building and playing. See [desktop commands](build_tools/Play.txt). No export templates are required for these desktop content packs.

Each pack starts at its own board with independent saves and no game tabs. The source project still offers the combined experience. Older suite saves keep stage unlocks and preferences. In-progress version 1 boards restart because their geometry changed.

- Tidewheel adds one radial blast and a player-directed ricochet per launch. Later stages open lanes in the tile field.
- Lantern Quarry uses 12 authored paths. Undo reverses a turn and Hint points to the next mismatched mirror. Chalk can extend a path beyond 100 steps.
- Pearl Diver offers two course corrections per dive, one triple-value shell, changing currents and a rising bank target.

Personal records use fewest launches, fewest shots and most banked pearls respectively. The packed tests play stage one of each game. Rule tests cover all stages. The layout sweep checks logical button geometry, not physical device rendering.

## Reproduce the checks

From this directory, with Godot on PATH:

```sh
godot --headless -s tests/rules.gd
godot --headless -s tests/play.gd
godot --headless --fixed-fps 120 -s tests/sweep.gd
```

The rule tests enumerate mirror orientations, run timing policies and simulate aimed dives. They check a winning route on every stage. The UI checks use separate test saves. The sweep samples 3,000 taps across six logical layouts with both text settings and checks button bounds and overlap.

## Playtest status

Tested headlessly with Godot 4.8. The repository engine pin is unchanged. Godot 4.7.2, native rendering, device audio, touch latency, physical safe areas and store builds still need verification. English only. Discovery and listing copy are drafts. No comparison with live competitors or claim of measured demand.

Check [the original playtest criteria](../../docs/ideas/README.md#ricochet-variations) before expanding. In particular, ask five players aged 40+ to explain a decision after three boards and offer a free choice of replay. Record which games they choose. Keep the suite together while standalone demand remains unknown.
