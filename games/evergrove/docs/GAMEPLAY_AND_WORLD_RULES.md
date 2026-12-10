# Evergrove — exact gameplay rules and systemic consequence boundary

**Authoritative code:** [PipeRules](../Assets/Scripts/Core/PipeRules.cs), [ReactiveWatercourses](../Assets/Scripts/Core/ReactiveWatercourses.cs), [WorldModel](../Assets/Scripts/Core/WorldModel.cs), [VillageChoicePreview](../Assets/Scripts/Core/VillageChoicePreview.cs), [VillageStory](../Assets/Scripts/Core/VillageStory.cs), [VillageScenePlan](../Assets/Scripts/Core/VillageScenePlan.cs). This document describes the actual pure C# implementation; no runtime AI is implied.

## 1. Authored chapter structure

- `PuzzleCatalog.Count = 12`; chapters **1–6** use 3×3 / 9 cells and **7–12** use 4×4 / 16 cells.
- Source names in order: **First Bend, Rainwater, The Long Way, Flowing Home, Copper Run, Final Garden, Sunlit Bend, Stone Crossing, Moonwater, Winding Meadow, Old Orchard, Homeward Creek**.
- Each `Puzzle` contains `Name`, `Size`, `Kinds[]`, `Initial[]`, `Solution[]`, optionally `AnchoredTile` and `EnvironmentalRule`.
- Pipe kinds: `E` endpoint (1 port, four rotations); `I` straight (opposite ports, two rotations); `L` corner (adjacent ports, four rotations).
- Rotations are **1-based**. Directions are north=0, east=1, south=2, west=3. For an endpoint, rotation maps directly to its port. A straight at 1 is north/south; at 2, east/west. A corner at rotation `r` opens direction `r-1` and the following clockwise direction.
- The first `E` in row-major traversal is the spring; second `E` is the garden outlet. In current Unity UI, they are represented by **three blue water-wave strokes (spring)** and a **green sprout (garden)**, drawn as geometry rather than locale-specific letters. Device recognizability, contrast and screen-reader semantics remain unverified.

### Deterministic win condition

A move succeeds when the board has **exactly two endpoints**, every tile is in one connected water network reachable from the spring, and there are **zero leaks** (ports pointing outside the board or mismatched across a neighbor boundary). Every authored solution is checked for uniqueness by exhaustive search with pruning.

```text
Cell   E = one-ended / I = straight / L = bend
Tap    -> rotate the current tile to its next allowed orientation
Inspect-> count connected cells, joined edges, unmatched/open ports
Win    -> all cells connected from the source AND no leaks AND exactly two endpoints
Hint   -> align one incorrect, mutable tile to the authored reference solution
Undo   -> restore one previous board snapshot, up to ten stored steps
Restart-> original initial rotations for THIS specific board variant (one undoable step)
```

The `PipeInsight.Leaking[]` array marks which tiles participate in a mismatch or expose a port outside the board. Unity displays a **hollow circle** at an open join, providing an additional non-color clue; this is **not** a certified accessibility or contrast test.

The game does **not** rely on a score, time limit, luck or hidden randomness. The board source and renderer receive a copied rotation array, not permission to mutate authoritative state.

## 2. The causal loop introduced in v3

**Before chapter 2**, every player experiences the same first puzzle. Only after solving a chapter in **Living** mode does the player select one of three ecological actions:

| Saved choice (`VillageChoice`) | Numeric value | Next board variant | Legend | Protected tile |
| --- | ---: | ---: | --- | --- |
| ShadeTree | 0 | 1 | Living roots | A non-endpoint pipe fixed in a roots area |
| Bridge | 1 | 2 | Bridge foundation | A non-endpoint pipe fixed by a crossing |
| Flowers | 2 | 3 | Wildflower sanctuary | A non-endpoint pipe fixed to protect a habitat |
| No choice / PuzzleOnly / old active board | — | 0 | Original authored puzzle | None |

**Detailed algorithm** (`ReactiveWatercourses.ForChapter(chapter, variant)`):

1. Load the **original** `PuzzleCatalog.Get(chapter)`. `variant=0` returns it unchanged.
2. For variants 1/2/3, **rotate every cell's location and ports clockwise** by 90°/180°/270°. Initial and solution orientations transform together.
3. Choose a protected non-endpoint tile deterministically: start at `(chapter * 7 + variant * 5) % cellCount` and scan forward to the first non-`E` cell.
4. Set that tile's initial orientation equal to its solution, and mark `AnchoredTile` and `EnvironmentalRule`. The tile cannot rotate and is rendered with a distinct warm background/badge.
5. Preserve the transformed board's original unique solution; it is still solved by matching every connection.
6. Save the **actual** `boardVariant` and the prior `lastSolvedVariant`; on reopening a previous choice the exact prior board is used.

