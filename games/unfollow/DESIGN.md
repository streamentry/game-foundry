# UNFOLLOW — game design v0.1

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Promise
Everyone wants to follow you. Your goal is to set them free. A nonviolent reverse horde-survivor, not a spiritual attainment simulator. Inspired by open-world freedom and renunciation; all characters and brands fictional. Primary Foundry audience 40+; broader adult appeal is a separate hypothesis.

## First 30 seconds
0–5: walk through neon street; a pursuer lights up. 5–15: proximity quiets screens with a soft wave and sound contrast. 15–30: crowd grows, pressure rises, player chooses to release it; people visibly peel away. No tutorial wall. One finger, no mandatory fast gestures; adjustable speed and reduced effects before device testing.

## Rules
Distracted NPCs pursue; sustained exposure to quiet radius converts them to followers. Followers expand radius but increase attention pressure. Release at any time: freed NPCs leave independently, pressure falls, radius shrinks. They cannot rejoin. A release is irreversible. Current slice uses local pursuit, a shared exposure threshold, pressure-based spawning and slowdown. Full pressure scatters temporary followers, with recovery; freed people remain free. Released NPCs choose one of four destinations. Session ends after 60 seconds; test 3–5 minutes only if justified. No death, combat or permanent loss. Compare manual release with alternative release rules before expanding.

## Local playtest events
Facilitator-only and opt-in: events are written only when a facilitator starts the build with `log=1`, stay on the device in `user://unfollow_events.jsonl`, are never sent anywhere, and are off in normal play.

Every row carries `event`, `build`, `variant`, `age_band`, `session`, `seed`, `elapsed` and `unix_time`; the extra fields below are added to that row.

| event | when it fires | extra fields |
| --- | --- | --- |
| `session_started` | the first input starts a walk | none |
| `first_conversion` | the first person joins the following crowd in a walk | none |
| `first_release` | the first release in a walk (a manual release, or a variant C drift-off) | `freed` |
| `site_release` | a route release at a gathering place (variant D only) | `site`, `count`, `remaining`, `pressure` |
| `run_ended` | the walk ends by time or by finishing | `freed`, `freed_at_end`, `releases`, `overloads`, `conversions`, `peels`, `ended_early`, `npcs`, `gentle`, `reduced_effects`, `delivered`, `sites_completed`, `peak_followers`, `hazard_seconds` |
| `replay_requested` | a new run starts after a previous walk | `after_end` |

## Settings, journey and feel (2026-12-12)
- **Remembered choices:** pace, effects and sound are saved to `user://unfollow_local.cfg` (`local_store.gd`) when toggled and restored at launch. A missing or corrupt file falls back to defaults. Only a real game run writes; test scripts never touch the player's file.
- **All-walks total:** the end card adds "Across all your walks: N", the running count of people let go, added once per finished walk. It never resets or decreases and is not a high score.
- **Attention by shape:** a paper notch marks 72 % on the Attention bar (`Crowd.HIGH_PRESSURE`, the same threshold as the "Attention is high" prompt), and the fill past it is hatched, so the warning does not rely on colour. Static, so reduced effects changes nothing.
- **Haptic:** one 25 ms vibration on a successful Let go, mobile only, skipped when effects are reduced. No vibration on conversion, overload or buttons. Android declares the VIBRATE permission.

## Builds (hypotheses, not implemented)
Choose one tradeoff per milestone: no phone (no minimap / less noise), no money (no shops / less ad attraction), barefoot (terrain speed cost / stronger radius), no baggage (less capacity / speed), anonymity (less reach / slower viral pressure). Never claim these produce real-world spiritual benefits.
Bosses: broadcaster creates moving attention zones; impostor splits followers; algorithm adapts routes. Ego is a design metaphor, not a diagnosis. Do not implement bosses before core loop passes.

## Art and sound
Active direction: true orthographic 3D, original stylized Bangkok-inspired modular streets, instanced character silhouettes, stylized wet-road highlights and warmer lighting revealed by quiet. Visual quality is still subject to screenshot and device review. Palette: ink #16202B, neon coral #FF527D, cyan #58D6E8, quiet sage #B9D8AA, paper #F4E8D0. Distinguish states by shape as well as color. Phones are glowing squares; followers round silhouettes; freed people fan outward. No flashing, readable UI, independent volume and haptics toggles. Original audio transitions from urban noise to footsteps and ambient city sound. Test sound-off clarity. No sacred imagery as currency.
## App icon
Original abstract mark generated by `tools/make_icon.py` (Pillow; writes `icon.png` 1024 px, `icon_bg.png` and `icon_fg.png`). An ink field carries a thick, slightly uneven paper ring that reads as a hand-brushed circle, with a small sage dot at its centre. Four glowing phones in coral and cyan sit outside the ring, drifting toward the corners: the ring is the warm circle of ordinary life that grows as followers are released, and the phones are the attention being let go. No text, figures or religious shapes; the motif is legible at 60 px. Set as `config/icon` in `project.godot`.

## Scope
M0 first playable source and engineering checks; M1 proof of fun; M2 polished 2.5D street; M3 replay depth and one boss only if justified; M4 distribution experiment; M5 production decision; M6 expansion only after evidence. No multiplayer, LLM NPCs, open world, backend or paid SDK yet. Monetization hypothesis: free demo + one-time content purchase; no streaks, loot boxes, forced ads or manipulative notifications. Clip export explicitly opt-in; no recording real people or platform impersonation.

## Detailed specifications
See VISION.md, MECHANICS.md and ART_DIRECTION.md. ROADMAP.md supersedes the abbreviated milestone ordering above; DISTRIBUTION.md and VALIDATION.md govern market experiments. DECISIONS.md records rationale and open questions.

## Tactical route and journey direction
Variant D is a reversible, founder-requested crowd-strategy test: choose where to carry a growing group, take a quiet detour or a riskier route, and release at a gathering place with limited capacity. The loop should be enjoyable without the philosophical theme. The current one-screen experiment is the smallest tactical unit, not the final size of the world. Long-term country/world journeys are specified in [WORLD_DESIGN.md](WORLD_DESIGN.md); do not implement additional areas merely to compensate for weak core gameplay. A remains the default/control, and release timing and destination caps are hypotheses until real-player evidence supports them.
