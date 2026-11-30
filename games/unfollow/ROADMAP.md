# Evidence-gated roadmap
Status 2026-11-29: previous 2D Bangkok build 9b64a910 passed both CI workflows. Founder explicitly requested one-street 3D implementation before player validation; renderer source implemented, new checks pending. No device or player evidence. See IMPLEMENTATION.md. Each gate is sequential unless independent; stop expanding when a gate fails.
| Gate | Deliverable | Evidence required |
|---|---|---|
| M0 | Graybox | Headless import + rule tests + runtime smoke; fix input defects |
| M1 | Proof of fun | Five observed usability sessions; compare release variants; 30 independent adult sessions, predeclared replay gates in VALIDATION.md |
| M2 | 2.5D vertical slice | One street, actual orthographic 3D, original art/audio, release feedback, physical iOS and Android profiling; no full city |
| M3 | Replay depth | One boss and limited build tradeoffs only if they improve replay against core control |
| M4 | Distribution | Three honest clips, matched control, market-specific evidence, no spend without approval |
| M5 | Production decision | Fun + distribution + plausible economics + name/rights/privacy/device checks |
| M6 | Expansion | Repeatable content economics and evidence of demand; no automatic city roadmap |
## Immediate backlog
P0 run existing commands and record exact engine/build/exit status. P0 inspect touch input and release behavior, fix any compile/runtime errors. P0 play five sessions without coaching. P1 test alternative release and feedback, benchmark realistic crowd load. P1 define accessible controls and pause. P2 inspect the founder-requested orthographic 3D renderer and verify on-device readability and performance; do not expand district or add content without player evidence. P3 one boss, then clips. Do not expand scope to make a failed mechanic look better.
## Kill criteria
If people do not voluntarily replay, diagnose movement/feedback/meaningful choice, change one dimension and retest. Stop after second failed core variant. If acquisition loses across all three markets with adequate sample, do not scale; reassess positioning or stop. If Godot misses actual device frame budget after profiling, compare bounded Unity spike before switching. No switch based on AI training-data speculation.
## Definition of done for AI agents
Small reviewable diff; acceptance criteria and strongest counterargument; deterministic tests; engine import and smoke; screenshots/capture for visual changes; human review where needed; record failures and unknowns. No claim of completion solely because code exists. No new dependency, external spend, store submission or merge authorization inferred from this roadmap.