The **11 later chapters × 3 variants = 33 possible choice-specific board presentations**. These are **not** 33 extra manually authored stories or independent puzzle graphs: a rotation is graph-isomorphic to the source puzzle. The anchor reduces interaction rather than creating new connected components. Board orientation and the protected location change; the connection graph remains structurally equivalent.

**Important UX promise:** “Your past choice changes where you work and what you must protect.” **Do not** say “The game simulates complex ecology” until resource dependencies, growth, weather, scarcity and agents truly affect later physical systems.

### Inspect before committing (2026-11-26)

On a solved Living board, tapping a choice opens an uncommitted preview. `VillageChoicePreview.TryCreate` exports and restores a detached world, then evaluates the same `Choose` operation used by actual play. The source world's rotations, hint state, undo history, choices and chapter stay unchanged. Comparing another card or closing the preview does not save or advance anything.

The UI shows the projected garden consequence and the actual next protected pipe: its kind, orientation, position and initial spring reachability come from the projected board. It does not substitute a generic straight pipe. The line under that pipe is `LandmarkCause.For` on the projected world, so in English it names the item the choice grows, in the same words the board uses after confirming ("This pipe is rooted in place by your quince tree from …"); other languages and unproven states keep the generic environmental rule (vision run 20261128-1801). **Make this change** calls `Choose` on the authoritative world and saves the result; the existing memory interlude follows. The final chapter previews only the garden outcome because its projected `NextPuzzle` is null. PuzzleOnly and PuzzleMatched do not offer these previews.

This makes the existing rule inspectable; it adds no puzzle topology, simulated ecology, family profile or save-schema field. Domain equivalence and non-mutation are tested; the new Unity flow still requires runtime and player verification.

## 3. What players can and cannot do

| Action | Valid when | Effect | Side notes |
| --- | --- | --- | --- |
| `Rotate(tile)` | Not completed/solved; tile index valid and not anchored | Cycle orientation, capture previous board, recompute solved | A tap on the protected tile is rejected and explained: in English and Living mode, when the current variant matches the last saved choice, `LandmarkCause.For` names the choice and the board it was made on and names the thing that choice grew in this garden ("This pipe is held in place by your {thing} from First Bend.", vision run 20261128-1701); otherwise the localized generic rule. Holding the protected tile says the same proven sentence before its openings (`TileOpenings.Caption` with `LandmarkCause.Specific`); an unproven cause keeps "This tile stays where it is." |
| `GuideOneConnection()` | Active unsolved board | Fix the first misaligned tile; increment cumulative hints | Not a multi-step automated solution |
| `Undo()` | Current board has a previous snapshot | Pop one prior board from the ten-step history; clear staged hint | Undo does not reimburse the hint counter |
| `Restart()` | Non-completed run | Restore `CurrentPuzzle.Initial` including fixed anchors; push the board before the restart onto the undo history (nothing pushed if it already equals the start), clear redo and the staged hint (vision run 20261129-2001) | Keeps committed choices and world variant |
| `VillageChoicePreview.TryCreate(world, choice)` | Solved Living board; valid choice | Evaluate a detached result for inspection | Does not mutate, save or replace the authoritative world; invalid states return false |
| `Choose(choice)` | Living mode, solved board, one choice per finished chapter | Append choice; choose next rotated board; update history | No ability to pick all three after one solve |
| `ReconsiderLatestChoice()` | Living mode and at least one committed choice | Pop latest choice, reopen prior board solved | UI offers this during the memory interlude; core currently permits it in other states |
| `NextPuzzle()` | PuzzleOnly or PuzzleMatched, just solved | Advance to next board: original for PuzzleOnly; scheduled variant for PuzzleMatched | No environmental choice |
| `WorldModel.NewMatched(schedule)` | Schedule is 11 ints, each 1..3 | Create the M4 control: no choices or story, boards follow `schedule` | `ArgumentException` on null, wrong length or out-of-range entries; `New(PlayMode.PuzzleMatched)` is rejected; schedule is copied and cannot change mid-run |
| `WorldModel.TryRestore(snapshot)` | Save schema and board invariants valid | Reconstruct authoritative state | Rejects malformed/corrupted snapshots; not cryptographic anti-tamper |

### State machine

