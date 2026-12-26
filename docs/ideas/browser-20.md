# Twenty browser game inspirations

2026-12-26 · The first three have independent Godot projects linked below. The remaining seventeen are implemented in [Pocket Atlas](../../games/pocket-atlas/), which builds separate desktop packs from a shared Godot project. Reference titles identify mechanics for study. All art, puzzles and code must be original. No store-demand claim or change in production queue.

| Rank | Reference | Working title | Registry owner | Intake | First test |
|---:|---|---|---|---|---|
| 1 | Sugar, Sugar | [Rain Garden](../../games/rain-garden/) | IR-604 | New | Can players route two streams without a tutorial? |
| 2 | Bloxorz | [Stone Passage](../../games/stone-passage/) | IR-605 | New | Can players predict the footprint of the next roll? |
| 3 | Factory Balls | [Porcelain Studio](../../games/porcelain-studio/) | IR-606 | New | Do players use overlapping masks deliberately on a second piece? |
| 4 | Raft Wars | [Island Duel](../../games/pocket-atlas/modes/04.gd) | IR-298 | Merged | Will pairs request a rematch? |
| 5 | Little Alchemy 2 | [Tiny Civilization](../../games/pocket-atlas/modes/05.gd) | IR-607 | New | Do players discover five recipes without random tapping? |
| 6 | 2048 | [Merge Orbit](../../games/pocket-atlas/modes/06.gd) | IR-087 | Merged | Can players predict a two-step cascade? |
| 7 | Learn to Fly 2 | [Paper Flight](../../games/pocket-atlas/modes/07.gd) | IR-448 | Merged | Will players change a fold after a miss? |
| 8 | Connections | [Hidden Family](../../games/pocket-atlas/modes/08.gd) | IR-261 | Merged | Do independent players agree the illustrated groups are fair? |
| 9 | Line Rider | [Draw the Journey](../../games/pocket-atlas/modes/09.gd) | IR-324 | Merged | Will players voluntarily refine a completed track? |
| 10 | A Dark Room | [The Last Lighthouse](../../games/pocket-atlas/modes/10.gd) | IR-395 | Merged | Will players return for the next chapter? |
| 11 | Wordle | [Word Detective](../../games/pocket-atlas/modes/11.gd) | IR-091 | Merged | Do clues reduce abandonments? |
| 12 | Cookie Clicker | [Clockwork Village](../../games/pocket-atlas/modes/12.gd) | IR-063 | Merged | Can players find a bottleneck after reopening? |
| 13 | Strands | [Word Trails](../../games/pocket-atlas/modes/13.gd) | IR-262 | Merged | Can players find a route without guessing? |
| 14 | Kingdom Rush | [Garden Guardians](../../games/pocket-atlas/modes/14.gd) | IR-078 | Merged | Do players discover a plant synergy unaided? |
| 15 | GeoGuessr | [Where on Earth?](../../games/pocket-atlas/modes/15.gd) | IR-096 | Merged | Can a small licensed pack support repeated play? |
| 16 | The Impossible Quiz | [Think Twice](../../games/pocket-atlas/modes/16.gd) | IR-608 | New | Do players describe the answer as fair after the reveal? |
| 17 | Run 3 | [Gravity Tunnel](../../games/pocket-atlas/modes/17.gd) | IR-290 | Merged | Can players read the next landing surface? |
| 18 | World’s Hardest Game | [Perfect Timing](../../games/pocket-atlas/modes/18.gd) | IR-609 | New | Do players improve after studying a cycle? |
| 19 | Canabalt | [Rooftop Dusk](../../games/pocket-atlas/modes/19.gd) | IR-289 | Merged | Will players retry the same route to improve? |
| 20 | QWOP | [Wobbly Olympics](../../games/pocket-atlas/modes/20.gd) | IR-610 | New | Can players finish a first event within three tries? |

Island Duel uses IR-298 as its home, with IR-586 covering shared-device wind duels. Garden Guardians enriches IR-078, with IR-386 retained for tile placement. Related entries retain their own scopes. Preserve one listing per search intent.

## Verification and scope

The first three projects share a vendored Pocket board shell v1.0. Each contains independent scenes, gameplay, stage progression and local save names. The implementation uses original procedural graphics and synthesized cues. Run [the build checks](../../tools/browser_trio/build.py) with Godot 4.8. The release archive contains desktop content packs. No app signing, store upload or mobile device validation is implied.

The repository skill index was reviewed. The listed external gamedev puzzle, UI and headless-testing modules were unavailable in this workspace. QA used direct GDScript tests, scripted input, geometry checks and approximations from the drawing commands. These are not device captures. No claims about live store rank or competitor superiority. Validate with adults aged 40+ before promoting any listing.

## Pocket Atlas builds

Entries 4–20 each have 12 stages, local progression, illustrated vector UI, help and pause. [Build and verify all 17](../../games/pocket-atlas/build_tools/build.py) in Godot 4.8. The first three titles each have 24 stages, for 276 stages across the original twenty. The Ricochet Cove games are outside this list.

These are English desktop playtests. Hidden Family uses word tiles. Where on Earth? uses a schematic map, flag colors and written clues instead of a photo library. Wobbly Olympics is a balance-and-rhythm game. Draw the Journey uses movable rail samples. Stages and rules are original, and no reference assets are included. Player tests and native store releases are outstanding. Keep the registry IDs as the owners of these concepts and use the implementation links above as the host map.

### Reproduce the collection

From the repository root with Godot 4.8 Standard on PATH, run `python3 tools/browser_trio/collection.py /absolute/output/folder`. The resulting Foundry20.zip includes instructions and one PCK per game. The tests exercise scripted solutions to 276 stages, 14,100 randomized inputs across both groups, package loading and icon resolution. The stage scripts use known answers or automated strategies and do not establish player retention, human difficulty or physical-device performance.
