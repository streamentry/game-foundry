# v1 checklist status audit

Date: 2026-11-27. Checklist: [100-improvements-v1.md](100-improvements-v1.md). Scope: the 84 unticked items. The 16 ticked items were not re-audited, except that the batch logs for 35, 36, 52, 58, 74, 79, 76, 78 and 96 match their ticks.

Read-only audit of the worktree. Evidence came from the I-series logs, the v1 batch logs, `games/evergrove/Assets/Scripts/Core` and `Unity`, `games/evergrove/Tests`, `docs/research/decision-log.md` and `games/evergrove/docs/{qa,playtest,accessibility}`. Nothing was ticked here.

## Classes

- **READY-TO-TICK**: built, and a repository test matches the stated test.
- **BUILT-TEST-NOT-RUN**: built, but the stated test is a tour, device or review run that has no recorded result.
- **PARTIAL**: some of the item is built. The table says what is missing.
- **BUILDABLE**: not built. Code and a code or tour test can prove it, with no founder decision, players, devices or new art.
- **NEEDS-DEVICE-OR-ART**: needs a physical device measurement, new art, composed audio or a human visual review.
- **NEEDS-PLAYERS**: the stated test needs real players, families, native reviewers or blind testers.
- **NEEDS-FOUNDER**: blocked on a founder decision or authorization.

Convention: a built item whose test needs outside people is NEEDS-PLAYERS. A built item whose test the team can run in the simulator is BUILT-TEST-NOT-RUN. Batch tours were run and logged in the decision log, but no item-level audit was recorded.

## Counts (84 unticked)

| Class | Count |
| --- | --- |
| READY-TO-TICK | 3 |
| BUILT-TEST-NOT-RUN | 3 |
| PARTIAL | 32 |
| BUILDABLE | 16 |
| NEEDS-DEVICE-OR-ART | 11 |
| NEEDS-PLAYERS | 11 |
| NEEDS-FOUNDER | 8 |
| **Total** | **84** |

## Audit table