```mermaid
stateDiagram-v2
  [*] --> Board: New/Restore
  Board --> Board: Rotate, hint, undo, restart
  Board --> Solved: Complete connected route
  Solved --> Board: Undo if available
  Solved --> Choice: Living World
  Choice --> Preview: Inspect a choice
  Preview --> Preview: Compare another choice
  Preview --> Choice: Close without saving
  Preview --> Memory: Confirm tree/bridge/flowers
  Memory --> Solved: Reconsider latest choice
  Memory --> Board: Continue / next chapter
  Solved --> Board: PuzzleOnly -> NextPuzzle
  Memory --> Completed: Last choice on chapter 12
  Solved --> Completed: PuzzleOnly final NextPuzzle
  Completed --> [*]
```

The `WorldModel` enters the next chapter only on successful confirmation. Both the **uncommitted preview and memory interlude are UI state**, not persisted `WorldSnapshot` states. Relaunching before confirmation restores the solved board without the pending selection. If the app is killed after confirmation and before Continue, saved progress persists but the memory moment is not guaranteed to reopen. Do not advertise crash-proof “exactly once story popup.”

**Own water things (vision runs 20261209-2031 and 20261211-0101).** A water thing's board is dealt by `TreePuzzles.For(seed, tier)`, which never changes for a seed, so a board sent to family deals the same board on the relative's phone (pinned by `SentBoardStableTests`). For your own things only, `ReplayBoards.DealWater` steps the seed until the board opens with at least three tiles turned away (`EverydayFloor`) and, on a replay, a stream other than the one just played. 26 of 4,000 everyday seeds change; every other first play keeps its board. A relative's board, the well and the weekly board are dealt exactly as sent.

## 4. Cumulative, inspectable village consequences

The authoritative source is **ordered choice history** (`int[] choices`). Counts derive from that history, not stored as mutable decorative counters. A `VillageScenePlan` reads the state and yields:

| Field / condition | Derivation in current implementation | Visible or textual effect |
| --- | --- | --- |
| `WaterRestored` | `Round > 0 || Solved` | Creek starts dry and fills after first completed stream |
| `TreeCount` | Count(ShadeTree) | Trees, leaf canopy / Mira responses |
| `CrossingCount` | Count(Bridge) | Crossing appears; further bridges change render detail |
| `FlowerCount` | Count(Flowers) | Flower patches / Fen responses |
| `HasBridge` | bridges > 0 | Bridge appears |
| `HasVisitors` | bridge > 0 **and** flowers > 0 | Visitors arrive near meadow |
| `HasButterflies` | trees > 0 **and** flowers > 0 | Butterflies appear |
| `NeighborsGather` | tree > 0 **and** bridge > 0 **and** flowers > 0 | Neighbors gather |
| `LandscapePhase` | Chapter >= 3/6/9 (0–3 phases) | Progression-sensitive scenery; **not seasons driven by a climate model** |

`VillageStory` also defines `HasShadedCrossing` (tree+bridge), `HasButterflyGrove` (tree+flowers), `HasCommunityWalk` (bridge+flowers) and `HasLivingHeart` (all three). A consequence description selects the most relevant threshold branch; there is no physical soil, irrigation demand, daily crop growth or agent autonomous planning.

### A concrete player history

```text
Chapter 1: solve First Bend -> choose tree (ShadeTree=0)
  History [0]; chapter 2 uses variant 1: rotated 90°, one protected root.
  Mira can remember the first sapling.

Chapter 2: solve that altered stream -> choose bridge (Bridge=1)
  History [0,1]; chapter 3 uses variant 2: rotated 180°, one bridge foundation.
  Crossings and trees together produce a shaded place to gather.

Chapter 3: solve -> choose wildflowers (Flowers=2)
  History [0,1,2]; chapter 4 uses variant 3: rotated 270°, one protected meadow tile.
  Butterflies and visitors become available; the three domains intersect.
```

Changing chapter 1 to **Flowers** must change chapter 2's layout. Reloading, restarting or hinting must not silently revert to the base authored board.

## 5. NPC memory and ending rules

- **Three authored people:** Mira (trees), Orin (crossings), Fen (meadows). In the original English manuscript `VillageStory.Speak(world, index)` branches according to accumulated history; no conversation text is stored or learned.
- **30-language UI:** `LocalizedVillage` uses **shorter, fixed translated copy** for all locales, even English UI; the longer English `VillageStory` prose remains in the code as an editorial reference. See [player experience](PLAYER_EXPERIENCE.md).
- The journal records one chosen action per completed Living chapter. The ending after all **12** choices distinguishes a balanced village (all types present) from a tree/crossing/flower-dominant one; it is a **hand-authored ending**, not dynamically generated history.
- **Do not overclaim:** “NPCs remember choices” means deterministic state-dependent responses, not autonomous internal goals, time-dependent memory, learning or relationships with arbitrary player inputs.

