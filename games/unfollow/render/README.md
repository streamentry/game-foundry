# UNFOLLOW — Bangkok orthographic renderer
The 3D implementation is the active presentation, not a screenshot, illustration or simulated depth effect. All geometry and shaders here are original code-generated assets; the previously approved key art is an independent reference and is not required at runtime.

## Layers
- `projection.gd`: 720×938 logical street viewport at (0,168) inside 720×1280 portrait; orthographic camera at 58° elevation; ground plane X/Z; 0.025 world units per logical pixel, with 1/sin(58°) depth compensation. A ray-plane intersection returns the original model coordinates. No modification of gameplay speed, conversion radius or seeded simulation.
- `street_view.gd`: owns a dedicated SubViewport and Camera3D, district, crowd renderer and three field meshes. Presents behind the original 2D HUD.
- `bangkok_world.gd`: four static instanced geometry batches for architecture, foliage, posts and luminous details. Shophouses, roofs, awnings, produce stalls, tuk-tuks, gathering trees, benches, road markings and stylized wet light strips. Directional static shadows and warm/cool ambient palette; no shadow-casting actor instances.
- `crowd_renderer.gd`: eight MultiMesh batches (bodies, heads/hair, legs, arms, shoes, phone screens, contact shadows, satchels), shared meshes, per-instance transforms/colors. 1,001 actor slots including walker; no per-NPC scene nodes or physics bodies. Heading and walk cycles are derived from the model's displacement. Converted/released people lose phone instances; people who reach a destination stop walking.
- `road.gdshader` and `quiet_field.gdshader`: wet-look procedural surface, warmth/local quiet response, transparent ground-plane ring, release and conversion pulses. Stylized material, not ray tracing or screen-space reflections.
- `street.gd` outside this directory is the archived original 2D approach, not an active fallback.

## Quality acceptance (not yet achieved by declaration)
Status 2026-11-30: steps 1 and 2 done locally (Apple M4, real OpenGL display) and in CI; frames in `../docs/screens/`. Step 3 has a desktop and iOS-simulator probe only (`../debug/perf_probe.gd`), not phone evidence. Step 4: safe area and touch size pass a six-device layout test and the iOS simulator; walker readability fixed with a warm ground disc; cultural and asset review not done. See `../IMPLEMENTATION.md`.
1. Run headless tests, including `tests/test_render.gd`. Verify projected ground points, inverse input, visibility, state change, reduced effects, restart and full instance capacity.
2. Run the graphical CI job under Xvfb/Mesa and inspect actual screenshots at arrival, release and 1,000-person fixture. Nonblank pixels are an automated sanity check, not a visual art verdict.
3. Test representative iOS and Android phones, including low/mid-range hardware: 100/300/1,000 NPC fixtures, 10-minute sustained play, p50/p95 frame time, memory, battery and thermals. Record device, renderer, resolution, commit and scenario. Goal: 60 fps (p95 ≤ 16.7 ms) where supported; stable 30 fps fallback (p95 ≤ 33.3 ms) on lower tier. These are proposed targets, not measurements. Do not infer mobile performance from software-rendered CI.
4. Verify visual contrast, touch/safe area, legibility at high crowd density, no essential feedback lost in reduced-motion mode, no occluding static geometry in walkable lane, no cultural or asset-rights issues. Observe five players without coaching before expanding.
5. Profile before optimizing: first reduce shadow/AA/resolution cost if necessary; then measure transform upload and simulation CPU. Do not add render dependencies, per-person nodes, or a second engine speculatively.

## Screenshot command
```sh
mkdir -p /tmp/unfollow-screenshots
UNFOLLOW_SCREENSHOTS=/tmp/unfollow-screenshots godot --path games/unfollow --rendering-method gl_compatibility --resolution 720x1280 --script res://tests/test_render.gd
```
Use a real display or Xvfb + Mesa; do not set screenshot output for headless dummy rendering. See the dedicated [CI workflow](../../../.github/workflows/unfollow-preview.yml).
