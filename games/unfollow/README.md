# UNFOLLOW (working title)
**In a world that wants your attention, walk away.**

A nonviolent reverse horde-survivor. Walk through a restless, fictional Bangkok-inspired night-market street. Put phones away through proximity, travel briefly with people, and let them go their own way. This is the smallest complete playtest of the idea, not a production release.

## Play locally
Open `project.godot` in the Foundry-pinned Godot 4.7.2 standard editor and press F5.
- Drag/hold one finger or mouse on the street to walk. You stand on a warm lit disc. Release pointer to stop. Desktop: arrows or WASD.
- Walk toward new groups. People nearby pursue and gradually turn their phones off.
- A larger group expands the quiet field, but attention pressure makes movement slower. At full pressure the temporary crowd disperses and may later pursue again.
- Tap **Let go** (Space) before overload. People move to independent destinations and the street becomes warmer. Released people never rejoin during that run. After release, a two-second recovery briefly contracts the circle; use that moment to move toward new people.
- Each walk is 60 seconds, starting on first input. Pause (P/Escape) offers gentle pace, reduced effects and sound off. You can end the walk from Pause at any time. At the end choose Walk again, or leave. R restarts.
- No account, ads, purchases or copied assets. Pace, effects and sound choices and a running count of people let go are kept on the device (`user://unfollow_local.cfg`). The game sends only anonymous usage statistics (app opens, sessions, active days), which players can turn off in Settings.

The active renderer is now real 3D: a fixed orthographic Camera3D, modular Bangkok shophouses, tuk-tuks, market stalls, lanterns, community gathering places, a reactive wet-road shader, lighting, static shadows and instanced animated low-poly people. The original simulation and one-thumb controls are preserved via ray-to-ground mapping. Quiet fields and release waves are 3D ground-plane effects. The two-layer synthesized soundscape remains. The old street.gd is retained as historical 2D reference only; it is not the active renderer. Production visual review and mobile profiling are still required.

## Validation
```sh
godot --headless --path games/unfollow --editor --import --quit
godot --headless --path games/unfollow --script res://tests/test_crowd.gd
godot --headless --path games/unfollow --script res://tests/test_scene.gd
godot --headless --path games/unfollow --script res://tests/test_render.gd
godot --headless --path games/unfollow --script res://tests/test_edges.gd
godot --headless --path games/unfollow --script res://tests/test_layout.gd
godot --headless --path games/unfollow --script res://tests/test_playtest.gd
godot --headless --path games/unfollow --quit-after 120
```
A dedicated [UNFOLLOW Web Playtest workflow](../../.github/workflows/unfollow-preview.yml) runs these checks and attempts a single-threaded WebGL2 export. If successful, download its artifact, extract everything and run `python3 serve.py` in the extracted folder. Open the displayed localhost URL, not index.html via file://. This is not a public hosted game.

**Evidence status (2026-11-30):** every command above exits 0 locally on Godot 4.7.2 (macOS, Apple M4) and in CI. Real frames were reviewed (`docs/screens/`), the iOS 18.5 simulator build was toured end to end, and a desktop/simulator frame-time probe was run; see [IMPLEMENTATION.md](IMPLEMENTATION.md). Not yet observed: any player, any physical phone, Android, cultural review, name clearance, demand or age fit. Store release (founder direction, 2026-11-30): App Store record "UNFOLLOW: Let Them Go" (Apple ID 6840959152), build 1.0.1 (5) sent for review with automatic release after approval; Google Play app not yet created (weekly new-app limit). See [docs/store/STORE.md](docs/store/STORE.md). In-game text and listings exist in 76 languages (machine translation, native review pending; D017); Chinese uses bundled Noto Sans SC/TC subsets (SIL OFL); on iOS only Sinhala falls back to English.

## Playtest kit
- [Uncoached five-session protocol and results sheet](docs/playtest-protocol.md).
- Facilitator-only settings (URL `?variant=B&log=1&age=50-64`, env `UNFOLLOW_VARIANT`/`UNFOLLOW_LOG`/`UNFOLLOW_AGE`, or `-- variant=B`): release variant A (default), B or C; opt-in local event log; age band. Players never see them.
- Frame review: `UNFOLLOW_SCREENSHOTS=/abs/dir godot --path games/unfollow --resolution 720x1280 --script res://tests/capture_frames.gd` (needs a display).
- Frame-time probe (debug builds): `UNFOLLOW_PERF=1 godot --path games/unfollow --resolution 720x1280`; results in `user://perf.csv`. Not device evidence.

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

## 3D visual review
The CI workflow also starts Godot with a real OpenGL display under Xvfb/Mesa, checks that the world viewport is not blank, and captures `01-bangkok-arrival.png`, `02-release-wave.png`, and `03-crowd-capacity.png` in the `unfollow-3d-screenshots` artifact when the run succeeds. These are actual game frames, not concept art. Review them and test on physical phones before making any production-quality or frame-rate claims. See [3D renderer contract](render/README.md).

## Tactical route experiment D
Run `godot --path games/unfollow -- variant=D` or open the Web playtest with `?variant=D`. Default A and facilitator B/C are unchanged. Gather people, choose one of four marked sites, meet its minimum group size, then release up to its capacity. Each site can be used once per run. Red circles add attention while carrying a crowd; take the quieter detour or risk the shorter route. The recap separates guided deliveries from people freed at the end. Experimental map labels are English; full localization and device/player validation remain pending. No store submission is changed.

Long-term country/world-scale journey: see [WORLD_DESIGN.md](WORLD_DESIGN.md). The current experiment does not implement chunk streaming, larger maps or save/resume. Variant D remains opt-in.