## 6. Proof and missing simulations

The .NET suite checks the base 12 boards, 33 transformed puzzles' unique solutions, anchoring, replay, branch-specific save/restore, migration, gameplay and language invariants. See [build/QA](BUILD_AND_QA.md).

**Missing systemic depth, if the research warrants it:** true coupled water/soil/plant dynamics; spatially local growth and resource constraints; meaningful opportunity costs; neighboring households that react to changing shared routes; independent agents whose goals influence reachable outcomes; bounded event chains; coherent rollback/migration. Define one testable game mechanic first, not a generic “AI world” infrastructure.


**Solve bloom (vision run 20261128-0855):** with gentle motion on, the finishing bloom reaches each tile in the order water travels along the solved stream (`FlowOrder.StepsFromSpring`, 0.07 s per step), not by straight-line distance from the spring. Reduced motion shows no bloom.

**Forced moves (vision run 20261128-0927):** `PuzzleProfile.forcedMoveCount` is now filled by `DeductionDepth.ForcedMoves`: arc consistency over edge and neighbour agreement, with the protected tile pinned. On every authored board and variant, every rotatable tile is forced (9 of 9 or 16 of 16 on the base boards), so local deduction alone solves all 45 boards and the number does not yet separate them. It is a gate for future mechanics (root stones, ecology), not a difficulty label.

**Lantern letter names your thing (vision run 20261128-0927):** in Living mode with at least one saved choice, the dusk lantern letter names the thing from the latest choice (`DayRhythm.LanternWords(day, world)`, via `GardenCatalog.For`). Otherwise the generic letter is unchanged.

**Which letters are new (vision run 20261210-0101):** a letter in the box is new until opened. Each garden remembers what was read by a fingerprint of the newest three letters seen (`LetterMarks`, kept on this device under `evergrove:letters-mark:<garden>`), so the 21st letter after the 20-letter cap still shows its dot and sealed envelope, and a second garden never inherits the first one's count. The old device-wide count is read only for a garden with no mark yet, and ignored when larger than that garden's letters. The garden note about a waiting letter is said by Orin, or by Mira when the letter is signed Orin (`GardenNote.LetterSpeaker`), so Orin never announces his own letter.

**Take turns (vision run 20261128-0927):** the keeper's remark after a shared solve counts the table: two players hear the original line, three or four hear "The three of you…" or "The four of you…" (`NeighbourNotice.TogetherLine(kind, players)`). The count lives in memory only and is never saved. The four turn colours come from `TurnPalette` in four lightness steps (smallest pairwise contrast 1.36:1, was 1.03:1; checked under colour-vision simulation in run 20261128-1301). The take-turns token has one hidden screen-reader caption, updated each turn ("Second player's turn, of three.", `TakeTurns.Spoken`).

**Root stones and depth (vision run 20261128-1001):** `RootedDepth` runs the same arc-consistency deduction on root-stone boards (`RootedBoards`, not wired into play) and counts the guesses a deduce-then-guess search needs. For seeds 0–199, every one-root board (15 of 15 pipes) and every two-root board (14 of 14) is fully forced by deduction, with zero guesses. Root stones change a board's shape but not the reasoning it needs; depth must come from elsewhere.

**Undo hands the turn back (vision run 20261128-1001):** while taking turns, undo and redo set the turn to whoever's it was at that undo step (`TurnLedger`, session-only, never saved). Not every recorded step passes the turn (lifting a piece, a reshuffle, a multi-step hint), so the turn is looked up by step, not stepped back once per undo. Changing the number of players clears the ledger.

**Forked streams and depth (vision run 20261128-1101):** `ForkBoards` (not wired into play) builds 5×5 boards whose answer is a branching stream: a spanning tree with three-way fork tiles, no four-way tiles, at least three forks, one unique answer. For seeds 0–99, 100 boards were made (4–9 forks, median 6). Arc-consistency deduction fully solves 86 of them; 14 need guessing (1 guess: 2 boards, 2–5: 11, 6: 1). Forks are the first measured mechanic that sometimes breaks local forcing.

**The table stays set (vision run 20261128-1101):** the take-turns player count carries from one board to the next for the rest of the app session (a static field, never saved). After each board finished together, the next board starts on the next person round the table (`TakeTurns.StartingTurn`), and the undo ledger records that starting turn. Setting the token back to alone ends the table. Changing the table's size keeps the rotation (vision run 20261129-0401, `TakeTurns.KeepRotation`): whoever was next to start still starts the next board if their seat still exists, otherwise the first player does. Before this, every token change restarted the rotation, so a third person joining made the first player start twice running.

