# Good Eye — playable Godot prototype

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

**Status: original offline-first visual-game prototype for user research; not an App Store launch.** See [experiment evidence](../../docs/research/global-45plus-top-three-games-2026-11-21.md), [design](DESIGN.md) and the [playtest protocol](../../docs/playtest.md).

## Play

1. Open `games/good-eye/project.godot` in **Godot 4.7.2 stable** (standard GDScript) and press **F5**.
2. Tap the large shape where you want the cut line. Use **Move − / Turn − / Turn + / Move +** to fine-tune it. Practice gives a short direction cue. Levels and Daily Five keep the first cut unhinted. On a keyboard use arrows and Enter.
3. Press **Cut shape**. See area A, area B, percentage-point error and a cut accuracy score (100 = perfect). Percentages stay hidden before cutting.
4. **Levels** is the first screen. It has 200 fixed original shapes that unlock in order. Each level has a target, shown as "within X points of an even split", and a cut passes when it is within that target. Retry as often as you like; **Next level** opens after a pass. **Practice** lets you retry an identical seeded shape or advance to a new one. **Daily five** offers five reproducible UTC-day shapes and locks each first-attempt score. Progress, including every level's best result, saves locally.

Level shapes start as triangles and grow to twelve irregular sides. Rectangles and long, thin shapes appear along the way. Targets tighten in steps from 4.0 to 1.5 points.

A web build accepts `?seed=12345` in its URL to open the same challenge in practice mode. The Share button prepares a seeded link **only when the Web export is hosted**; a local file, copied localhost address, or downloaded GitHub Actions artifact does not automatically provide a public shareable site. Clipboard access depends on host browser permissions. No game-specific event-funnel analytics, account, ads, purchases or backend are included.

## Test

Run from the repository root:

```bash
godot --headless --path games/good-eye --editor --import --quit
godot --headless --path games/good-eye --script res://tests/test_geometry.gd
godot --headless --path games/good-eye --script res://tests/test_state.gd
godot --headless --path games/good-eye --script res://tests/test_scene.gd
godot --headless --path games/good-eye --script res://tests/test_levels.gd
```

Level data is generated, not hand-edited: `python3 tools/levelgen/good-eye.py` (from the repository root) rewrites `scripts/level_data.gd` deterministically.

The main CI also runs these tests. The [Good Eye Web Playtest workflow](../../.github/workflows/good-eye-preview.yml) verifies the matching official export templates, exports a single-threaded WebGL2 build and uploads a downloadable `good-eye-web-playtest` artifact. **It does not publish a website.** To serve the exported build locally, extract it and run `python3 -m http.server 8000 --bind 127.0.0.1` inside the folder; open `http://127.0.0.1:8000/` in a WebGL2-capable browser. Do not use `file://`.

**New artifacts contain `serve.py`:** Extract the entire ZIP, open a terminal in the same directory as `index.html`, run `python3 serve.py`, and visit `http://127.0.0.1:8000/`. Do not open the HTML file directly with `file://`. If loading fails, run `python3 serve.py --smoke` and follow [the browser NetworkError guide](../../docs/web-networkerror.md). Actions artifacts are downloads, not live websites.

## Correctness and limits

Each challenge uses an original seeded convex hull. The infinite line clips the polygon into two areas; score is `100 − 2 × abs(50 − percent_A)`. Percentages use actual clipped areas, not the shape's bounding box. Many cuts can be equally good; there is no unique solution.

**Level passability.** Every level is convex and original. `test_levels.gd` checks, with the game's own `split_geometry.gd`, that the best cut the buttons can reach is within the level's target. The reachable set is found by walking the controls, not assumed: Turn gives 18 angles from −90° to 80° in 10° steps, and Move gives 53 offsets from −0.26 to 0.26 (the 0.03 step clamps at the edges, so every 0.01 position is reached). That is 954 cuts per level. The generator checks the same search in Python and requires each level to beat its target by at least 0.05 points. The worst best-reachable error across all 200 levels is 0.23 points, and the tightest target is 1.5. Touch can place the line more finely than the buttons, but passability does not depend on that. The UTC date avoids different daily seeds across timezones. Local `user://` data may be lost through browser storage eviction or clearing.

The project is not validated for 45+ desirability, organic acquisition, retention, willingness to pay, physically tested mobile UI, signed native exports or store submission. Compare on real phones with an existing 50/50 game before adding a large generator, monetization or SDKs.
