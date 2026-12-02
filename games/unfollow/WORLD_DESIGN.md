# UNFOLLOW — A World Worth Walking
Status: long-term design direction recorded 2026-12-02 after the founder raised country/world-scale maps. Proposed, not shipped or validated.

## Product promise
Start alone in Bangkok. Walk wherever the road takes you. Gather a temporary crowd, negotiate the tension between reach and freedom, and let people return to their own lives. Over many optional walks, explore a connected country and eventually a world. The memorable feeling is freedom of movement and release, not the size of the world file or the number of followers.

## Three scales
| Layer | Player experience | Technical boundary |
|---|---|---|
| Street | One-thumb crowd strategy, meaningful paths, local attention hazards, gathering places | Active orthographic 3D chunk; bounded NPC pool |
| Country | Branching journey through city neighborhoods, outskirts, villages, rice fields, mountains, rivers and coastal roads | Connected authored road graph with seeded modular chunks; camera follows the walker |
| World | Choose the next country and discover its local architecture, sounds, ordinary life and different attention pressures | Compact offline journey map linking regional routes; no 1:1 planet simulation |
Bangkok night market remains the tutorial/test location. Proposed first journey: Bangkok streets → riverside → outskirts → countryside → a northern village. These are fictionalized, culturally reviewed settings; no exact geography claim. Future countries and specific cities are hypotheses, not release commitments.

## Make distance matter
Urban shortcut: high attention, denser conversion, higher pressure. Quiet detour: fewer people, safer travel, different sights. Small gathering places accept small groups; larger destinations require commitment and can accept more, with partial release where capacity is limited. Avoid every route becoming a recolored rectangle. Landmark placement, travel time, encounter density and visible choices must differ. Preserve the ability to walk alone or end freely; no followers, coins, spiritual ranks, stamina purchases or mandatory streaks gate travel. Arrival and exploration can progress independently of tactical success.
A larger map needs save/resume at safe route nodes, readable upcoming branch choices, camera follow, chunk transitions, world continuity, and sensible travel-time compression. Preserve freed NPC independence. When leaving a region, persist coarse local outcomes rather than transporting a crowd indefinitely. Decide how to resolve temporary followers at transitions and test before shipping; default hypothesis is a voluntary release/ordinary separation at rest points. No pressure while offline. End walks without forfeiting travel progress. Offer gentle pace and low-effects mode; don't require long uninterrupted sessions.

## Engineering direction (future, not implemented)
Use logical world coordinates independent of screen coordinates; ray-pick the ground via the moving orthographic camera. Make routes data-driven (stable region, chunk, site and encounter IDs, walkable graph/geometry, entry/exit points, seeds, art kit, hazard definitions). Stream a small bounded neighborhood ahead/behind the player; reuse MultiMesh batches and NPC arrays, pool/evict actors safely and save visited-region summaries rather than simulating the whole world. Do not generate unbounded per-person nodes. Cross-chunk path continuity, deterministic hazard placement, load/unload, memory plateau, save versioning and interrupted-save recovery are acceptance tests. Keep current offline-first and privacy guarantees. Use original assets and licensed/culturally reviewed local motifs; no real religious figure likeness or sacred site as a target.

## Evidence-gated delivery
1. Current 60 s Bangkok route variant D vs A/B/C: observe whether path decisions, partial release and anticipation actually improve voluntary replay. A remains the production/control default. Do not scale content to mask weak game feel.
2. Minimal scroll/stream spike: connect three distinct playable chunks (market, riverside, quiet outskirts), with one branching route and persistent visited-node checkpoint. Compare against same core loop on one screen; test route readability, walking pleasure, camera/touch accuracy, release feedback, real-device frame time and memory. No full country.
3. Only if players want to continue beyond the slice, grow one fictional Thai journey with several distinct biomes, landmarks and meaningful detours. Use short sessions and resumable journeys.
4. Expand country/world map chapters only after repeatable player preference, validated distribution and sustainable art/content costs. Each new region must change the feeling or decisions, not simply add area.
Predeclare test design: compare D to A/B/C on same seeds with five initial observed sessions, then 30 independent adult sessions and replay gates in VALIDATION.md. For the three-chunk spike, propose >=50% of players voluntarily continue to the next chunk after first meaningful release; compare journey preference and clarity against single screen; record uncertainty, age bands and no-coaching observations. These are experimental decision thresholds, not benchmarks. Stop or shrink if walking between interesting moments becomes tedious, routes become harder to understand, performance/memory misses device budgets or replay does not improve. No evidence that a country/world map itself increases demand yet.

**North star:** the smallest playable unit must create an unmistakably original feeling. The world can be immense because that unit works, not instead of making it work.
