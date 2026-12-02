# Mechanics contract — proposed after graybox
Read DESIGN.md for current core and README for actual implemented scope. All numbers below are experimental tuning starts, not observed optimal values.
## Player journey
0–3s: drag to walk, one obvious pursuer. 3–10s: first screen switches off; visual and audio feedback. 10–20s: followers widen quiet field and increase pressure. 20–30s: release opens a visible path; NPCs choose independent destinations. No text wall. 30–60s: player independently repeats the loop. Future run length 3–5 min, then test 10 min only if desired.
## State machine
Distracted (world activity) -> Obsessed (pursuit) -> Following (quieted) -> Free (independent). Graybox merges first two into SEEK. Exposure requires proximity for 0.6s; outside radius exposure decays. Released agents must never reconvert within a run. A future boss may interrupt following before release, but cannot undo freedom. Model owns transitions. Rendering observes them.
## Pressure and agency
Current radius = min(164, 58 + 9*sqrt(followers)); pressure grows up to 9 units per second with followers (gentle pace reduces gain) and caps at 100; spawn interval decreases from .50s to .15s. Pressure scales movement down toward 48% of normal speed. Local pursuit range is 285 + 2*pressure; distant NPCs drift. Release zeroes pressure, clears follower count, shrinks radius and assigns independent destinations. At 100 pressure, temporary followers scatter with a recovery cooldown; freed people are unaffected. No boss or terrain obstacles yet. Constants are experiments, not optimized.
Prototype variants: A manual release anytime; B safe release zones; C automatic gradual release. Compare equal seeds and encounter schedules. Prevent dominant release spam with spatial tradeoffs rather than forced cooldown if possible. Test no explicit score versus neutral session summary. Never label a person a trophy or track lifetime spiritual rank.
Future risk: holding longer widens reach but attracts more disruption; releasing frees mobility and reduces pressure. Introduce recoverable local disruption before irreversible loss. If failure is required, define it as ending the walk, not punishing moral impurity. Always allow pause/exit. No real-world ascetic benefits implied.
## Build cards (not implemented)
| Card | Sacrifice | Benefit hypothesis | Counterplay |
|---|---|---|---|
| Offline | Minimap | Less digital distraction | Read street landmarks |
| Light pack | Carry capacity | Faster movement | Fewer tactical options |
| Anonymity | Reach | Slower attention buildup | Smaller waves |
| No cash | Shop access | Less ad attraction | Route planning |
| Barefoot | Rough-ground speed | Larger radius | Choose smoother route |
| Solitude | Crowd leverage | Low pressure | Rebuild influence |
Select at most one card per milestone; cards are fictional rules, not a simulation of religious merit. Test without cards first. Do not add a fake choice whose benefit always outweighs cost.
## Opponents (later)
Influencer: attention lure with clearly telegraphed radius. Broadcaster: moving noise zone. Impostor: competing route signal. Algorithm: predictable adaptive pattern with visible warning. Outrage mob: temporary blocked path, avoid caricature. Ego: optional end-of-run temptation to retain crowd rather than an enemy to kill. Only one boss in first polished district; test readable warning, dodge, recovery and sound-off play.
## Feedback
Conversion: crisp screen-off animation, soft expanding wave, distinctive silhouette, subtle optional haptic. Release: wide ripple, opening space, people branching to distinct destinations, soundtrack resolves. No flashing or sensory overload required. Aim for readable action at small screen size. Camera follows smoothly; no mandatory zoom, camera shake or rapid input.
## Edge cases and tests
Empty release idempotent; never double-count freed; reset restores seed/state; arrays aligned; cap never exceeded; identical seed/input produce identical model state within same build; pause freezes model; input cancels on focus loss; UI touches do not move character; touch release outside viewport clears drag. Test zero distance, boundaries, capped crowd, long run, restart and device interruption. Current tests cover only a subset; do not claim remaining cases pass.

## Current release rhythm (supersedes earlier prototype tuning)
Manual release remains available with any nonempty crowd; after release a two-second recovery contracts the radius from 45% back to normal and prevents new conversions. This creates time to walk instead of repeatedly tapping. The restriction is a tuning hypothesis, not evidence of fun. Released agents walk to one of four community locations and stop; each arrival is counted exactly once for environmental lighting. Pause permits ending early. Neither voluntary ending nor overload can undo freed people.

## Variant D — tactical routes (2026-12-02)
Founder-approved exploration of a nonviolent crowd-management roguelite. Current implementation: one 60-second Bangkok street, four one-use release sites (café 4–10, park 10–20, market 16–32, square 24–48), 75 logical pixel activation radius, and seeded attention hazards (livestream +4, drone +6, ads +3 pressure/sec; additive where overlapping and only while followers exist). Retaining followers expands quiet field but increases pressure and slows walking. Releasing at a site frees up to its capacity, sends those people to that community, and scales pressure by remaining/original group size. A completed site cannot be used again during that walk. Two-second conversion recovery still applies. Overload scatters the temporary crowd; people already freed stay free. Ending the walk still frees all remaining followers per D015; guided deliveries and sites completed are separate from people freed at the end. This prevents ending the run from granting route credit. Site thresholds, cap, hazards, and risk/reward are unvalidated tuning hypotheses, not permanent product rules. The original variants A (default), B and C remain intact. D is selected via `-- variant=D` or Web `?variant=D`; local opt-in logging only. For country/world extension see WORLD_DESIGN.md.
