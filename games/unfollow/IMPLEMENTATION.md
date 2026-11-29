# UNFOLLOW — implementation status
Date: 2026-11-29. Branch: unfollow/first-playable, PR #211.
Founder-approved north star: **The goal is not to build the biggest game AI can produce. It is to build the smallest game that creates an unmistakably original feeling — and then scale what players actually love.**

## Current slice
- One fictional, portrait 720x1280 street, 60-second session clock starts on first action.
- Touch/mouse target movement and desktop keyboard. Pause on application focus loss; pause menu supports gentle pace, reduced effects and sound toggle; settings persist during session only.
- Packed-array seeded model, local pursuit and distant drift, proximity-based exposure, temporary crowd, pressure-based slowdown/spawn, recoverable overload, voluntary release, independent destinations, no reconversion of freed NPCs.
- Visual response: active real 3D orthographic renderer (see 3D implementation entry below), with an independently testable simulation and 2D HUD.
- Minimal original synthesized audio cues and pressure-dependent background tone. No asset downloads, no telemetry, no ads, no account, no payment. No claims of health or spiritual benefit.
- Neutral end summary with replay. No moral score or leaderboard. No boss, build cards, open world, multiplayer or new cities.

## Tests
| Check | Evidence |
|---|---|
| Model regression | Authored: conversion threshold, radius, release and destination, idempotence, no reconversion, discovery, pressure slowdown, overload, bounds, cap, seed and clock |
| Scene regression | Authored: first action start, release availability and ripple, pause freeze, settings, end and replay |
| Local headless import/test/smoke | NOT RUN: Godot executable absent; download attempt blocked by DNS |
| GitHub Actions | Workflow added, execution result not asserted here; check latest PR checks |
| Web export / HTTP smoke | Configured in CI; result not asserted |
| Real browser, mobile builds and physical devices | NOT RUN |
| Real players and market | NOT RUN |

The 1,000 NPC limit is a data cap, not a tested performance claim. Code presence is not proof of compilation, visual quality, fun or readiness. Test all paths on the pinned engine, repair failures before merging, and record actual results. A successful export is not a public URL or App Store release.

## Next gate
Run the workflow. Then observe five people with no coaching, including intended age bands. Test whether the pressure/release decision feels meaningful or simply rewards frequent button taps. If it does not, change one core mechanic, not the amount of content. Compare against the protocol in VALIDATION.md. Founder explicitly requested the narrow 3D migration; do not add bosses or further production content until core feel is supported by evidence.

## Art direction update
Founder chose Bangkok for the first district on 2026-11-29. The existing procedural renderer remains generic; the new key art is concept reference only. See art/README.md for provenance and pending source-image import. No runtime art integration or new gameplay changes in this documentation pass.

## Bangkok playtest completion pass (2026-11-29)
Baseline e33be4684893ed5d1301ebc7071f1bddb73d8e6c: [UNFOLLOW Web Playtest](https://github.com/streamentry/game-foundry/actions/runs/46268984096) and Verify Foundry both completed successfully. Web artifact ID 15313870450 (expires 2026-12-06), not a hosted URL.
Latest source adds Bangkok-specific procedural shophouses, tuk-tuks, market stalls, lamps, wet reflections, walking animation, community arrival lighting, two-layer synthesized audio and a release chord. Release recovery contracts the quiet field and prevents immediate reconversion for two seconds; freed people settle at independent locations and arrivals are counted once. Pause offers a voluntary end, with a neutral recap and replay. Model and scene tests extended. Latest CI not yet asserted; no physical-device or human playtest. The key-art PNG is still not imported, and no actual 3D renderer, boss, or monetization was added. This is a complete bounded playtest design, not a commercially validated release.

## Orthographic 3D implementation (founder request, 2026-11-29)
The preceding 2D commit 9b64a9100447b02ff67b941062db4c215fe33a4a passed [UNFOLLOW Web Playtest](https://github.com/streamentry/game-foundry/actions/runs/46274032789) and [Verify Foundry](https://github.com/streamentry/game-foundry/actions/runs/46274032798). The new revision replaces the active 2D draw path with a true orthographic Camera3D and a dedicated viewport, without changing crowd.gd or the session rules. Added original 3D Bangkok environment, PBR-style wet-road shader (stylized light strips, not true reflections), directional static shadows, instanced crowd walk cycles and ground-plane conversion/release fields. UI remains 2D and pointer mapping preserves logical coordinates. Authored headless structural/projection/capacity tests and graphical screenshot CI. New checks are pending until separately confirmed; no local engine, physical phone profiling, screenshot art review or real players. The original poster binary remains pending. No commercial quality claim.