| N | Title | Class | Evidence | What's missing |
| --- | --- | --- | --- | --- |
| 1 | One silent opening shot | BUILT-TEST-NOT-RUN | I22, I190: launch goes to the painted garden | Launch-to-first-tap timing on a mid-range phone |
| 2 | Learn by one gesture | NEEDS-PLAYERS | I350, I147, I138: first tap taught | Five uncoached 40+ players finish the first board |
| 3 | Name the garden | BUILDABLE | None; `RiverNames` covers stretches only | Name entry, cottage sign, postcard; rename rate needs players |
| 4 | Mira explains once | PARTIAL | I16 coach bubble; I151, I163 picture tip | No three-line cap or word-count test |
| 5 | Remember the hand | BUILDABLE | None found | Handedness prompt, mirrored tray; thumb-reach needs device |
| 6 | Text size first | BUILDABLE | `TextScale.cs` and Settings size exist | First-run slider with live preview; 150% tour |
| 7 | First win in two minutes | NEEDS-PLAYERS | Board sizing rules exist | Median first-board time from playtest kit |
| 8 | No sign-up wall; family after day 3 | PARTIAL | Solo play has no accounts; `DaysPlayed` only on cottage card | Family features not gated to day 3; airplane run unrecorded |
| 9 | Restore the player can trust | PARTIAL | "Saved" mark (batch 4, `EvergroveApp.Saving.cs`); `SaveFuzzTests` | No "saved on this phone" line; no last-saved time |
| 10 | Two-sentence store promise | NEEDS-PLAYERS | None | Store copy; five-second test with 40+ readers |
| 11 | One menu button | BUILT-TEST-NOT-RUN | I191 corner button opens fan | Count of resting buttons not recorded |
| 12 | Icons that need no word | NEEDS-PLAYERS | I02, I194 icon tokens | Card sort with 8 players aged 40+ |
| 13 | Context buttons | PARTIAL | I204 `TreePlay` card | No "move" action beside a tapped thing; taps not measured |
| 14 | Back in the same place | PARTIAL | I101 close buttons stay in reach | No single back icon or gesture; no shot audit |
| 15 | Menu remembers | BUILDABLE | None | Last-used item ordering; logged second-tap test needs players |
| 16 | Badges mean one thing | PARTIAL | I112, I145 new-memory mark | Other badge sources not audited; clear-on-look untested |
| 17 | Sheets slide, never pop | PARTIAL | I19 page crossfade; I06 gentle motion | Crossfade only; no edge entry; reduced-motion not verified |
| 18 | Hide the HUD while looking | BUILDABLE | No idle-fade code (grep idle/fade) | 6 s idle timer, 20% opacity; screenshot pairs |
| 19 | Long-press explains anything | BUILDABLE | No long-press code | Caption system; raycast coverage script |
| 20 | Split `EvergroveApp.cs` | PARTIAL | Almanac, Economy, Market, Saving, ChoicePreview partials | Main file 9,585 lines; Hub, Sheets, Map, Notes not split |
| 21 | Parallax depth on the map | NEEDS-DEVICE-OR-ART | None (I26 is a sky wash, not parallax) | Three-layer parallax; 60 fps on oldest iPhone |
| 22 | Cast shadows that follow the sun | NEEDS-DEVICE-OR-ART | `DayLight` phases; `VillageDiorama` shadows Off | Sun-angle shadows; dawn, noon, dusk review |
| 23 | Water that reflects | NEEDS-DEVICE-OR-ART | None | Reflection shader; GPU frame time on device |
| 24 | Footsteps for neighbours | NEEDS-DEVICE-OR-ART | None | Walk frames; tour video review |
| 25 | Painted board-to-garden transition | NEEDS-DEVICE-OR-ART | I293 solved board becomes the thing; I19 | Clip review for one continuous motion |
| 26 | Seasonal palette grading | PARTIAL | I338–I341 per-thing looks (`SeasonLook.cs`); base contrast audit | No whole-scene grade table; no per-season contrast test |
| 27 | A composed score | NEEDS-DEVICE-OR-ART | I10 ambience; I71 volume | Composed loops and stingers; seam check |
| 28 | Sound in space | NEEDS-DEVICE-OR-ART | `GardenSounds.cs`; no stereo pan in code | Panning by screen position; headphone check |
| 29 | Haptics with meaning | PARTIAL | `Haptics.cs` Tick and Success; I140 | Haptics used for more than three cues; switch untested |
| 30 | Art consistency pass | NEEDS-DEVICE-OR-ART | None | Contact sheet reviewed by a person |
| 31 | Snug fits in Garden Pieces | READY-TO-TICK | I373; `GardenPiecesFitTests` | Suite pass (see below) |
| 32 | More good-neighbour pairings | READY-TO-TICK | I368, I380; `PairingTests` | Rule checked for presence, not one-line length |
| 33 | Garden layouts that remember | PARTIAL | Pairings saved and transferred (`PairingTests` save round-trip) | "How my garden grew" almanac page not built |
| 34 | Difficulty the player chooses | PARTIAL | I336 leaves on four kinds (`DifficultyTests`) | Other kinds still tier-based; no gentle level per kind |
| 37 | Boards from the player's garden | PARTIAL | `OwnGardenBoards.cs`; `OwnGardenBoardTests` (uniqueness) | Not wired into the app; sharing and mosaic missing |
| 38 | Chains between puzzles | PARTIAL | I350 water reaches garden; I293 | Link-by-link audit unknown; 2 s on-screen check missing |
| 39 | Undo everywhere, without limit | PARTIAL | `UndoHistoryTests` "restores exact board" | Capped at 10 (`UndoLimit`); no redo; no step count |
| 40 | Mistakes shown kindly | BUILDABLE | Conflicts shown automatically in Clash colour (Sudoku, Sums, Doorstep boards) | Lens toggle; persisted setting; no red |
| 41 | Scroll beyond the mist | PARTIAL | I360, I192; `RiverGrowsTests`; `ReachesCeiling = 20` | Save format has a 20-stretch ceiling; spec says none |
| 42 | Each stretch has a character | PARTIAL | I360, I362 names and plank signs | Per-stretch palette, neighbour and puzzle flavour missing |
| 43 | A boat to travel | BUILDABLE | None (catalogue "rowing boat" only) | Boat travel between stretches; two-tap reach test |
| 44 | Landmarks for wayfinding | NEEDS-DEVICE-OR-ART | `LandmarkGraphic` is a pipe-puzzle marker | Tall landmark art per stretch; wayfinding test needs players |
| 45 | A river map | PARTIAL | `GardenMapView`; I176 garden map | No painted scroll map; family gardens not pinned |
| 46 | Things grow outside the garden | PARTIAL | `MeadowLife.cs` (I363); `LivingValleyTests` | No spreading over days; no date-seeded growth |
| 47 | Build simple paths and bridges | BUILDABLE | I10 stepping stones are display only | Placeable stones; grid snap; undo test |
| 48 | Weather moves down the river | BUILDABLE | `DayWeather` deterministic by date (`WeatherTests`) | Upstream forecast line; next-day carry-over |
| 49 | Night creatures per stretch | PARTIAL | `Visitors.cs` Owl (night, I374, I376), Heron, Kingfisher | Moths and frogs as visitors missing; not per stretch |
| 50 | Performance budget for endless world | NEEDS-DEVICE-OR-ART | None (no windowing or pooling found) | Stretch windowing and pooling; memory profile on device |
| 51 | One small thing each day | NEEDS-PLAYERS | `CottageSummary.Waiting` (I299) | Logged day-2 to day-7 sessions |
| 54 | A morning and an evening | PARTIAL | `DayLight` dew (I366), lamp (I296), Companion morning line | No dew boards or lantern letters; clock tour not recorded |
| 55 | Calendar of the river | PARTIAL | `GardenSeason.Festival`, spring only (I317) | No locale frost or solstice calendar; locale review |
| 56 | An end to each session | BUILDABLE | None (no goodnight line) | Evening sign-off line; natural-ending test needs players |
| 57 | Notifications only for arrivals | PARTIAL | `GardenNoteTests` backs off after 3 unopened (I273–I277) | Notes cover drops, replays and waiting things, not only letters and parcels; no week-log test |
| 59 | The year has a shape | PARTIAL | I312 tales per season; `SeasonTests`; `YearAfterStory` | No per-season unlock; no year simulation test |
| 61 | Family-circle backend | NEEDS-FOUNDER | Decided 2026-11-25, not built | Founder approval; data map before code |
| 62 | Invite by link or QR | NEEDS-FOUNDER | Depends on 61 | Backend and join flow |
| 63 | Visit a relative's garden live | PARTIAL | I216 visit from copied garden file (read-only) | No live fetch; no gift or note; no 3G test |
| 64 | Help with their board | PARTIAL | I226 help parcels name a helper | Help is a bloom, not a placed move; no conflict test |
| 65 | Share food as real objects | READY-TO-TICK | `FruitTests`, `FamilyParcelTests`, `KitchenTests` Sending and Opening | Suite pass (see below) |
| 66 | Plant a tree together | BUILDABLE | None | Shared-tree rule over parcels; two-time-zone test in code |
| 67 | Voice notes in letters | NEEDS-DEVICE-OR-ART | None | Recording, captions, VoiceOver on device |
| 68 | Child-safe co-play | NEEDS-FOUNDER | Store child-audience declaration open | Founder decision and age declaration |
| 69 | Same-room play | NEEDS-PLAYERS | I264 take turns; I268 shape cue; `TogetherTests` | Grandparent-and-child session in playtest kit |
| 70 | Family album | PARTIAL | I269 family page (local only) | Sync needs item 61 |
| 72 | Everything has a reason to cost | NEEDS-PLAYERS | Batch 2 captions give each reason | Visible reason line; players predict price order |
| 75 | Recipes | NEEDS-FOUNDER | `Recipes.cs`, jam only (batch 8) | Second harvest or new food is a founder decision |
| 81 | Neighbours remember replies | BUILDABLE | I235 write-back exists; no reply chips | Three reply chips shaping the next letter; echo test |
| 82 | They notice habits, gently | PARTIAL | `Companion.HabitLine` (I419) | Code needs 6 returns at 60% share; spec says 5 morning visits |
| 83 | Each neighbour has a life arc | BUILDABLE | None | Orin boat and Fen mill arcs with end-state tests |
| 84 | Neighbours ask for help | PARTIAL | I313 `NeighbourWish`; `WorldIdeasTests` | No explicit test that each wish is reachable |
| 85 | Neighbours can be quiet | BUILDABLE | None | "Speak less" setting; persistence test |
| 86 | Neighbour speaks properly | NEEDS-PLAYERS | 29 catalogues ship English-only new text | Native reviewer sign-off |
| 87 | They mark real dates you choose | BUILDABLE | None (I421 anniversary is automatic) | Optional local date entry; data-stays test |
| 89 | Optional on-device language model | NEEDS-FOUNDER | Not started | Founder decision; on-device spike |
| 90 | Goodbyes that matter | PARTIAL | I359, I420 `WelcomeBack`; `DailyRhythmAuditTests` (1, 3, 14, 60 days) | No 90-day test; garden-specific wording unverified |
| 91 | 48 pt touch targets everywhere | PARTIAL | `BoardFit` tiles at least 48 pt (`Program.cs`); I18 | No raycast scan of all targets |
| 92 | A colour-blind pass | PARTIAL | I268 shape cue on the turn token | Other colour cues unpaired; simulation sheets not made |
| 93 | VoiceOver and TalkBack finish a board | NEEDS-PLAYERS | `ScreenReaderBridge.cs` | Blind-tester session on one puzzle kind |
| 94 | One-hand landscape and portrait | BUILT-TEST-NOT-RUN | I114–I116 landscape; batch tours in simulator | One-thumb reach audit not recorded |
| 95 | Crash reporting with consent | NEEDS-FOUNDER | None | Consent decision; privacy review |
| 97 | Real playtest with adults 40+ | NEEDS-PLAYERS | Playtest kit; run-3 notes are team-only | 8–12 adults over 7 days; report in decision log |
| 98 | Day-7 threshold before launch | NEEDS-FOUNDER | No dated number in decision log | Founder sets the number |
| 99 | Store-ready checks | NEEDS-FOUNDER | `docs/store-publishing-workflow.md` has no tick list | Checklist completion; authorization to submit |
| 100 | Delete what didn't earn its place | NEEDS-PLAYERS | None | Playtest usage evidence first |

