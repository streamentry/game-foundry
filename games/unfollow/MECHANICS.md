# Mechanics contract — proposed after graybox
Read DESIGN.md for current core and README for actual implemented scope. All numbers below are experimental tuning starts, not observed optimal values.
## Player journey
0–3s: drag to walk, one obvious pursuer. 3–10s: first screen switches off; visual and audio feedback. 10–20s: followers widen quiet field and increase pressure. 20–30s: release opens a visible path; NPCs choose independent destinations. No text wall. 30–60s: player independently repeats the loop. Future run length 3–5 min, then test 10 min only if desired.
## State machine
Distracted (world activity) -> Obsessed (pursuit) -> Following (quieted) -> Free (independent). Graybox merges first two into SEEK. Exposure requires proximity for 0.6s; outside radius exposure decays. Released agents must never reconvert within a run. A future boss may interrupt following before release, but cannot undo freedom. Model owns transitions. Rendering observes them.
## Pressure and agency
Graybox radius = min(160, 55 + 8*sqrt(followers)); pressure grows with followers and caps at 100; spawn interval decreases from .65s to .12s. These constants reflect existing source, not final balance. Release currently zeroes pressure, clears follower count, shrinks radius and moves freed agents away. No loss condition, boss, terrain or actual NPC destinations yet.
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
