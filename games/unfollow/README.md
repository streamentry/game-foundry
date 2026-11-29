# UNFOLLOW (working title)
In a world that wants your attention, walk away.

Reverse horde-survivor: walk through an overwhelmed city, interrupt attention loops, then release the crowd. Fictional protagonist; no depiction of a real monk. Independent exploratory project, not an approved production title. Demand, name clearance, 40+ fit and retention unknown.

Open project.godot in the Foundry-pinned Godot 4.7.2 standard editor, F5. Keyboard arrows or WASD; drag/hold pointer or touch to move, release to stop; Space or Release button dissolves followers; R or Restart resets. This is a top-down 2D graybox of the core mechanic, not final 2.5D art. No external assets, network, purchases or accounts.

Validation:
```sh
godot --headless --path games/unfollow --editor --import --quit
godot --headless --path games/unfollow --script res://tests/test_crowd.gd
godot --headless --path games/unfollow --quit-after 120
```
All commands are pending execution; no device or player test yet. See [design](DESIGN.md), [architecture](TECH.md), [experiment](VALIDATION.md) and [agent rules](AGENTS.md).

## Documentation map
- [Vision and product charter](VISION.md)
- [Core design](DESIGN.md) and [mechanics contract](MECHANICS.md)
- [Art and audio bible](ART_DIRECTION.md)
- [Technical decision](TECH.md)
- [Validation protocol](VALIDATION.md) and [distribution](DISTRIBUTION.md)
- [Evidence-gated roadmap](ROADMAP.md) and [decision record](DECISIONS.md)
- [AI agent contract](AGENTS.md)
ROADMAP.md governs milestone ordering; README and actual source govern implemented scope. Proposed features are not shipped.