## Ready to tick

Each item below has a built feature and a passing test in the Core suite (`games/evergrove/Tests`, run by `Program.cs`). Ticking is still a separate step.

- **31 Snug fits.** `GardenPiecesFitTests.Run`, assertion "snug glow says far less than the plain glow" (`snugTotal * 2 < plainTotal`). I373 records 4,634 snug of 16,209 plain squares.
- **32 Good-neighbour pairings.** `PairingTests.Run`, assertion "each has its rule written" across all pairings, with the I380 deeper pairings tested in the same file. Limit: the test checks rule text is non-empty, not that it is one line.
- **65 Share food.** `FruitTests.Sending` and `FruitTests.Opening` (fruit round trip, "opening adds the fruit"), `KitchenTests.Sending` and `KitchenTests.Opening` (jam: "two stay, three arrived"), and `FamilyParcelTests.Sending` and `Opening` (seeds and gifts arrive once).

## Buildable next

Ordered by player value against effort. Each is a code change with a code or tour test.

1. **85 Speak less.** Small setting that halves remarks. Protects the calm-companion rule for 40+ players.
2. **40 Mistakes shown kindly.** Conflicts currently flash in Clash colour on every board. A persisted lens toggle is small and affects every puzzle.
3. **6 Text size on first launch.** Moves the existing size control into a first-run card with live preview. Verified by the 150% tour.
4. **19 Long-press explains anything.** One caption system replaces help pages. A coverage script can list uncaptioned targets.
5. **81 Neighbours remember replies.** Three reply chips feed the next letter. Echo within three days is a code test.
6. **18 Hide the HUD while looking.** 6 s idle fade to 20%. Small, with screenshot pairs.
7. **5 Remember the hand.** One-time handedness prompt that mirrors the tray. Needs a thumb-reach check on a device later.
8. **3 Name the garden.** Optional name with `RiverNames` as the suggestion, shown on the sign and postcard.