**Tile openings and thing captions (vision run 20261128-1101):** in English, each puzzle tile's screen-reader label adds which way it opens (`TileOpenings.Words`: "Opens up and right."). Holding a chosen thing on the garden map shows `ThingStory` ("Quince tree, chosen after stream 3. Four streams have run past it since."), in Living mode only; visited gardens and other languages keep the family label (plantings and bought things got their own lines in run 20261128-1301).

**Vision run 20261128-1201:** `ForkBoards.Generate(seed, edge)` also builds 6×6 fork boards (still not wired). For seeds 0–39, all 40 are unique (7–12 forks); deduction forces 1,394 of 1,440 cells and 7 boards need a guess (at most 4), about the same share as 5×5 (14 of 100). Board size is not the depth lever. A chosen thing's map caption ends with "You solved it together." when the save's together list holds that choice (`WorldModel.SolvedTogether`); a reconsider removes it with the mark. In English, the spring tile's screen-reader label adds where the water must reach (`OutletWords.For`: "The water must reach row 2, column 2."). On the board, a wet pipe channel is drawn in `MosseloraTheme.WetPipe` (#104953) with a matching darker collar, so wet and dry channels differ by at least 1.5:1 under normal vision, protanopia, deuteranopia and tritanopia; `WaterChannel` (#18717F) is unchanged for icons, maps and marks, and the finished stream keeps its brighter teal.

**Vision run 20261128-1301:** `LinkedForks` (not wired into play) builds 5×5 fork boards where two non-adjacent tiles share one axle: one tap turns both. The generator keeps only boards with two or more answers without the axle and exactly one with it (about 2% of random trees qualify). For seeds 0–59, all 60 boards were made; link-aware deduction alone solves 47 and 13 need a guess (at most 4). This is the first measured rule where reasoning has to jump across the board. On the map, holding a nursery plant says "Lavender, from the nursery." (adding "You grew it from its puzzle." once solved, and "You solved it together." when marked), and a basket planting says "Planted from your basket. It came from the quince tree you chose after stream 3." (`ThingStory.ForNursery`, `ForPlanting`; Living mode and English only). When a board opens with someone other than the first player starting, the token's screen-reader caption says "Second player starts, of three." until the first move (`TakeTurns.SpokenStart`), and that player's pip gives one soft pulse when motion is on. While the hint glows as an offer, its hidden caption says "Hint offered." (`TakeTurns.SpokenHint`). The turn colours now differ by at least 1.36:1 under normal vision, protanopia, deuteranopia and tritanopia: honey moved to (1.00, 0.91, 0.62) and rose to a dusty (0.56, 0.37, 0.40); sage and sky are unchanged.

**Vision run 20261128-1401:** `LinkedForks.AxleMoment` measures when the axle matters. For seeds 0–59, neighbour-only deduction fixes 4–21 of 25 cells before it stalls (median 19); on 55 of 60 boards one axle prune restarts it, and 47 of those then finish with no guess. So on these boards the axle mostly bites late in the solve, which is what an "aha" needs; still not wired into play. Adding or removing a seat at the take-turns token mid-board keeps the turn with its seat if that seat still exists (otherwise the first player), and notes it at the current undo step, so undo still hands the turn back (`TakeTurns.TurnAfterResize`). The token eases to its next colour over 0.18 s (smoothstep, `TurnPalette.Blend`/`Ease`); with motion off it changes at once. In English, holding a water tile shows which way it opens now ("Turn this tile. Opens up and right."; anchored: "This tile stays where it is. Opens down and left.", `TileOpenings.Caption`), read at the moment the caption shows (`LongPressCaption.AttachLive`); other languages keep the bare caption.

**Vision run 20261128-1502:** `LinkedForkChapter.Draw(12, 60)` draws a 12-board chapter from the 47 guess-free, axle-restarting linked boards, spaced evenly through their ranking by work after the stall (25 minus cells fixed before neighbour deduction stalls). Work runs 4,4,4,4,4,6,6,6,8,8,9,17: a real curve, but 20 of the 47 boards sit at work 4 and only three are above 9, so the firm end is thin; still not wired into play. Holding a chosen thing now adds "You finished its puzzle." once the save records its puzzle solved, and "You solved it together." only after that (`ThingStory.For`), as nursery plants already did. When a thing's board is solved while taking turns, every seat's pip fills and pulses once in seat order (0.06 s apart; no pulse with motion off) and the screen reader hears "Solved together, all three of you." (`TakeTurns.SpokenSolved`); nothing is counted per person. A thing's water board keeps one hidden English caption saying "Water reaches 5 of 9 pipes." or "Water runs through every pipe." (`WaterReachWords`). On the garden map, ten evergreen trees (olive, lemon, orange, juniper, Scots pine, cedar, cypress, yew, holly, bay laurel) stay in full leaf in every season (`GardenCatalog.IsEvergreenTree`, `SeasonLook.For`); other trees still blossom, turn and rest.

