# UNFOLLOW (working title)
**In a world that wants your attention, walk away.**

A nonviolent reverse horde-survivor. Walk through a restless, fictional city street (Bangkok-inspired setting is the approved art direction; current renderer is generic). Put phones away through proximity, travel briefly with people, and let them go their own way. This is the smallest complete playtest of the idea, not a production release.

## Play locally
Open `project.godot` in the Foundry-pinned Godot 4.7.2 standard editor and press F5.
- Drag/hold one finger or mouse on the street to walk. Release pointer to stop. Desktop: arrows or WASD.
- Walk toward new groups. People nearby pursue and gradually turn their phones off.
- A larger group expands the quiet field, but attention pressure makes movement slower. At full pressure the temporary crowd disperses and may later pursue again.
- Tap **Let go** (Space) before overload. People move to independent destinations and the street becomes warmer. Released people never rejoin during that run.
- Each walk is 60 seconds, starting on first input. Pause (P/Escape) offers gentle pace, reduced effects and sound off. At the end choose Walk again, or leave. R restarts.
- No network, account, ads, purchases, copied assets or personal data collection. Settings persist within the running app, not across launches.

The street and characters use original layered 2D art, shadows and y-depth sorting to suggest a 2.5D view; actual orthographic 3D, character animation polish, real-world locations and multiple districts are not implemented. Generated audio is a minimal tone-based prototype.

## Validation
```sh
godot --headless --path games/unfollow --editor --import --quit
godot --headless --path games/unfollow --script res://tests/test_crowd.gd
godot --headless --path games/unfollow --script res://tests/test_scene.gd
godot --headless --path games/unfollow --quit-after 120
```
A dedicated [UNFOLLOW Web Playtest workflow](../../.github/workflows/unfollow-preview.yml) runs these checks and attempts a single-threaded WebGL2 export. If successful, download its artifact, extract everything and run `python3 serve.py` in the extracted folder. Open the displayed localhost URL, not index.html via file://. This is not a public hosted game.

**Evidence status:** source and tests committed; local Godot execution unavailable (no executable and network DNS unavailable in authoring container). CI, actual browser rendering, mobile performance and player replay remain unverified until actual results are recorded. No store build or release. Name clearance, demand and audience fit unknown.

## Documentation
- [Vision and founder-approved north star](VISION.md)
- [Core design](DESIGN.md), [mechanics](MECHANICS.md), [art/audio](ART_DIRECTION.md)
- [Technical architecture](TECH.md)
- [Validation](VALIDATION.md), [distribution](DISTRIBUTION.md)
- [Evidence-gated roadmap](ROADMAP.md), [decision record](DECISIONS.md), [AI agent rules](AGENTS.md)
- [Implementation and test status](IMPLEMENTATION.md)

README, actual source and IMPLEMENTATION.md describe current behavior; design documents contain proposals. ROADMAP.md governs gates.

## Bangkok key art
See [the asset record](art/README.md). The generated poster is a visual reference, not a gameplay screenshot or a production sprite sheet. The source PNG still needs to be added to Git; see the manifest for filename and checksum.