Quick PARTIAL fixes worth doing alongside: 82 (use the spec's 5 morning visits), 39 (redo and an unlimited history), 20 (split the 9,585-line file).

## Verification

- Core suite (`dotnet run --project games/evergrove/Tests/Evergrove.Core.Tests.csproj --configuration Release`, exit 0): "Evergrove C# tests passed: 1765932 assertions". The three READY-TO-TICK test groups run inside this suite and passed with it.
- `python3 tools/check_evergrove_docs.py`: "Evergrove documentation contract: 12 documents, 145 verified local links, 12 puzzles, v4 saves, 30 language choices, 127 keys."
- Not run: the Unity editor, tours, and any device. No class above depends on them except where stated.

## Vision run 20261128-0855 (outside the v1 checklist)

- Protected pipe names its cause: `LandmarkCause` (Living mode, English, truth-guarded like the journal). Tests: `LandmarkCauseTests`. Tour and device: not run.
- Solve bloom follows the real stream: `FlowOrder`. Tests: `FlowOrderTests` (all 12 boards and 33 variants). Tour and device: not run.
- Restore card compares both gardens: `GardenCompare`. Tests: `GardenCompareTests`. Tour and device: not run.
- Root-stone solver gate (depth proposal C1, gate K5), not wired: `RootedBoards`. 200/200 unique 4x4 boards for one and for two roots. Tests: `RootedBoardsTests`.

## Vision run 20261128-0927 (outside the v1 checklist)

- Forced moves measured: `DeductionDepth` fills `forcedMoveCount`; every authored board is fully forced by local deduction (a depth finding, not a label). Tests: `DeductionDepthTests`, puzzle catalog regenerated.
- Lantern letter names the latest chosen thing, truth-guarded (Living mode, a saved choice). Tests: `LanternThingTests`. Tour and device: not run.
- Together remark counts three or four players truthfully; two keep the old line. Tests: `TogetherCountTests`, `HonestCompanionTests`. Tour and device: not run.
- Turn colours in four lightness steps (`TurnPalette`, min contrast 1.36:1). Tests: `TurnPaletteTests`. Greyscale screenshot: not run.
- Spoken turn caption on the take-turns token (`TakeTurns.Spoken`, `TreePlay.Turns.cs`). Tests: `SpokenTurnTests`. VoiceOver/TalkBack: not run.

## Vision run 20261128-1001 (outside the v1 checklist)

- Root-stone depth measured: `RootedDepth` finds every 1- and 2-root board fully forced with zero guesses (C1 adds shape, not reasoning). Tests: `RootedDepthTests`.
- Reconsider takes the thing's "solved together" and "helped by" marks with it; fixes a save that failed validation after reconsidering a helped thing. Tests: `ReconsiderTruthTests`. Tour and device: not run.
- Undo and redo hand the turn back by step (`TurnLedger`, items 39 and 48). Tests: `TurnBackTests`. Tour and device: not run.
- Pipe channels and ink proven against every tile and panel they sit on (`ThemeContrastTests`, item 92). No colour changed.
- Copied garden file starts with a plain header line; import accepts it or not (`GardenTransfer.ExportForPeople`). Tests: `GardenFileHeaderTests`. Tour and device: not run.

## Vision run 20261128-1101 (outside the v1 checklist)

- Forked streams measured: `ForkBoards` (5×5, three-way forks, not wired) yields 100/100 unique boards; 14 of 100 need guessing after deduction, the first mechanic to break local forcing. Tests: `ForkBoardsTests`.
- Holding a chosen thing on the map tells its story in streams ("chosen after stream 3…"), Living mode and English only (`ThingStory`). Tests: `ThingStoryTests`. Tour and device: not run.
- Take turns keeps the table's size across boards for the session and rotates who starts (`TakeTurns.StartingTurn`, never saved). Tests: `TableSetTests`. Tour and device: not run.
- Water vs dry channel colour check under three colour-vision simulations (`ColourVision`, item 92): **finding, not fixed**: contrast 1.00–1.22:1, hue-only difference. Tests: `ColourVisionTests` (locks today's distance). Art review needed.
- Screen-reader tile labels say which way each pipe opens, English only (`TileOpenings`, item 93). Tests: `TileOpeningsTests`. VoiceOver/TalkBack: not run.

## Vision run 20261128-1201 (outside the v1 checklist)

- 6×6 fork boards measured: `ForkBoards.Generate(seed, 6)`, 40/40 unique, 7 of 40 need a guess (5×5: 14 of 100); size is not the depth lever. Tests: `ForkBoardsTests`.
- A thing solved together says so in its map caption ("You solved it together."), from the save's together marks only. Tests: `ThingStoryTests`. Tour and device: not run.
- Wet pipe channels darkened to `WetPipe` #104953 (item 92): wet vs dry ≥ 1.54:1 under all four colour-vision simulations (was 1.00–1.22:1). Tests: `ColourVisionTests`, `ThemeContrastTests`. On-screen look: not checked.
- The spring's screen-reader label names the outlets, English only (`OutletWords`, item 93). Tests: `OutletWordsTests`. VoiceOver/TalkBack: not run.

## Vision run 20261128-1301 (outside the v1 checklist)

- Linked gates measured: `LinkedForks` (5×5, two non-adjacent tiles on one axle, not wired) yields 60/60 boards that are ambiguous without the axle and unique with it; 13 of 60 need a guess after link-aware deduction (at most 4). Tests: `LinkedForksTests`.
- Nursery plants and basket plantings tell a true story on long press ("Lavender, from the nursery. You grew it from its puzzle."), Living mode and English only (`ThingStory`). Tests: `ThingStoryTests`. Tour and device: not run.
- A board that opens on someone else's turn says so to a screen reader ("Second player starts, of three.") and pulses their pip once (`TakeTurns.SpokenStart`). Tests: `StarterTurnTests`. VoiceOver/TalkBack and tour: not run.
- Turn colours checked under colour-vision simulation (item 92): **finding, fixed**: lowest pair was 1.22:1 under protanopia; honey and rose adjusted, now ≥ 1.36:1 under all four. Tests: `TurnPaletteTests`. On-screen look: not checked.
- The hint's offer on a co-player's turn is spoken ("Hint offered.", `TakeTurns.SpokenHint`, item 93). Tests: `StarterTurnTests`. VoiceOver/TalkBack: not run.

## Vision run 20261128-1401 (outside the v1 checklist)

- Axle moment measured: `LinkedForks.AxleMoment` (not wired). Seeds 0–59: neighbour-only deduction fixes median 19 of 25 cells before stalling; the axle restarts it on 55 of 60 boards; 47 then solve with no guess. Tests: `LinkedForksTests`.
- A seat added or removed mid-board keeps the current turn when that seat still exists, and undo still hands turns back (`TakeTurns.TurnAfterResize`). Tests: `JoinTableTests`, `TurnBackTests`, `TableSetTests`. Tour and device: not run.
- The take-turns token eases between turn colours over 0.18 s; instant with motion off (`TurnPalette.Blend`). Tests: `TurnPaletteTests`. On-screen look: not checked.
- Holding a water tile says which way it opens now, English only (`TileOpenings.Caption`, `LongPressCaption.AttachLive`). Tests: `TileOpeningsTests`. Tour at 150% text: not run.
- Dropped: the season letter naming the stream that turned it (the save cannot tell a stream from a nursery solve, or when the story ended).

## Vision run 20261128-1502 (outside the v1 checklist)

- Axle chapter drawn: `LinkedForkChapter.Draw` (not wired) spaces 12 of the 47 guess-free axle boards by work after the stall: 4,4,4,4,4,6,6,6,8,8,9,17. Real curve, thin firm end. Tests: `LinkedForkChapterTests`.
- A chosen thing's caption says "You finished its puzzle." once its puzzle is solved, before the together sentence (`ThingStory`). Tests: `ThingStoryTests`. Tour and device: not run.
- A board solved while taking turns fills and pulses every seat's pip and says "Solved together, all three of you." (`TakeTurns.SpokenSolved`, `TreePlay.TableSolved`). Tests: `SolvedTogetherTests`. Tour, VoiceOver/TalkBack: not run.
- A thing's water board tells a screen reader how far the water reaches ("Water reaches 5 of 9 pipes.", `WaterReachWords`), English only. Tests: `WaterReachWordsTests`. VoiceOver/TalkBack: not run.
- Ten evergreen trees stay in full leaf all year on the garden map (`GardenCatalog.IsEvergreenTree`, `SeasonLook`). Tests: `SeasonLookTests`. On-screen look: not checked.

## Vision run 20261128-1601 (outside the v1 checklist)

- Axle chapter widened to 240 seeds: `LinkedForkChapter.LargestStep` (not wired). 197 boards qualify, 15 at work 10–15, but the drawn chapter keeps the 9→17 step; drawing by work level is the next try. Tests: `LinkedForkChapterTests`.
- A chosen thing's caption says which stream its choice shaped ("Its roots held a pipe in stream 4.", `ThingStory.ShapedLine`), Living mode and English only. Tests: `ThingStoryTests`. Tour and device: not run.
- Take-turns pips wear their seat's ink, ≥ 3:1 on the card (`TurnPalette.PipInk`). Tests: `TurnPaletteTests`. On-screen look: not checked.
- Spring petals and autumn leaves drift only from deciduous trees on the map, 10 to 20 pieces (`SeasonLook.Falls`, `DriftCount`). Tests: `SeasonLookTests`. On-screen look: not checked.
- Map things tell a screen reader their story instead of "On the map" (`MapThingWords`, `GardenMapView.Speech.cs`). Tests: `MapThingWordsTests`. VoiceOver/TalkBack: not run.

## Vision run 20261128-1701 (outside the v1 checklist)

- Axle chapter drawn by work level: `LinkedForkChapter.DrawByLevel(12, 240)` gives work 4,4,6,8,9,…,15,17, largest step 2 (not wired). Tests: `LinkedForkChapterTests`.
- The protected pipe names the thing the choice grew ("This pipe is rooted in place by your quince tree from …", `LandmarkCause.Specific`), Living mode and English only. Tests: `LandmarkCauseTests`, `ReconsiderTruthTests`. Tour and device: not run.
- Take-turns screen-reader lines name the seat by its pip colour ("Honey's turn, second of three.", `TurnPalette.Name`). Tests: `SpokenTurnTests`, `StarterTurnTests`, `TurnPaletteTests`. VoiceOver/TalkBack: not run.
- The autumn river on the map shows leaves afloat only when a deciduous tree is on the map (`SeasonLook.River(season, fallingTrees)`). Tests: `SeasonLookTests`. On-screen look: not checked.
- Holding the protected pipe says why it stays, then its openings (`TileOpenings.Caption` with a cause). Tests: `TileOpeningsTests`. Tour and device: not run.

## Vision run 20261128-1801 (outside the v1 checklist)

- Axle reach measured: `LinkedForkChapter.WorkByReach(240)` (not wired). Mean work stays 5.7–6.6 at reach 2–6; reach is not a difficulty dial. Tests: `LinkedForkChapterTests`.
- The choice preview names the item the choice will root in the next stream, in the board's own words (`LandmarkCause.For(WorldAfter)`), English only. Tests: `PreviewCauseTests`. Tour and device: not run.
- Undo or redo while taking turns is spoken as a hand-back ("Back to Honey, second of three.", `TakeTurns.SpokenBack`). Tests: `SpokenTurnTests`. VoiceOver/TalkBack: not run.
- The protected tile checked under colour-vision simulation: frame ≥ 8.6:1 on its tile, fill differs from dry/wet/solved tiles (lowest 0.105, tritanopia). No colour change. Tests: `ColourVisionTests`. On-screen look: not checked.
- The restore card says when the file matches this phone's garden on name, streams, things and days (`GardenCompare.SameLine`). Tests: `GardenCompareTests`. Tour and device: not run.

## Vision run 20261128-1901 (outside the v1 checklist)

- Axle chapter shapes checked: `LinkedForkChapter.DistinctShapes` finds 12 distinct shapes among the 12 `DrawByLevel(12, 240)` boards; none is another turned or mirrored (not wired). Tests: `LinkedForkChapterTests`.
- "Solved together" is saved only when two or more seats moved (`TurnLedger.Movers`, `TreePlay.PlayedTogether`); the solved moment lights only the seats that moved. Fixes a false together mark when one person solved alone at a set table. Tests: `TurnLedgerMoversTests`, `SolvedTogetherTests`, `SpokenTurnTests`. Tour and device: not run.
- Holding the take-turns token says what a tap does ("Two at the table. Tap for three.", `TakeTurns.TableCaption`). Tests: `TableCaptionTests`. Tour and device: not run.
- Seat pips grow with the text size, 9/11/13 points (`TurnPalette.PipSize`, `PipSpacing`). Tests: `TurnPaletteTests`. On-screen look at 150%: not checked.
- A found item in the almanac adds "You chose it for this garden." when this garden's choices grew it (`Almanac.KeeperLine(item, world)`), English only. Tests: `AlmanacHereTests`. Tour and device: not run.

## Vision run 20261128-2001 (outside the v1 checklist)

- Axle board play model: `LinkedForkPlay` (tap turns both axle ends, undo, solved check; not wired). All 12 `DrawByLevel(12, 240)` boards solve by taps; fewest taps 23–41. Tests: `LinkedForkPlayTests`.
- Neighbours name new things in correct English ("An oak, new in the garden.", not "A oak"); plurals and "apple press"/"vine trellis" handled (`ItemWords`, `NeighbourNotice.Arrival`/`Waiting`). Tests: `NeighbourWordsTests`. Tour and device: not run.
- The text postcard names what was solved together ("Solved together: the quince tree and the footbridge.", `GardenPostcard`), from the save's together marks only, English only. Tests: `PostcardTogetherTests`. Share sheet on device: not run.
- Pipe inks checked against every tile they sit on (item 92): **finding, fixed**: the finished-stream teal was 2.95:1 on the protected tile under protanopia; now `MosseloraTheme.SolvedPipe` #158190, ≥ 3:1 for every pair. Tests: `ColourVisionTests`. On-screen look: not checked.
- The almanac adds "You solved its puzzle together." for a choice marked together (`Almanac.KeeperLine(item, world)`). Tests: `AlmanacHereTests`. Tour and device: not run.
- Axle board hint: `LinkedForkPlay.TapsLeft()` and `HintCell()` (not wired). Following the hint from any reachable state solves in exactly `TapsLeft()` taps; the axle is one target. Tests: `AxleHintTests`.
- Truth gate: across 48 worlds driven by real transitions, no neighbour line, postcard or almanac keeper line names an item the save doesn't hold (`SpokenTruthTests`). No false line found; no production change.
- Solved together names who starts the next board ("Solved together, both of you. Honey starts the next one.", `TakeTurns.SpokenSolved(players, nextTurn, seats)`), screen-reader caption only. Tests: `NextStarterTests`. VoiceOver/TalkBack: not run.
- Hint ring contrast: **finding, fixed**: the honey hint ring #E3A12E was 1.7–2.0:1 on every tile; now `MosseloraTheme.HintRing` #9A6410, ≥ 3:1 on every tile and Paper for all four vision simulations. Tests: `ColourVisionTests`. On-screen look: not checked.
- The hint offer names its seat ("Hint offered to Honey.", `TakeTurns.SpokenHint`). Tests: `StarterTurnTests`. VoiceOver/TalkBack: not run.

## Vision run 20261129-0001 (outside the v1 checklist)

- Axle board water reach: `LinkedForkPlay.Wet()` / `ForkBoards.WetCells` (not wired). Spring always wet; every cell wet once solved on all 12 `DrawByLevel(12, 240)` boards; none fully wet at start. Tests: `AxleWaterTests`.
- "Solved together" says "all of you" only when every seat moved ("two of the four of you", `TakeTurns.SpokenSolved(players, nextTurn, seats)`). Tests: `AllOfYouTests`, `NextStarterTests`. VoiceOver/TalkBack: not run.
- Holding the take-turns token names whose turn it is ("Two at the table, Honey's turn. Tap for three.", `TakeTurns.TableCaption(players, turn)`). Tests: `TableCaptionTests`. Tour and device: not run.
- Axle ring ink `MosseloraTheme.AxleMark` #515085: ≥ 3:1 on dry/wet/solved tiles (lowest 6.0:1) and ≥ 0.15 from every pipe ink and the hint ring under all four vision simulations (not wired). Tests: `ColourVisionTests`.
- Axle end words: `AxleWords.Caption` ("Turns with the tile in row 2, column 3."; not wired). Tests: `AxleWordsTests`.

## Vision run 20261129-0401 (outside the v1 checklist)

- "Follow the water" measured on the axle chapter: a never-look-back player (`FollowTheWater`, not wired) stalls on all 12 `DrawByLevel(12, 240)` boards at 2× and 4× the fewest taps. It doesn't separate gentle from firm levels, so it is not evidence of depth by level. Tests: `FollowTheWaterTests`.
- Truth gate reaches the journal: across 48 worlds (759 lines), the journal, memory, ending, consequence, prompt and every thing's story name only owned things, and say "together"/"puzzle" only when the save says so. No false line found; no production change. Tests: `JournalTruthTests`.
- **Finding, fixed:** joining the take-turns table restarted the board rotation, so the first player started twice running and the next person was skipped. `TakeTurns.KeepRotation` keeps the next starter when their seat still exists (`TreePlay.RememberTable`). Tests: `KeepRotationTests`. Tour and device: not run.
- The previewed choice card's edge `LeafAction` checked: ≥ 3:1 against its fill, Paper and an unselected edge in all four vision simulations (lowest 3.55:1, protanopia, against `CardEdge`). No colour change. Tests: `PreviewCardTests`. On-screen look: not checked.
- Holding the previewed choice card adds "Shown below." in English (`ChoiceWords.Caption`). Tests: `ChoiceWordsTests`. Tour, VoiceOver/TalkBack: not run.

## Vision run 20261129-0801 (outside the v1 checklist)

- "A player who looks back" measured on the axle chapter: `LookBackWalker` (water-following plus re-turning a wet cell when stuck; not wired) still stalls on all 12 `DrawByLevel(12, 240)` boards at 2× and 4× the fewest taps, so local water-following with local repair does not separate gentle from firm levels. It solves a one-turn board and a board that needs its look-back step. Tests: `LookBackWalkerTests`.
- The garden says the same after its file comes back: 51 worlds (incl. river replays) export → import with identical journal, neighbour, wish, postcard, almanac, memory-shelf and river-reach output, and byte-identical re-export. Tests: `GardenFileMemoryTests`.
- No family line asks for anything: a scan of 5,177 player-facing literals in 254 runtime files finds no guilt or pressure phrase; ten allow-listed hits are item states ("A gift is waiting"), navigation ("Tap to come back") or reassurance after a long absence. Tests: `NoGuiltTests`.
- **Finding, not fixed:** the beyond-the-mist stretch name lies under the evening shade, snow veil, season grade and day-light wash, so it drops to 1.69:1 at midnight in winter (316 of 384 quarter-hours × seasons below 4.5:1). Even the house Ink only reaches ~2.0:1; the fix is to draw it above the day-light layer and look at it on the simulator. Pinned in `NightSignTests`.
- **Finding, fixed:** the garden file dropped `riverReplays`, so a restored garden lost the river stretches earned by replays. Now written, read and guarded for every future snapshot field. Tests: `GardenFileFieldsTests`. Restore on device: not run.

## Vision run 20261129-1201 (outside the v1 checklist)

- **Finding, not fixed:** in 11 of the 33 reactive boards the tile a choice protects already starts solved, so the protection saves no taps (chapters 1–5; average 0.97 taps saved). Moving the pin changes saved and matched-control boards, so it needs a decision. Pinned in `ProtectedTileTests`.
- Old saves tell the truth: 15 v1/v2/v3 saves restored (6 advanced afterwards), 520 journal, neighbour, postcard and almanac lines, none names anything the save doesn't hold. Tests: `MigratedTruthTests`.
- Nobody wins at the table: a scan of 5,177 runtime literals and 88 take-turns captions finds no ranking or "faster than" line (3 allow-listed non-player hits). Tests: `NoContestTests`.
- **Finding, fixed:** take-turns pip inks fell below 3:1 under colour-blindness simulations (sky 2.89:1 under protanopia, honey 2.98:1 under deuteranopia); `TurnPalette.PipInk` now reaches 3:1 under all four. Sage/rose seats 0.145 apart under deuteranopia stays pinned. Tests: `SeatColourVisionTests`. On-screen look: not checked.
- A frozen garden file from 2026-11-29 must import with the same facts and re-export byte for byte in every later build. Tests: `GoldenGardenFileTests`. Restore on device: not run.

## Vision run 20261129-1601 (outside the v1 checklist)

- A pin that always saves a turn: `ReactiveWatercourses.CandidateAnchor` (not wired) moves only the 11 no-op protected tiles; every board then saves 1–3 taps (average 1.39) and the three choices stay distinct. Wiring needs a founder decision (saves, matched control). Tests: `PinThatMattersTests`.
- A visitor says what brought it: the almanac adds "They came for the four flowers you grow." and similar lines, counted from the save as `Welcomes` counts (`Visitors.CameFor`), English only. Tests: `VisitorCameForTests`. Tour and device: not run.
- **Finding, fixed:** sage and rose seats were 0.145 apart under deuteranopia; rose is now #8E5D66 (was #8F5E66), 0.152 apart, so every seat pair clears 0.15. Tests: `SeatColourVisionTests`. On-screen look: not checked.
- **Finding, fixed:** the almanac's not-yet text used a faded ink at 3.10:1 and 2.56:1 on Paper; it now uses the solid `MosseloraTheme.PencilInk` #78695B, at least 4.69:1 under all four colour-vision simulations. Tests: `PencilInkTests`. On-screen look: not checked.
- An unseen visitor's almanac row starts "Not seen yet." (`Visitors.Row`), so seen and unseen differ in words, not only ink. Tests: `VisitorRowTests`. VoiceOver/TalkBack: not run.

## Vision run 20261129-2001 (outside the v1 checklist)

- Pin reasoning gain measured: on all 33 reactive boards neither today's pin nor the `CandidateAnchor` pin lets neighbour-only deduction fix any other tile (gain 0). The pin's value is taps saved, not a new first thought. `ReactiveWatercourses.CandidateBoard` (not wired). Tests: `PinReasonTests`.
- A chosen thing's almanac line says when it was chosen ("You chose it in spring, after stream 3."), using the season shown while choosing, English only (`Almanac.KeeperLine(item, world)`). Tests: `AlmanacHereTests` (whole-garden truth). Tour and device: not run.
- With the take-turns table set for two or more, the village choice heading reads "Choose together" (English; `ChoiceWords.Heading`). Tests: `ChoiceWordsTests`. Tour and device: not run.
- **Finding, fixed by hiding:** the beyond-the-mist name is drawn only when it reads at 4.5:1 (`FarSign.Readable`): about 10:15–16:00 in spring–autumn, never in winter (2.75:1 at noon under the snow veil). Tests: `NightSignTests`. On-screen look: not checked.
- Restart stream is undoable: Undo after a restart brings the board back (`WorldModel.Restart`); no save-schema change. Tests: `RestartUndoTests`, `UndoHistoryTests`. Tour and device: not run.

## Vision run 20261130-0801 (outside the v1 checklist)

- Every base water puzzle opens with at least two legal first moves (measured on all 12 base boards: 7 or 14 turnable tiles each, none fewer than two). A regression guard for future boards; not a new player feature. Tests: `FirstMoveChoiceTests`. Tour and device: not run.
- Hand-off and turn lines (`TakeTurns`: table caption, spoken turn, back-to-turn, hint, solved-together) never use ranking or pressure words, checked for 1 to 5 seats in English. Tests: `HandOffWordsTests`. Tour and device: not run.

## Vision run 20261130-1201 (outside the v1 checklist)

- Every shipped base water puzzle (12 boards) is fingerprinted by a fixed 64-bit FNV-1a hash over its name, layout, opening, stored solution, anchor and environmental rule, so an update cannot silently change a puzzle a saved garden references. A durability guard; no visible change. Tests: `ShippedBoardPinTests`. Tour and device: not run.

## Vision run 20261130-1601 (outside the v1 checklist)

- The focused hint says why: in English, the spoken second-stage clue adds "It can only face one way: any other turn spills water off the edge." or "…can't join its neighbours." (`HintReason`), and "It joins the water already running." only for a tile touching wet water. On all 45 boards every hinted tile gets a true edge or neighbour reason. Tests: `HintReasonTests`. VoiceOver/TalkBack: not run.
- With gentle motion off, a solved board keeps the stream the player made as a still shade deepening from spring to outlet (`StillBloom`, max 35% mix; lightest-to-deepest luminance 0.88→0.80). Tests: `StillBloomTests`. On-screen look: not checked.
- A saved step-1 or step-2 hint restores and finishes on its stored tile, never a recomputed one. Tests: `HintCarryTests`.
- **Finding, dropped:** preferring a deducible tile for the hint changes nothing: the old pick already is one in all 45 openings, 1,814 one-tile-off states and 466 hint-walk steps, because local deduction alone fixes every non-anchored tile on every board (272 by the edge, 268 by neighbours). The hint cannot teach a deeper step because the boards hold none.
- **Finding:** take-turns exists only in the tree puzzles; the water board has no table. Needs a spec, not a 20-minute change.

## Vision run 20261130-2001 (outside the v1 checklist)

- **Finding:** all 276 distinct 4×4 single-stream layouts have exactly one solution and are solved by neighbour deduction alone. None needs a one-tile trial, so depth can't come from more 4×4 stream boards (`StreamCensus`, not wired). Tests: `StreamCensusTests`.
- Every village choice opens a different next board: 33 pairs over 11 chapters, all differing in starting turns. **Finding, not fixed:** catalog index 3, ShadeTree vs Flowers, is the same puzzle (same layout and protected cell) with a different shuffle. Tests: `ChoiceChangesBoardTests`.
- Everyone at the take-turns table gets a first move: starts stay within one per seat across 200 seeded sessions with 2,113 resizes, and the next starter is kept whenever their seat remains. Tests: `TableFairnessTests`.
- Pipe, hint-ring and axle inks stay ≥ 3:1 on the still shade at every mix weight under all four colour-vision simulations (lowest about 3.45:1, SolvedPipe, protanopia). Tests: `StillShadeInkTests`. On-screen look: not checked.
- The fullest reachable garden exports to 12,865 bytes (1.23% of the 1 MiB cap), imports with the same summary and re-exports byte for byte. Tests: `FullGardenFileTests`. Restore on device: not run.

## Vision run 20261201-0001 (outside the v1 checklist)

- **Finding:** all 4,324 distinct 5×5 single-stream layouts have exactly one solution and are solved by neighbour deduction alone, as at 4×4, so bigger single streams won't add reasoning depth (`StreamCensus5`, not wired; reproduces the 4×4 census exactly). Tests: `StreamCensus5Tests`.
- The text postcard says what was made in words after the emoji ("1 tree planted · 1 thing built · 2 flower patches sown"; no line before the first choice). English only. Tests: `PostcardWordsTests`. Share sheet and device: not run.
- Every take-turns line (69 distinct, 1–5 players) reads aloud for a seven-year-old: ≤ 12 words a sentence, ≤ 8 letters a word (seat colours excepted), no digits, no exclamation marks. No wording changed. Tests: `TableReadAloudTests`.
- A living garden's postcard names its season by progress ("🍂 Autumn in the garden"; Puzzle Only has none). Tests: `PostcardSeasonTests`. Share sheet and device: not run.
- A garden file curled by a chat app still restores: on a Malformed or ChecksumMismatch failure, `TryImport` retries with quotes, line endings and invisible characters repaired, and the checksum still has to match. A leading non-breaking space now restores. Tests: `PastedGardenFileTests`, `GardenTransferTests`. Real messaging apps: not measured.
- The difficulty chooser says what it changes: "Leaves" (logic kinds), "Size" (size grows at every level), otherwise "Level". Only water changes, to "Level", since its levels 2 and 3 are both 4×4. Tests: `SizeStepTests`. Unity editor and device: not run.
- Each level button's long-press caption now starts with the chooser's own word ("Size 2. Tap to choose it.") instead of "Leaves" for every kind. Tests: `ChooserWordsTests`. Screen reader and device: not run.
- The first take-turns seat is "leaf" instead of "sage", so every seat name is an everyday word. The read-aloud guard no longer exempts seat names. Tests: `SeatNameTests`, `TableReadAloudTests`. No child has heard it.
- Chooser colours checked for every eye: the lowest pair is the EarthInk numeral on QuietAction under deuteranopia, at 4.74:1 (minimum 4.5). No colour changed. Tests: `ChooserContrastTests`.
- "This week's deeper board" checked: for every weekly kind, the weekly board measures above level 1 and not below level 2 (156 boards each). Two findings, not fixed: for a player already on level 3, the weekly board is the same tier, and Doorstep's level-2 leaves average below level 1 (1.92 vs 2.01). Tests: `DeeperBoardTests`.
- The weekly logic boards (Sudoku, Sums, Doorstep) now measure the deepest leaves: `WeeklyBoard.Deal` searches from the week's seed, as a chosen level does. Before, 42, 55 and 98 of 156 weekly boards measured fewer than 3 leaves. Tests: `WeeklyLeavesTests`. Device: not run.
- The weekly sheet says "deepest", never "deeper": menu "This week's deepest boards", title "Deepest boards", and a kind's button adds "the level you chose" only when the player's level is already the deepest. Tests: `WeeklyWordsTests`. Unity editor and device: not run.
- Every weekly sheet string reads aloud for a seven-year-old (no digits, ≤ 12 words a sentence, ≤ 8 letters a word). Tests: `WeeklyWordsTests`. No child has read it.
- The weekly card names its kind ("This week's Sudoku board"). Tests: `WeeklyWordsTests`. Not seen on screen.
- Holding a weekly kind button says what it opens ("Sudoku board at the deepest level. No timer."). Tests: `WeeklyWordsTests`. Screen reader and device: not run.

## Vision run 20261202-0102 (outside the v1 checklist)

- **Finding:** a village choice changes how many taps the next water board needs in 9 of 11 chapters, by at most 2 taps; Bridge is the gentlest most often (4 chapters, 175 taps in total against 177 and 180), but no choice is always the gentlest (`ChoiceEffort`, not wired). Tests: `ChoiceEffortTests`.
- The text postcard names the pipe the latest choice holds ("A pipe in stream 5 is rooted in place by the horse chestnut."), only when the saved board variant proves it; English only. Tests: `PostcardCauseTests`. Share sheet and device: not run.
- The choice heading, card captions and cause lines (212 strings) read aloud for a seven-year-old (≤ 12 words a sentence, ≤ 8 letters a word, choice and item names excepted); none failed. Tests: `ChoiceReadAloudTests`.
- Nonogram clue numbers read at arm's length: active clues #4A3A2A at ≥ 5.29:1 on the bed (was 2.95:1), finished clues #6E5A44 at ≥ 3.16:1 (was 1.50:1), under all four colour-vision simulations. Tests: `ClueInkTests`. On-screen look: not checked. **Finding, not fixed:** `SowBoard.cs` "Distance" labels (and possibly `PlotsBoard.cs:63`) also draw `EarthInk` text straight on the bed.
- A copied and restored garden sends the same postcard and cause line (39 gardens, 34 with a cause line). Tests: `PostcardRestoreTests`. Restore on device: not run.
- The twelve base chapter boards are measured for work (size, tiles that can turn, misaligned tiles) and pinned so none steps back unnoticed. Measure only: not wired into play. Tests: `ChapterCurveTests`. Unity editor and device: not run.
- Orin's rain forecast now says "If the season holds, it'll reach us by tomorrow.", because a season turn can make the old promise false. Tests: `ForecastSeasonTests`, `RiverWeatherTests`. On-screen look: not run.
- Mira's thank-you says "some of them with family beside you" (trees solved at the take-turns table) or "some of them with a hand from family" (trees a relative helped with); alone play keeps the original letter. Tests: `WishFamilyTests`. Device: not run.
- Sowing distance numbers and the basket count on the bed, and plot clue markers, use inks with ≥ 4.5:1 contrast under four colour-vision checks (distance numbers were 2.90:1). Tests: `BedLabelInkTests`. On-screen look: not run.
- Holding a sowing bed or the basket shows its true seed count and whether it is ready; the hardest tier's beds hold up to 8 seeds, which is what is shown. Tests: `SowWordsTests`. Device: not run.

## Vision run 20261205-0101 (outside the v1 checklist)

- **Finding:** the pending pin rule (`CandidateBoard`) would not end the one choice pair that changes only the shuffle (chapter index 3); its pin differs in 31 of 33 pairs against production's 30. Measure only, not wired. Tests: `CandidateChoiceTests`.
- The almanac keeper line says who helped ("Nana helped with its puzzle.") when a relative really helped with that choice's puzzle; otherwise unchanged. Tests: `AlmanacHelpedTests`. Not seen on screen.
- The almanac counts only real finds: a key needs exactly two ASCII digits, so damaged keys like `tree-+5` no longer inflate the total. Tests: `AlmanacKeyTests`.
- Every garden note fits a 110-character lock-screen budget (longest 90) with no pressure words. Tests: `NoteWordsTests`. Real lock screen: not run.
- The cutting note reads in good English ("An almond tree cutting…", "A cutting of poppies…"). Tests: `NoteWordsTests`, `GardenNoteTests`. Device: not run.
- **Finding:** 26 of the 45 authored board presentations have no single clockwise tap from the start that raises the connected-tile count (stream-05, 08, 09, 11 all four; others listed in `FirstTapHelpTests`). Connected count is a proxy; no board was changed. Measure only. Tests: `FirstTapHelpTests`.
- The memory shelf is gated: a first is kept only when it truly happened, a fresh garden's shelf is empty, and the shelf is identical after save and restore. No mismatch found. Tests: `MemoryShelfTruthTests`.
- The garden file is gated against holding seat, player, turn or child data (51 snapshot members checked, empty allowlist). Tests: `NoSeatDataTests`.
- Unfound shelf slots are drawn in PencilInk at 0.80 alpha (>= 3.2:1 for every eye; was about 1.2:1). Tests: `ShelfSilhouetteTests`. **Look not seen on a screen**; may read heavy.
- An unfound shelf slot says which first it is ("Not yet: your first letter.") in the toast, long-press and node name. Tests: `ShelfSpokenTests`. Screen reader: not run.

## Vision run 20261209-2031 (outside the v1 checklist)

- A replay of an own water thing never deals the solved stream dealt just before it (`ReplayBoards.FreshWaterSeed`, last stream kept per garden on this device). Before: 52 of 1,920 back-to-back everyday replays repeated a stream (only 20 distinct 3×3 streams exist), 20 and 16 of 2,160 at tiers 1 and 2; after: 0. First plays are unchanged. Tests: `FreshReplayTests`. Unity editor and device: not run.
- **Finding, not fixed:** 13 kinds of per-garden memory live only in device `PlayerPrefs`, so a garden file restored elsewhere loses them (crowns and grown size, mossy stones, season tales, wish thank-yous and more). `DeviceMemoryTests` names each and fails on any new or vanished key. Moving them into the file needs a founder save-schema decision.
- The cottage table says its count in words up to ninety-nine ("Twelve fruit in your basket", "One jar of jam in your pantry"), digits from 100. Tests: `TableWordsTests`, `SharedFoodTests`. No child has read it.
- Every "not yet" mark in the book (almanac items, pairings, visitor dots and rows, memory shelf) uses one ink, `PencilInk` at 0.80 (≥ 3.22:1 for every eye; the almanac, pairings and visitors were about 1.2:1). Tests: `ShelfSilhouetteTests`. **Look not seen on a screen;** the almanac may read heavy.
- An unfound almanac thing no longer tells a screen reader its hidden name: the cell says "Not found yet. In the nursery now." (`Almanac.Spoken`). Tests: `AlmanacSpokenTests`. Screen reader and device: not run.

## Vision run 20261210-0101 (outside the v1 checklist)

- **Bug fixed:** a new letter is always noticed. "Read" was one device-wide count compared with the kept letters (capped at 20), so after 20 read letters the 21st never got its dot, sealed envelope or garden note. Now a per-garden fingerprint of the newest letters read (`LetterMarks`). Tests: `LetterMarksTests`. Unity editor and device: not run.
- **Bug fixed:** a second garden on the same device no longer inherits the first garden's read count (its first letters showed as already read). Same change, key `evergrove:letters-mark:<garden>`, listed in `DeviceMemoryTests`.
- The garden note for a waiting letter is said by Mira when the letter is signed Orin; before, Orin announced his own festival and thank-you letters ("There's a letter in your box from Orin"). Tests: `LetterVoiceTests`.
- Gate: every board (12 base, 33 variants) opens incomplete with work to do; the 4×4 boards open with under half their tiles carrying water. Finding recorded: 3×3 base boards open with 3–5 of 9 tiles already turned right. Tests: `OpeningWorkTests`. No board changed.
- Gate: the hint ring and axle mark hold 3:1 on all six tile states for all four vision types (worst: hint ring on the focused hint tile, deuteranopia, 3.05:1, a thin margin). Tests: `MarkContrastTests`.

## Vision run 20261211-0101 (outside the v1 checklist)

- An own water thing's board always opens with at least three tiles to turn (`ReplayBoards.DealWater`); 26 of 4,000 everyday seeds opened one or two turns from done and now step to another board. Tests: `EverydayWorkTests`. Device: not run.
- **Truth fixed:** with the day light off (no weather drawn), Orin no longer forecasts rain and Mira's while-away line names no weather ("Since you were last here, the garden looked after itself."). Tests: `WeatherShownTests`, `LineBankTests`.
- Gate: the water and stream-path generators are pinned by digest, and a sent board round-trips to the same board, so a puzzle sent to family stays the puzzle they solved. Tests: `SentBoardStableTests`.
- With gentle motion off, a rainy, snowy or hot day gets a still wash on the map (Ink on Paper ≥ 8.54:1 for every eye). Tests: `WeatherLookTests`. **Not seen on a screen.**
- The day's weather (or a rainbow) is on the map as words for a screen reader ("Rain today."). Tests: `WeatherLookTests`. Screen reader: not run.