**Vision run 20261128-1601:** a wide draw, `LinkedForkChapter.Draw(12, 240)`, finds 197 qualifying linked boards, 15 of them at work 10–15, but the chapter's work is the same 4,4,4,4,4,6,6,6,8,8,9,17: spacing by rank is dominated by the 78 boards at work 4, so the 9→17 step stays (`LinkedForkChapter.LargestStep` = 8); still not wired into play. Holding a chosen thing now also says which stream its choice shaped: "Its roots hold a pipe in stream 4." while that board is in play, "Its roots held a pipe in stream 4." afterwards ("It holds/held…" for built things), after the "since" sentence; the last story choice shapes no board and says nothing (`ThingStory.ShapedLine`, `For`). The take-turns pips each wear their seat's ink, the turn colour darkened only until it reaches 3:1 on the card (`TurnPalette.PipInk`); whose turn it is still shows by a filled rather than ringed pip, and at a shared finish every pip fills in its own ink. On the garden map, spring petals and autumn leaves drift only when the map holds a deciduous tree, from 10 pieces for one tree up to 20 (`SeasonLook.Falls`, `DriftCount(drift, fallingTrees)`); snow is unchanged. Each thing on the map carries a hidden "Caption" child with the same words its long press shows (`MapThingWords.Spoken`), so a screen reader no longer hears "On the map" for every thing.

**Vision run 20261128-1701:** `LinkedForkChapter.DrawByLevel(12, 240)` draws by work level instead of rank: one seed from each of the 11 work levels, plus a second work-4 board, gives work 4,4,6,8,9,10,11,12,13,14,15,17 (seeds 5, 7, 0, 19, 4, 128, 70, 55, 51, 213, 111, 3), largest step 2. The linked-gate pool can carry a smooth chapter; whether solver work matches felt difficulty is untested. Not wired into play. Also: the take-turns screen-reader lines name each seat by its pip colour ("Honey's turn, second of three.", `TurnPalette.Name`), and the map's autumn river shows leaves afloat only when a deciduous tree is on the map (`SeasonLook.River(season, fallingTrees)`).

**Vision run 20261128-1801:** `LinkedForkChapter.WorkByReach(240)` groups the 197 qualifying axle boards by the Manhattan distance between the two tied tiles: mean work 6.29, 5.73, 6.63, 6.52, 6.44 at reach 2 to 6, and single boards at reach 7 and 8. Reach is not a difficulty dial. Not wired into play. Also: after undo or redo while taking turns, the token's screen-reader line says the turn came back ("Back to Honey, second of three.", `TakeTurns.SpokenBack`).

**Vision run 20261128-1901:** a thing counts as "solved together" only when two or more seats actually moved on its board (`TurnLedger.Movers`). Before, setting the take-turns token was enough, so one person solving alone at a set table saved a false "together" mark. The solved moment now lights only the pips of seats that moved and says the count of movers (`TakeTurns.SpokenSolved`), and the keeper's remark counts movers too. Holding the take-turns token says what a tap does ("Two at the table. Tap for three.", `TakeTurns.TableCaption`). Seat pips grow with the text size: 9, 11 or 13 points, 12, 14 or 16 apart (`TurnPalette.PipSize`, `PipSpacing`). A found item in the almanac adds "You chose it for this garden." when one of this garden's choices grew it (`Almanac.KeeperLine(item, world)`). `LinkedForkChapter.DistinctShapes` finds the 12 boards of `DrawByLevel(12, 240)` are 12 distinct shapes: none is another turned or mirrored. Still not wired into play.

**Vision run 20261128-2001:** `LinkedForkPlay` is the pure play model for an axle board: a tap turns one tile a quarter turn, a tap on either axle end turns both, undo reverses the last tap, and `Solved` uses `ForkBoards.IsComplete`. Every board of `DrawByLevel(12, 240)` solves by taps; the fewest taps run 23 to 41. Still not wired into play. Neighbours name new nursery things and family cuttings with the right article and number ("An oak, new in the garden.", "New sunflowers! The bees will find them by noon.", "There's an apple press in your basket"; `ItemWords`). The text postcard ends with "Solved together: the quince tree and the footbridge." when the save holds together marks, at most three names then "and N more" (`GardenPostcard`). The almanac adds "You solved its puzzle together." after "You chose it for this garden." for a choice marked together. The finished-stream pipe ink is now `MosseloraTheme.SolvedPipe` #158190 (was an inline #168492, 2.95:1 on the protected tile under protanopia); every pipe ink is at least 3:1 on every tile it is drawn on, under all four colour-vision simulations (`ColourVisionTests`).

