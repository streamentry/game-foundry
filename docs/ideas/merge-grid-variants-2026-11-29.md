# Ten merge-grid variants that break the corner strategy (2026-11-29)

**Status:** founder-directed research prototypes, `GF-101`–`GF-110`. These are **hypotheses**, not production approvals. No search demand, age fit, retention or virality has been measured. The "why it hits" claims in the founder brief are hypotheses to falsify, not findings.

**Source:** founder brief of 2026-11-29. The brief pitched each idea against a current entertainment franchise. **Every franchise, character, place, brand and product name was removed** before any code was written (see §1). The mechanics are generic and the names, art, copy and rules text are original.

## 0. Problem statement

The classic sliding-merge number puzzle has a dominant strategy: park the biggest tile in a corner and alternate two directions. Once a player finds that strategy, every run plays the same way. Each variant below changes the grid's rules so the corner strategy no longer works, without adding real-time pressure. All ten are **turn-based**: nothing moves unless the player moves.

**Shared hypothesis for adults 40+ (`age fit not validated`):** a familiar swipe-to-merge loop with one new rule that you can explain in a sentence feels fresh, not confusing. **Cheapest falsification:** five adults aged 40+ play each prototype for 5 minutes without help. If fewer than 3 of 5 can say the new rule in their own words, or fewer than 3 of 5 want another run, park that variant.

**Apple 4.3 / portfolio caution:** ten separate merge apps would look like mass-produced variants. Playtest all ten first, then ship at most the two or three that win, or one "merge lab" app. Never submit all ten.

## 1. Trademark and franchise scrub

Rules that apply to all ten:

