# UNFOLLOW — implementation status
Date: 2026-11-30. Branch: `unfollow/playtest-ready` (from `main` at 5c8db7c6, after PR #215).
Founder-approved north star: **The goal is not to build the biggest game AI can produce. It is to build the smallest game that creates an unmistakably original feeling — and then scale what players actually love.**

## Current slice
- One fictional, portrait 720x1280 Bangkok-inspired street; 60-second walk that starts on first action.
- Touch/mouse target movement and desktop keyboard. Focus loss cancels input and pauses. Pause offers gentle pace, reduced effects, sound toggle, start over and end walk; settings persist for the running app only.
- Seeded packed-array model: local pursuit, distant drift, proximity conversion, temporary crowd, pressure slowdown and spawning, recoverable overload, voluntary release, independent destinations, freed people never rejoin. When the walk ends (timer or End walk), everyone still following goes their own way and is counted in the recap; this is not a Let go (D015).
- Real orthographic 3D renderer (see `render/README.md`) behind a 2D HUD. The walker stands on a warm lit disc so it stays findable inside a pastel crowd.
- Release rule **A** (manual Let go) by default. Facilitator-only variants **B** (Let go only in four glowing gathering places) and **C** (people leave one at a time once attention builds) for the M1 comparison; set by URL, env or command line, never shown to players.
- Opt-in, local-only event log for playtests (`playtest.gd`). Debug-only frame-time probe (`debug/perf_probe.gd`, not exported).
- Minimal original synthesized audio. No network, telemetry, ads, account, payment, or health/spiritual claims. No boss, build cards, new streets or cities.

## Verification — 2026-11-30, Godot 4.7.2.stable.official.ed1daf0bf, macOS (Apple M4)
Commands run from the repo root with `godot` = `/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot`. Baseline `main` 5c8db7c6 passed the four original commands and the smoke run before any change (exit 0, no script errors); the final branch head passes every row below.

| Command | Exit | Result |
|---|---|---|
| `godot --headless --path games/unfollow --editor --import --quit` | 0 | no script errors |
| `godot --headless --path games/unfollow --script res://tests/test_crowd.gd` | 0 | model failures: 0 |
| `godot --headless --path games/unfollow --script res://tests/test_scene.gd` | 0 | scene failures: 0 |
| `godot --headless --path games/unfollow --script res://tests/test_render.gd` | 0 | 3D checks failed: 0 |
| `godot --headless --path games/unfollow --script res://tests/test_edges.gd` (new) | 0 | edge-case failures: 0 |
| `godot --headless --path games/unfollow --script res://tests/test_layout.gd` (new) | 0 | layout failures: 0 |
| `godot --headless --path games/unfollow --script res://tests/test_playtest.gd` (new) | 0 | playtest-kit failures: 0 |
| `godot --headless --path games/unfollow --quit-after 120` | 0 | no script errors |

New tests: full-session determinism (same seed and input give identical state; a different seed differs), focus loss cancels input and pauses, HUD/pause/Let go/prompt touches never start a walk or move the walker, touch or mouse release outside the window clears the drag, a second finger cannot steal it, release spam during the 2 s recovery cannot free twice or convert, a capped 1,000-person street and ten back-to-back simulated minutes keep every invariant, overload never unfrees anyone, the recap shows no stale count; ending by timer or End walk frees and counts everyone still following exactly once without adding a release; safe area and ≥44 pt buttons on six phone/tablet sizes; variants A/B/C share seeds and keep invariants; the event log is opt-in, ordered and has no network calls.

## Rendered frames (real display, Apple M4, OpenGL 4.1 Metal)
`tests/capture_frames.gd` plays one scripted walk through the real scene and saves frames; `test_render.gd` saves the 1,000-person stress fixture. Reviewed by eye; committed under `docs/screens/`.

Found and fixed in review:
- **Walker lost in a crowd.** At 29 followers the cream walker was indistinguishable from pale followers. It now stands on a warm lit disc (shape + brightness, not colour alone).
- **Stale count on the recap.** The end screen showed "Let go · 77" next to "35 people went their own way". The disabled button now reads "Let go" once the walk ends.
- **Touch size.** "End walk" was 78 px (≈41 pt on a 375 pt phone). Now 86 px. "Let go" moved up 10 px to clear the iPad home-indicator strip.
- **Godot imported the review PNGs** as game textures; `docs/.gdignore` and the export filter now keep them out.

Not changed, for the playtest to judge: HUD text is small for adults 40+ (timer/count ≈12.5 pt, "Attention" and location ≈10 pt on a 375 pt phone); people are ~6 pt tall so phone screens barely read; the 1,000-person fixture hides the walker but real walks peak near 230 people.

## Web export
CI (`UNFOLLOW Web Playtest`) runs every test above, renders OpenGL frames under Xvfb/Mesa and exports the single-threaded WebGL2 build as the `unfollow-web-playtest` artifact. No local web templates are installed, so the artifact (the build players would get) was checked instead.

Browser playthrough, 2026-11-30: artifact from run 46356678621 (commit fe5e6e66; SHA-256 sums verified), served with `tools/web_playtest.py` on 127.0.0.1 and opened in a Chromium-based built-in browser at 375x812 with `?log=1&age=50-64`. Drag to walk started the clock; 18 people joined; Let go freed them ("Making room…"); Pause → End walk showed "22 people went their own way"; Walk again started a fresh street. The console printed all five `UNFOLLOW_EVENT` lines in order with the URL's age band, and **0 errors**. A burst of WebGL "framebuffer has zero size" warnings appeared once, before the engine started, on the first load in a just-opened pane; a clean reload logged only Godot's three startup lines. Check this again in a real phone browser.

## iOS simulator (iOS 18.5, iPhone 15, x86_64 slice under Rosetta; not a device)
- First export failed: the project lacked `textures/vram_compression/import_etc2_astc=true`, which every mobile export needs. Fixed.
- Built debug, unsigned (`CODE_SIGNING_ALLOWED=NO`, placeholder team ID, borrowed icon, temp copy). Launches past the launch screen; the 720x1280 layout letterboxes and the Dynamic Island and home indicator fall in the bars.
- Toured with real touch input: hold to walk, six then thirteen conversions, Let go (wave, "Making room…", people leave), Pause, End walk, recap ("14 people went their own way"), Walk again with a new street. No script errors seen. The 60 s timeout was not toured; the simulator ran at roughly 1/15 real time, and headless tests cover it.
- Boot splash now hides the Godot logo and uses the ink colour. The iOS launch storyboard needs the same at release time (no iOS preset is committed).

## Performance probe (not device evidence)
`UNFOLLOW_PERF=1 godot --path games/unfollow --resolution 720x1280` (debug builds only; vsync off; slow loop walk; 30 warm-up + 600 measured frames). The Mac was heavily loaded by other jobs (load average ≈34), so these are noisy upper bounds.

| Where | Fixture (start → end people) | Frame p50 | Frame p95 | Sim + render CPU p50 | p95 |
|---|---|---|---|---|---|
| macOS, Apple M4 | 100 → 129 | 3.27 ms | 6.74 ms | 0.81 ms | 1.70 ms |
| macOS, Apple M4 | 300 → 331 | 4.22 ms | 7.58 ms | 2.04 ms | 3.66 ms |
| macOS, Apple M4 | 1,000 → 1,000 | 10.03 ms | 16.22 ms | 6.55 ms | 10.76 ms |

iOS 18.5 simulator, iPhone 15 (x86_64 under Rosetta, **Apple Software Renderer**), `SIMCTL_CHILD_UNFOLLOW_PERF=1 SIMCTL_CHILD_UNFOLLOW_PERF_FRAMES=40`, 30 warm-up + 40 measured frames:

| Fixture (start → end) | Frame p50 | Frame p95 | Sim + render CPU p50 | p95 |
|---|---|---|---|---|
| 100 → 102 | 2,354 ms | 2,508 ms | 2.25 ms | 7.46 ms |
| 300 → 302 | 2,576 ms | 2,604 ms | 4.56 ms | 5.31 ms |
| 1,000 → 1,000 | 3,614 ms | 3,669 ms | 14.34 ms | 16.56 ms |

The simulator draws on the CPU, so its frame times say nothing about a phone GPU. The CPU column (x86 under Rosetta) suggests the 1,000-person fixture costs ~14 ms of script time per frame on slow cores, so the per-person loops are the first thing to profile on a real low-end phone.

A full 60 s walk peaks near 220–240 people (traced across three scripted paths), so the 300 fixture is the realistic case. CPU cost grows with people because the model and the instance upload are per-person GDScript loops; profile on real phones before optimising.

## Evidence still missing
| Check | Status |
|---|---|
| Five uncoached player sessions (any age band) | NOT RUN — protocol ready in `docs/playtest-protocol.md` |
| 30-adult replay study, release-variant comparison | NOT RUN |
| Physical iOS/Android frame time, memory, battery, thermals | NOT RUN — no device attached |
| Android build | NOT RUN — no Android export preset or keystore set up for this game |
| Thai cultural review, name/trademark clearance | NOT RUN |
| Key-art PNG import | Binary not found on this machine (searched 2026-11-30) |
| Market and acquisition tests (M3–M6) | NOT RUN |

The 1,000-person limit is a data cap and a stress fixture, not a performance claim. Passing tests and CI are not proof of fun, age fit or readiness.

## History
- 2026-11-29 Bangkok playtest pass: baseline e33be468 passed UNFOLLOW Web Playtest (run 46268984096) and Verify Foundry. Added Bangkok props, walk cycles, community arrivals, two-layer audio, release recovery, voluntary end and recap.
- 2026-11-29 orthographic 3D (founder request, D013): 2D baseline 9b64a910 passed both workflows (runs 46274032789, 46274032798). Replaced the active 2D draw path with a Camera3D viewport without changing `crowd.gd`. PR #215 merged to `main` as 5c8db7c6.
- 2026-11-30 this pass: first local runs on the pinned engine; edge-case, layout and playtest-kit tests; frame review fixes; iOS simulator build and tour; M1 kit; perf probe.
- 2026-11-30 founder decision D015: followers still with the walker at the end are freed and counted. Import, all six test scripts and the smoke run pass after the change (exit 0, no script errors). Frames and the web/iOS tours above predate it; the recap frame was not re-rendered.
- 2026-11-30 languages (D017): 33 in-game strings and the store listing in 76 languages; text shrinks to fit; explicit device-font fallbacks with an English fallback when no readable font draws the language. `test_i18n.gd` added to CI; iOS simulator checked in 15 languages.