**Vision run 20261128-2101:** `LinkedForkPlay.TapsLeft()` counts the fewest taps from the current tiles, and `HintCell()` names the next tile to turn (the first in reading order; the two axle ends count as one target and the hint names end A), or -1 when solved. Following it always finishes in exactly `TapsLeft()` taps. Still not wired into play. The hint rings (row and tile) are now `MosseloraTheme.HintRing` #9A6410, a deeper honey; the old #E3A12E was under 2:1 on the tiles it sits on. A board solved together now ends its spoken caption with who starts the next board ("Solved together, both of you. Honey starts the next one."), and the spoken hint offer names its seat ("Hint offered to Honey."). `SpokenTruthTests` checks that no neighbour line, postcard or almanac line names an item the save doesn't hold.

**Vision run 20261129-0001:** a board solved together says "all of you" only when every seat at the table moved; otherwise it counts ("Solved together, two of the four of you. Honey starts the next one.", `TakeTurns.SpokenSolved(players, nextTurn, seats)`). Holding the take-turns token now names whose turn it is too ("Two at the table, Honey's turn. Tap for three.", `TakeTurns.TableCaption(players, turn)`). For the axle board, still not wired into play: `LinkedForkPlay.Wet()` (via `ForkBoards.WetCells`) gives the cells the water reaches from the spring, all of them once solved; `AxleWords.Caption` gives an axle end's words ("Turns with the tile in row 2, column 3."); and `MosseloraTheme.AxleMark` #515085, a slate-violet ring ink, is at least 3:1 on dry, wet and solved tiles and distinct from every pipe ink and the hint ring under all four colour-vision simulations (lowest 6.0:1; nearest ink 0.198 away, `ColourVisionTests`).

**Vision run 20261129-1201:** the take-turns pip ink (`TurnPalette.PipInk`) is now darkened until it reaches 3:1 on its card under normal vision **and** under protanopia, deuteranopia and tritanopia (before: sky on the card 2.89:1 under protanopia, honey on Paper 2.98:1 under deuteranopia); the seat colours themselves are unchanged (`SeatColourVisionTests`). **Finding, not fixed:** in 11 of the 33 reactive boards the tile a choice protects (`ReactiveWatercourses.ForChapter`, "That tile cannot rotate") already starts in its solved orientation, so the protection saves no taps (chapters 1–5; average saving 0.97 taps, at most 3). Moving the pin changes boards that live inside v4 saves and the matched control, so it needs its own decision (`ProtectedTileTests` pins the count). Also still open: sage and rose seats sit 0.145 apart under deuteranopia, just under the 0.15 gate (pinned).

**Vision run 20261129-1601:** `ReactiveWatercourses.CandidateAnchor(chapter, variant)` is a candidate pin rule, **not wired**: the same walk from the same offset as today's anchor, skipping a tile that already starts solved. It moves exactly the 11 no-op pins, keeps the other 22, saves 1–3 taps on every board (average 1.39) and keeps the three choices distinct in every chapter (`PinThatMattersTests`). Wiring it changes boards in v4 saves and the matched control, so it waits for a founder decision. The rose seat colour is now `#8E5D66` (was `#8F5E66`), so sage and rose sit 0.152 apart under deuteranopia and every seat pair clears 0.15 (`SeatColourVisionTests`). The almanac's visitors page now says what in this garden brought each visitor that has come (`Visitors.CameFor`, e.g. "They came for the four flowers you grow.", counted from the save exactly as `Welcomes` counts) and starts an unseen visitor's row with "Not seen yet." (`Visitors.Row`), so seen and unseen no longer differ by ink alone. English only. Not-yet almanac text uses the solid `MosseloraTheme.PencilInk` #78695B (≥4.69:1 on Paper for every eye; the old faded ink was 3.10:1 and 2.56:1) (`PencilInkTests`).

**Reconsidering takes the thing's marks with it (vision run 20261128-1001):** `ReconsiderLatestChoice` now also removes the reconsidered thing's "solved together" and "helped by" marks. Before, they stayed on that index: the next thing chosen inherited them, and a save written in between failed validation on reload.