- Never use the term "2048" or any other game's name in a title, store listing, keyword field or in-game text. The genre is "sliding merge puzzle".
- No real franchise, film, studio, character, place or product names. No parody names that point at one (e.g. a fictional Florida that copies a game's map).
- No imitation of trade dress: no pastel-neon crime-sim look, no monster silhouettes that resemble a famous kaiju, no film-review site layout, no fantasy-kingdom crest.
- Run a USPTO/EUIPO clearance search on every **public** name before a store submission. The working titles below have **not** been cleared yet.

| # | Founder brief title | Removed references | Working title | Slug |
| --- | --- | --- | --- | --- |
| 1 | Wanted Level: Leonida | a crime game franchise, its state and city, its two leads | **Heat Run** | `heat-run` |
| 2 | Incursion Grid | superhero film titles, a multiverse term | **Twin Frames** | `twin-frames` |
| 3 | Slop Filter | none (renamed for tone) | **Made by Hand** | `made-by-hand` |
| 4 | Kaiju Fallout | a monster franchise and its creatures, a studio term | **Stomplands** | `stomplands` |
| 5 | The Director's Cut | a film-review site, "Final Cut" (software trademark) | **Cutting Room** | `cutting-room` |
| 6 | Hyrule Chemistry | a fantasy kingdom, two adventure game franchises | **Spark & Ore** | `spark-and-ore` |
| 7 | Orbit Decay | none | **Orbit Decay** | `orbit-decay` |
| 8 | Gridlock 2029 | "Rush Hour" (puzzle trademark) avoided | **Right of Way** | `right-of-way` |
| 9 | Dopamine Half-Life | "Half-Life" (game trademark), a book title | **Attention Span** | `attention-span` |
| 10 | Monsoon & Arcology | none | **Monsoon Arcology** | `monsoon-arcology` |

Names also checked against known games: "Double Exposure" (an existing adventure game subtitle) and "Behemoth" (a game studio's mark) were considered and rejected.

## 2. Shared engineering contract (every game)

- Standalone Godot 4.7.2 project in `games/<slug>/`, GDScript, GL Compatibility, portrait 414×896, `canvas_items` stretch, matching the existing catalog's `project.godot`.
- **Pure rules** in `scripts/rules.gd` (`extends RefCounted`, static functions, no Node access). The board state is a plain Dictionary that survives JSON (ints, strings, arrays only).
- **Deterministic randomness:** a 32-bit xorshift PRNG stored as an int in the state (`rng`). The same seed and the same moves always give the same game. Undo restores the RNG too, so undoing cannot reroll a spawn.
- **Move API:** `Rules.new_game(seed:int, options:Dictionary) -> Dictionary` and `Rules.apply_move(state, move) -> Dictionary` return a **new** state and never change the input (immutability). A move that changes nothing returns an identical state with `changed=false`, and nothing spawns.
- **Game over** only when no legal move changes the board.
- Versioned local JSON in `user://<slug>_v1.json`, atomic temp-and-rename write, with full validation on load. Corrupt or tampered data falls back to a fresh game and never crashes.
- **Input:** swipe (minimum 40 px, dominant axis) **and** four on-screen arrow buttons (≥ 48 px) **and** keyboard arrows/WASD. A swipe is never the only way to play. Taps where the design needs them.
- **Accessibility:** text ≥ 16 px; tile labels use **name + glyph + tier number**, never color alone; contrast ≥ 4.5:1 for text; Reduce-motion toggle; unlimited Undo; Restart behind a confirm; a "How to play" panel that explains the rule in plain words. No timers, ads, accounts, analytics or network.
- **Safe area:** vendor `scripts/safe_area.gd` from `games/sliding-tiles` unchanged.
- **Tests** (headless, `extends SceneTree`, exit code 0/1): `test_rules.gd` (every rule in the spec, including edge cases and the immutability and determinism guarantees), `test_progress.gd` (save/load round trip, rejection of tampered data), `test_scene.gd` (scene builds, a move through the UI updates the board), `test_safe_area.gd` (copied). Optional `test_sim.gd`: 200 seeded random-policy games end without errors or invalid states.
- **Docs:** a `README.md` with run and test commands, research status and the strongest criticism; a `DESIGN.md` covering every field that the root `DESIGN.md` requires; original `icon.png` 1024×1024 drawn by a script (no stock or AI art).
- Files stay under 800 lines; functions under ~50 lines.

## 3. Game specs

Tiers are 1-based. Unless a game says otherwise, a tile's value is `2^tier` and a merge adds the new tile's value to the score. "Slide" means the standard row/column compaction: each tile moves as far as it can in the swipe direction, and each tile can merge at most once per move, with the cells nearest the leading edge processed first.

### 3.1 Heat Run (`GF-101`): your success makes the board hostile

A comic caper set in the fictional harbour town of **Port Saltmere**. The tone is light: nobody gets hurt, and getting caught only knocks a job down a level.

- **Board** 4×4. **Crime tiers:** 1 Petty Theft (renamed from Pickpocket so it fits a tile at 16 px), 2 Smash & Grab, 3 Joyride, 4 Boost Car, 5 Jewel Job, 6 Armored Van, 7 Vault Heist, 8 Big Score (no merge beyond 8).
- **Heat:** a merge that creates tier ≥ 4 adds `tier − 3` heat. When heat ≥ 5, subtract 5 and spawn one **Patrol** in a random empty cell. Heat drops by 1 after every 8 moves in a row without a tier ≥ 4 merge. Show heat as a 0–5 meter with a number.
- **Patrol** (no tier) does not slide with the swipe and blocks like a wall. After the slide, each Patrol (in reading order) takes **one step opposite to the swipe direction**. If the target is empty, it moves there. If the target is a crime tile, it **busts** that tile: the tile drops 2 tiers (tier ≤ 2 is removed) and the Patrol stays put. A wall, another Patrol or a special tile blocks it.
- **Getaway Car** (special, spawns at 8% while any Patrol exists): when a slide drives it into a Patrol, both are removed and the player scores 50.
- **Driver** and **Planner** (specials, 4% each while heat ≥ 3): when they collide in a slide they form a **Crew**, which immediately removes every Patrol in its row, scores 100 per Patrol, then leaves the board.
- **Spawns** otherwise: Petty Theft 90%, Smash & Grab 10%.
- **Breaks the corner:** Patrols walk against your swipe, so the two-direction corner habit feeds your best tile to them.

### 3.2 Twin Frames (`GF-102`): two exposures, one coordinate

Two 4×4 frames, **A** and **B**, shown one above the other in portrait.

- **Light tiers:** 1 Pinhole, 2 Glint, 3 Flare, 4 Halo, 5 Prism, 6 Aurora, 7 Eclipse, 8 Supernova.
- **Swipe:** both frames slide the same way at the same time. Equal tiles in the **same** frame **do not merge**; they just bump.
- **Expose (tap):** tapping a coordinate where A and B hold the **same tier** merges them. The **stronger** frame (higher sum of tiers, ties go to A) gets tier + 1 at that cell. The **weaker** frame loses its tile there, and also its lowest-tier orthogonal neighbour of that cell (ties broken N, E, S, W). Score is the value of the new tile. An expose costs no move and spawns nothing.
- **Spawns:** after each changing swipe, one tile appears in a random empty cell, alternating A, B, A, …: Pinhole 90%, Glint 10%. If the target frame is full, it goes into the other one.
- **Matches are highlighted** with a ring and a link mark on both cells (shape, not just color).
- **Game over:** no swipe changes either frame and no match is available.
- **Breaks the corner:** merges depend on aligning two boards, so you cannot build one corner chain.

### 3.3 Made by Hand (`GF-103`): spot the fake before you merge it

- **Real tiers:** 1 Sketch, 2 Zine, 3 Mixtape, 4 Short Film, 5 Indie Film, 6 Exhibition, 7 Masterpiece.
- **Slop:** every 3rd changing move, the spawn is a **Slop** tile that copies a real tier 1–3 (its `mimic` tier; random, weighted toward tiers on the board). It looks like a real tile but has tells: slightly off hue, a warped glyph and a tiny extra stroke (an "extra finger").
- **Merging:** tiles merge when their *shown* tiers are equal.
  - Real + Real → next real tier.
  - Real + Slop → **Engagement Bait**, which never moves or merges. It clogs that cell for the rest of the run (it scores −20).
  - Slop + Slop (any mimic tiers that meet) → **Bloat**. Bloat slides but never merges. If a Bloat already touches the edge you swipe toward, it is pushed off the board (+30).
- **Tell strength** setting: *Subtle* (default), *Clear* (stronger tells), *Labeled* (an "AI?" badge). The game must stay fair at every level, and no tell may rely on color alone.
- **Spawns** otherwise: Sketch 90%, Zine 10%.
- **Breaks the corner:** fast muscle-memory swiping merges fakes into Bait, so you have to look before you swipe.

### 3.4 Stomplands (`GF-104`): your giant crushes your own city

- **Board** 5×5. **Buildings** (1×1): 1 Hut, 2 Suburb, 3 Downtown, 4 Tower, 5 Skyscraper.
- **Hatch:** merging two Skyscrapers creates the player's **Giant** (2×2), anchored at `(min(r,3), min(c,3))`. The buildings under its footprint are absorbed for points. Only one player Giant at a time; while one exists, Skyscraper + Skyscraper bumps instead. The Giant starts at **power 3**.
- **Turn order:** (1) buildings and Rubble slide, with Giants acting as walls; (2) the player Giant steps 1 cell in the swipe direction; (3) each wild Giant steps 1 cell toward the player's highest building (row axis first).
- **Giant step:** a Giant cannot step into a wall, Rubble or another Giant's cells. Buildings in the 2 cells it enters are **crushed**: they turn into **Rubble** in the 2 cells it just left. Each Skyscraper the player Giant crushes adds +1 power.
- **Rubble** slides but does not merge with buildings. Rubble + Rubble removes both (+10).
- **Wild Giants:** from the 25th move after the first hatch, and every 25 moves after that, a wild Giant enters on a random edge where 2×2 is empty (if none is free, retry next move). Its power is `3 + wild giants defeated`. When the player Giant steps into a wild Giant, the higher power wins: the loser is removed, and the winner loses half the loser's power (rounded down) and scores 200 × the loser's power. A tie bounces both and costs each 1 power. Losing your Giant does not end the run.
- **Spawns:** Hut 90%, Suburb 10%.
- **Breaks the corner:** the giant is a piece you must steer, and every step it takes trades city for power.

### 3.5 Cutting Room (`GF-105`): merge story beats into a film

The 4×4 board is a film timeline: rows are **Acts I–IV**, columns are **Beats 1–4**.

- **Base beats** (spawned): Setup, Payoff, Hero, Flaw, Chase, Explosion, Romance, Rival, Mystery, Clue.
- **Montage** (added 2026-11-29 after the board clogged in simulation; the greedy median was 29 moves): two **identical base beats** merge into a **Montage** (+5). Montage + Montage cuts to black: both are removed (+5). A Montage never combines with anything else, has no genre tags, and is not a loose thread.
- **Recipes** (unordered pairs; any other pair, including two identical non-base tiles, bumps):
  - Tier 2: Setup + Payoff → Plot Twist · Hero + Flaw → Character Arc · Chase + Explosion → Set Piece · Romance + Rival → Love Triangle · Mystery + Clue → Reveal
  - Tier 3: Plot Twist + Reveal → Mind-Bender · Character Arc + Love Triangle → Heartbreaker · Set Piece + Character Arc → Showdown · Plot Twist + Set Piece → Cliffhanger
  - Tier 4: Mind-Bender + Heartbreaker → Cult Classic · Showdown + Cliffhanger → Blockbuster
  - Tier 5: Cult Classic + Blockbuster → Masterpiece
- **Score:** tier 2 = 10, tier 3 = 40, tier 4 = 160, tier 5 = 640.
- **Spawns:** 50% of the time, the partner of a random unpaired base beat on the board; otherwise a uniformly random base beat. Always shown with name and icon.
- **Wrap (end of run):** when no move changes the board, generate a **poster** from what is left. The **genre** is the top two of Action / Drama / Romance / Mystery / Thriller, counted from each tile's tags. The **title** comes from original word lists, seeded deterministically by the final board. The **critic rating** of 1–5 stars is `clamp(1 + craft/150 − loose_threads/4, 1, 5)`, where craft is the run score and loose threads are base beats whose recipe partner is not on the final board. Example: "*Midnight Payoff* · Action Romance · ★★☆☆☆".
- **Share** copies a plain-text poster to the clipboard. There is no network, no image upload and no account.
- **Breaks the corner:** pairs are different tiles, so there is no single value to stack.

### 3.6 Spark & Ore (`GF-106`): elements react instead of adding up

- **Base elements** (spawned, uniform): Wood, Iron, Fire, Water, Lightning. Two identical base elements bump.
- **Reactions** when two tiles meet in a slide (unordered pairs, applied at the merge cell):
  - Wood + Fire → **Charcoal** (4). Then **ignition**: every Wood orthogonally next to the result turns into Fire (one step only, no chain within the move).
  - Water + Fire → **Steam** (2). Steam disappears at the end of the next move.
  - Water + Lightning → **Shock** (6). It removes all Water orthogonally next to it, then disappears.
  - Iron + Fire → **Steel** (8).
  - Iron + Lightning → **Lodestone** (8). On the **next** changing swipe, every Iron and Steel in the Lodestone's row and column slides toward the Lodestone instead of the swipe direction, and everything else follows the swipe. After that swipe, the Lodestone turns into Steel.
  - Wood + Water → **Sapling** (2). It becomes Wood after 3 moves.
- **Forge ladder** (crafted goods): Steel + Charcoal → Tool (16). Then identical goods merge up: Tool → Machine (32) → Engine (64) → Airship (128) → Wonder (256).
- **Breaks the corner:** results depend on *which* tiles meet, and the Lodestone overrides your swipe.

### 3.7 Orbit Decay (`GF-107`): no walls, no corners

A polar board around a planet: **3 rings** (0 = low, 2 = high) × **8 sectors**, 24 cells.

- **Tiers:** 1 CubeSat, 2 MicroSat, 3 Relay, 4 Telescope, 5 Station, 6 Depot, 7 Lunar Gate, 8 Deep Gate.
- **Left/Right (orbit):** each ring rotates by its orbital speed: ring 0 by 2 sectors, ring 1 by 1, ring 2 by 0 (lower orbits are faster). Left is counter-clockwise. A rotation changes how the rings line up, and the move counts if any tile changes cell.
- **Up/Down (thrust):** every tile moves outward (Up) or inward (Down) along its sector, as far as empty cells allow, with merges applied standard-slide style along the 3-cell radial line.
- **Kessler collision:** if a moving tile of tier ≥ 4 crossed at least one empty ring and then hits a *different* tier ≥ 4 tile, both shatter. Their two cells become **Debris**, and 2 more Debris appear in random empty cells (4 in total).
- **Debris** never merges. After each move, each Debris drifts 1 sector clockwise. If it drifts into a tile of tier ≤ 2, it destroys that tile; anything else blocks it.
- **Laser Broom** (special, 8% of spawns while Debris exists): when it moves into Debris, it clears every Debris in that ring and is used up.
- **Spawns** (launches) go into a random empty ring-0 cell, or ring 1 if ring 0 is full: CubeSat 90%, MicroSat 10%.
- **Fuel and game over** (balance pass, 2026-11-29): on a **full** board the rings jam. A rotation there costs **1 fuel** and is refused at 0 fuel. The tank holds **2**, and any move with a merge refuels 1. Rotations on a board with space cost nothing. The game ends when the board is full, no thrust changes it, and no turn within the remaining fuel leads to a change (including debris drift after the turn).
  - *History:* the first rule (game over only when no alignment allowed a thrust) never ended under simulation, because rotating a full board was free. A one-ply greedy player then survived to the cap in 194 of 200 games. Space-junk arrivals made play easier, since drifting debris frees space, and a hard jam made greedy play no better than random (57 vs 62). Over seeds 1000–1059, a fuel tank of 1 gave a greedy median of 135, 2 gave 410, and 3 gave 521 with 5/60 capped. Shipped with a tank of 2: greedy median 424 and random 74 over 200 seeds, none capped.
- **Breaks the corner:** the board is a loop with no corners, and the rings drift apart at different speeds.

### 3.8 Right of Way (`GF-108`): every vehicle has one axis

- **Board** 4×4. **Vehicle tiers:** 1 Scooter, 2 E-Bike, 3 Robotaxi, 4 Shuttle, 5 Delivery Van, 6 Tram, 7 Hyper-Bus, 8 Transit Hub.
- **Axis:** each vehicle is **H** (moves only left/right), **V** (only up/down) or **Free** (both). A spawn is H or V with equal chance. A vehicle off its axis does not move and acts as a wall for that swipe.
- **Merge:** equal tiers merge regardless of axis. The result keeps the axis of the tile that was already in place.
- **Override** (special, 6% of spawns): a vehicle that slides into an Override uses it up and becomes **Free**.
- **Roundabout:** one fixed board cell, chosen at game start from the 4 centre cells. Tiles slide over it as if it were empty. A vehicle that **ends** its move on the Roundabout flips its axis (H↔V; Free stays Free).
- Arrows on every tile show the axis as a glyph, not just a color.
- **Spawns:** Scooter 85%, E-Bike 9%, Override 6%.
- **Breaks the corner:** half the board refuses each swipe direction.

### 3.9 Attention Span (`GF-109`): turn fleeting noise into lasting focus

- **Tiers:** 1 Clip, 2 Meme, 3 Hot Take (**noise**); 4 Thread; 5 Essay, 6 Book, 7 Long Read, 8 Deep Focus (**focus**).
- **Decay:** each noise tile carries a countdown, 4 by default (6 on the *Gentle* pace setting). Every changing move takes 1 off each countdown. At 0 the tile rots into **Doomscroll**, a fixed block that never moves or merges. A newly merged or spawned noise tile starts with a full countdown.
- **Aura:** a focus tile (tier ≥ 5) stops the countdown on its orthogonal neighbours.
- **Clearing:** creating a focus tile removes every Doomscroll orthogonally next to the new tile (+25 each).
- The countdown is shown as **pips plus a number** on the tile.
- **Spawns:** Clip 90%, Meme 10%.
- **Breaks the corner:** slow corner play lets noise rot, so you have to work across the whole board.

### 3.10 Monsoon Arcology (`GF-110`): the climate rewrites the rules

- **Growth tiers:** 1 Seed, 2 Sprout, 3 Shrub, 4 Sapling, 5 Grove, 6 Orchard, 7 Terrace Farm, 8 Greenhouse, 9 Vertical Farm, 10 Arcology, 11 Living City (no merge beyond 11). Reaching Arcology is the **win**, and the player can keep growing afterwards.
- **Water** tiles slide like plants. Water + Water → Water (+4, frees a cell). Water never merges with plants.
- **Climate cycle:** every 15 changing moves the season advances through Temperate → Heatwave → Monsoon → Solar Bloom → Temperate…, starting with Temperate. The HUD always shows a **forecast**: the next season's name and the number of moves until it arrives.
  - **Temperate:** standard rules.
  - **Heatwave:** after each move, every plant in the **top row** below tier 7 wilts 1 tier (a Seed dies) unless it touches Water orthogonally.
  - **Monsoon:** a **Down** swipe causes a mudslide. The board slides down and merges, then every Seed directly below a tile of tier ≥ 3 is crushed, then the board slides down and merges a second time. Water spawns twice as often.
  - **Solar Bloom:** merges skip a tier (`t + t → t + 2`, capped at 11).
- **Spawns:** Seed 80%, Sprout 10%, Water 10% (Monsoon: 70 / 10 / 20).
- **Breaks the corner:** each season punishes a different habit, so a fixed pattern fails within 15 moves.

## 4. Evidence status and stop rules

| Field | Status |
| --- | --- |
| Search demand (any market) | `unknown`, not measured |
| Adults 40+ fit (any age band) | `age fit not validated` |
| Retention / virality / sharing | `unknown` |
| Trademark clearance of working titles | `not run` |

**Stop rule per variant:** park it if, in the 5-player test, fewer than 3 of 5 adults aged 40+ can explain its rule or want another run, or if a 200-game seeded simulation shows a median run under 30 moves (too punishing) or no use of the new rule.