**Vision run 20261129-2001:** Restart stream is one more undo step: Undo after a restart brings back the board as it was (`WorldModel.Restart`); saves still keep the newest ten boards. When the take-turns table is set for two or more this session, the village choice heading reads "Choose together" in English (`ChoiceWords.Heading`, `TreePlay.TableSize`); alone, or in any other language, it keeps the localised "Choose". In English, a chosen thing's almanac line adds the season the garden showed while it was chosen and the stream just solved ("You chose it in spring, after stream 3.", `Almanac.KeeperLine(item, world)`; streams 1–3 spring, 4–6 summer, 7–9 autumn, 10–12 winter). On the garden map, the name of the stretch beyond the mist is drawn only when it reads at 4.5:1 under the evening shade, snow veil, season grade and day light (`FarSign.Readable`): about 10:15–16:00 in spring, summer and autumn, and never in winter, where the snow veil keeps it at 2.75:1 even at noon; the drops still show progress. `ReactiveWatercourses.CandidateBoard` builds the board a moved pin would give (not wired); neither today's pin nor the candidate pin lets neighbour-only deduction fix any other tile on any of the 33 reactive boards (`PinReasonTests`).

**Vision run 20261205-0101:** a chosen thing's almanac line adds "<name> helped with its puzzle." when a relative really helped with that choice (`Almanac.KeeperLine(item, world)`, `WorldModel.HelpedBy`). Almanac keys need exactly two ASCII digits (`Almanac.IsItemKey`), so a damaged key is ignored rather than counted. The cutting note reads "An almond tree cutting…" or "A cutting of poppies…" (`GardenNote.CuttingBody`), and every note stays within 110 characters. The candidate pin (`CandidateBoard`) still leaves chapter index 3's ShadeTree and Flowers boards the same puzzle (`CandidateChoiceTests`); not wired.

**Vision run 20261201-0001:** the text postcard adds a words line after the choice emoji ("1 tree planted · 1 thing built · 2 flower patches sown", zero parts left out, no line before the first choice) and, in a living garden only, a season line after the stones line ("🍂 Autumn in the garden", from `GardenSeason.For`, by progress, never the clock; `GardenPostcard`). `StreamCensus5` (not wired) finds that all 4,324 5×5 single-stream layouts have exactly one solution and are solved by neighbour deduction alone, as at 4×4. `TableReadAloudTests` holds every take-turns line (69 distinct) to ≤ 12 words a sentence and ≤ 8 letters a word, seat colours excepted.

**Vision run 20261201-0401:** the difficulty chooser on a thing's puzzle card says what its 1–2–3 really changes (`DifficultyChoice.ChooserLabel`). Logic kinds still say "Leaves"; size-only kinds say "Size" only when the board grows at every level. Water does not (levels 2 and 3 are both 4×4; level 3 only starts with more tiles turned: 6.3 / 11 / 16 tiles out of place on average), so its chooser now says "Level". Each level button's long-press caption starts with the same word (`ButtonCaption`); it used to say "Leaves" for every kind. The first take-turns seat is now called **leaf** instead of sage ("Leaf's turn, first of two."), so every seat name is an everyday word a seven-year-old knows; its colour is unchanged.


**Vision run 20261201-0801 (weekly boards):** `WeeklyBoard.Deal(garden, kind, week)` deals each weekly board through `DifficultyChoice.DealAt` at the deepest level, so Sudoku, Sums and Doorstep weekly boards measure 3 leaves (the search starts at the week's seed); Water, Plots and Stream keep the week's seed. The sheet's words come from `WeeklyBoard` (`MenuLabel`, `SheetTitle`, `SheetHeader`, `KindCaption`, `CardName`, `SpokenCaption`): they say "deepest", and add "the level you chose" only when the player's chosen level is already the deepest.

**Vision run 20261202-0102:** in a living, unfinished English garden whose current board is proven to carry the last choice (the same guard as the board's cause line, `LandmarkCause.Specific`), the text postcard adds one line after the season line: "A pipe in stream 5 is rooted in place by the horse chestnut." (rooted for a tree, held for a building, kept for flowers; `LandmarkCause.PostcardLine`). After taking back a later choice, the line names the choice that still shapes the open board. Nonogram clue numbers are now drawn in `BoardInks.Clue` #4A3A2A (was `EarthInk`, 2.95:1 on the bed) and a finished line's clue in `BoardInks.RestingClue` #6E5A44 (was a 35% ink, 1.50:1); on the bed they measure at least 5.29:1 and 3.16:1 under all four colour-vision simulations. `ChoiceEffort` (not wired) finds that the next board's fewest taps differ between the three choices in 9 of 11 chapters, by at most 2, and no choice is always the gentlest.
