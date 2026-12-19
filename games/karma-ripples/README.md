# Ripples

Godot 4.7.2 prototype for research, not a release. Demand and age fit for adults 40+ are not validated, and no player has tested it yet.

Ripples is MM-007 from the mindful-mechanics concept list. A village square runs a fixed 60-second loop of eight villagers. Without help it jams. Before Play you place one intention on one villager at one moment. The loop then runs the same way every time. At the end, the upset count and a cause-to-effect list show what led to what. You cannot move anyone.

## Status

- Prototype, ready for playtest sessions with adults 40+ (see `docs/playtest.md`, not yet run).
- 63 scenes: 3 handmade, 60 generated from four solution families.
- **Open design issue:** no single intention kind is capped at half the scenes yet. Round 4 changed the hold-back rule and the sitters; hold back the insult now fully solves 36 of 63 (57%) and patience 32 (51%). See "Intention cap".
- Store listing: draft, not release approved (`docs/store/en-US.json`, `docs/store/STORE.md`).
- Web playtest export preset only (`export_presets.cfg`). The preset excludes `tests/*` and `docs/*` from the export. No iOS or Android preset and no signing.

## How to play

- **Villager**: tap a villager on the square, or tap the Villager button to step through the eight.
- **Intention**: tap the Intention button to step through Patience, Hold the door, Hold back the insult and Offer help.
- **Moment**: move the timeline to a moment in the 60-second loop (shown as seconds).
- **Place**, then **Play** (runs the loop) or **Step** (one half-second at a time). Restart clears the run.
- Pace (Settings): Slow is one tick a second; Normal is two ticks a second.
- **Menu**: Scenes (unlocked one at a time: solving a scene opens the next), Settings (Pace, Text size 100/125/150%, Reduce motion), How to play, Restart.
- Circles are calm, squares are irritated, triangles are upset. A ring marks the villager you chose. "What caused what" lists each cause and its effect as the loop runs. The status line shows the time and the upset count.
- Hints: after three unsolved runs of the same scene, a question appears. After six, a plainer hint.

## Layout and accessibility

- Portrait phones (320 x 568 up): square, then controls, all on screen at 100% text. Landscape: square on the left, controls on the right.
- Text size 100%, 125%, 150% rescales every label and button from one theme.
- How to play is a short dialog sized to its text: centred, never more than 90% of the screen, with its Next or Start button directly under the text. At 150% its text scrolls inside the dialog; the button stays on screen.
- Reduce motion turns off the decorative snap rings and the dialog fades. The rules do not change.
- Every button is at least 48 px tall. The square's cells are about 36 px on a 320 px phone, so tap a villager there or use the Villager button.

## Verify

Run from this folder (the Godot binary path matches the monorepo setup):

```sh
G=/Volumes/SSD/godot-4.7.2/Godot.app/Contents/MacOS/Godot
timeout 180 $G --headless --path . --editor --import --quit
for t in tests/test_*.gd; do timeout 600 $G --headless --path . --script res://$t; echo "exit $?"; done
```

Screenshots (needs a window, not headless; about 2 minutes):

```sh
timeout 420 $G --path . --windowed --resolution 200x200 --script res://tests/capture_screens.gd -- "$PWD/docs/screenshots"
```

Dev tools (not in the test run):

- `tests/tool_kinds.gd`: for each scene, which intention kinds fully solve it (any villager, every 8th tick, as `test_levels.gd`), and the per-kind totals. About 1 minute.
- `tests/tool_trace.gd`: prints the event log of one scene, with or without one placement (`-- <scene> <villager> <kind> <tick>`); `-- <scene> full <kind>` lists every full placement at every tick.
- `tests/tool_search.gd`: searches generator attempts for scene indices and prints the accepted table for `scripts/karma_attempts.gd`. Pass the range as `-- <from> <to>`.
- `tests/tool_measure.gd`: enumerates every legal placement (120 ticks) for each scene and prints the outcome table below. It takes about 40 minutes for all scenes; run it in index ranges (`-- <from> <to>`) in parallel.
- `tests/tool_scene_shot.gd`: screenshot of one scene after its recorded solution and 10 ticks.

Last recorded results (this worktree, round 4 build; exit code 0 for each):

| Script | Exit | Summary line |
| --- | --- | --- |
| tests/test_rules.gd | 0 | Ripples rules: 1716 checks, 0 failures |
| tests/test_levels.gd | 0 | Ripples levels: 594 checks, 0 failures (63 scenes, 73 s) |
| tests/test_progress.gd | 0 | Ripples progress: 54 checks, 0 failures |
| tests/test_scene.gd | 0 | Ripples scene: 274 checks, 0 failures |
| tests/test_layout.gd | 0 | Layout audit: 460 checks, 0 failures |
| tests/test_fold.gd | 0 | Fold audit: 235 checks, 0 failures |
| tests/test_contrast.gd | 0 | Contrast: 12 checks, 0 failures |

No SCRIPT ERROR, Parse Error or ERROR: lines in any run.

## Solution families

Every scene records its intended family (`family`): the one intention kind that is its designed solution, driven by its own trouble thread.

| Family (intended kind) | Trouble thread | Scenes | Designed fix |
| --- | --- | --- | --- |
| hold_door (Hold the door) | a sitting villager in a lane, bumped by the rusher; they carry letters and never leave; a blocker waits past their side cell. The sitter is not anchored, so it can step aside | 16 (incl. handmade 2) | hold the door early: the sitter steps aside, so there is no bump |
| patience (Patience) | the same lane, but the sitter is anchored (it cannot step aside) and leaves in time; a second sitter further along has its own partner | 16 (incl. handmade 1) | patience on the rusher: it waits for the sitter to leave, so neither bump happens |
| hold_insult (Hold back the insult) | a first speaker who starts upset (tension 6) | 16 (incl. handmade 0) | hold back their insult at the start: the held snaps stop the cascade while the speaker calms |
| offer_help (Offer help) | an anchored carrier bumped in the lane drops the letters; its sitter lingers until tick 30 | 15 | offer help during the drop, which clears the drop and the tension |

Every family shares a snap tail: the root snaps a walker, the walker carries the grudge away and plants it on a second pair, and in bands 3 and up on a third pair. Families rotate, so no two neighbouring scenes share one. Scene i (3 to 62) gets family `(i - 2) mod 4`.

Combined scenes (bands 4 and 5, patience family): the victim also carries letters. Only patience on the rusher resolves both the bump and the drop (`combined: true`, four scenes).

**Honest limit.** The families still overlap. Hold back the insult also resolves the 15 offer-help scenes, 4 hold-the-door scenes and handmade scene 1: a bumped carrier sits at tension 4 and calms within the 16-tick hold, because held snaps stop it raising anyone while it decays. Patience also resolves the 14 offer-help scenes, since patience shifts its villager down by two at its tick. `tests/tool_kinds.gd` prints every kind's solvers for every scene.

## Intention cap (round 4)

The goal is that no single intention kind fully solves more than 50% of all 63 scenes (31 of 63), at any villager or tick. **Not reached.** The best value reached is 36 of 63 (57%), set as `INTENTION_CAP_SCENES` in `tests/test_levels.gd` so the test guards against regression.

What changed in round 4 (all in `scripts/`):

- **The rule (`karma_rules.gd`, `_try_snap`).** Holding back an insult used to take one point of tension off the held villager, so three held snaps calmed a tension-7 victim. Now a held snap prevents that one snap and gives no calm: the held villager's tension is unchanged by the hold, and the hold does not count as a raise. Other sources of tension (bumps, stuck, a dropped load) are untouched by it. `test_rules.gd` checks this on scene 4.
- **Anchored sitters (`karma_rules.gd`, `_walk`; `karma_families.gd`).** Hold the door only moves a sitter who is not anchored. The sitters of the patience and offer-help families are anchored, so the door cannot clear their bump; hold-the-door sitters are not.
- **Offer-help sitter lingers to tick 30** (it was arrival + 2 to 4), so patience on the rusher cannot wait it out inside its 16-tick window.
- **Generated attempts re-searched** for scenes 3 to 62 with `tests/tool_search.gd`, under the same targets. Scenes 0 to 2 keep their recorded solutions.

Per-kind counts (every 8th tick, all 8 villagers, `tests/tool_kinds.gd`):

| Intention | Round 3 | Round 4 | Share of 63 (round 4) |
| --- | --- | --- | --- |
| Hold back the insult | 56 | 36 | 57% |
| Patience | 33 | 32 | 51% |
| Hold the door | 41 | 18 | 29% |
| Offer help | 16 | 16 | 25% |

Why 50% is not reached: the insult's 36 are its own 16 scenes, the 15 offer-help scenes (a decaying carrier can satisfy them inside the hold), four hold-the-door scenes and handmade scene 1. Patience's 32 are its own 16 plus 14 offer-help scenes, plus scenes 0 and 2. Getting either under 31 needs the offer-help family redesigned so that neither a hold nor a calm of two resolves it, which was not done this round.

## Ramp (10-scene buckets)

`tests/tool_measure.gd`, all 120 ticks. Full-solution share is the share of all legal placements (3840 per scene: 8 villagers x 4 intentions x 120 ticks) that end with 0 upset. Chain lines is the number of cause-to-effect lines in the no-intention run. Threads counts the trouble threads in each scene.

| Scenes | Full-solution share | Mean threads | Mean chain lines | Chain lines min-max | Partial villagers min-max |
| --- | --- | --- | --- | --- | --- |
| 0-9 | 1.03% | 3.2 | 87.8 | 79-101 | 3-8 |
| 10-19 | 0.41% | 3.5 | 86.3 | 77-124 | 3-7 |
| 20-29 | 0.59% | 3.5 | 83.2 | 78-93 | 4-8 |
| 30-39 | 0.41% | 4.6 | 82.8 | 79-96 | 4-8 |
| 40-49 | 0.54% | 5.1 | 87.6 | 78-119 | 3-8 |
| 50-59 | 0.36% | 5.3 | 83.5 | 78-94 | 3-8 |
| 60-62 | 0.17% | 5.0 | 92.0 | 79-118 | 5-7 |

The ramp still rises the intended way. Full share falls from 1.03% in scenes 0 to 9 to 0.17% in scenes 60 to 62. Mean threads rise from 3.2 to 5.0. Mean chain lines are 87.8 in the first bucket and 92.0 in the last. Partial villagers reach 3 or more in every scene. `tests/test_levels.gd` checks the first-to-last direction on its own run (every 8th tick, so its figures differ slightly from this table).

## Scene targets and the twist

- Per scene (`tests/test_levels.gd`, evaluated at every 8th tick: 480 placements per scene): no intention ends in meltdown (3 or more upset); the recorded solution leaves 0 upset; at least 4 partial placements across at least 2 villagers (at least 3 in scenes 43 and up); full placements under 10%; and the family's intended kind fully solves the scene.
- The twist (`tests/test_rules.gd`, all 63 scenes): the **blow-up** is the moment the last villager turns upset in a no-intention run. The **loudest** villager is the last snapper before it. Each of the four intentions on that villager at that tick is **not** full (the lowest result across all scenes is 2 upset). The recorded **letting-go** solution is an earlier placement that is full (0 upset) in every scene.

## Full outcome table (all 120 ticks)

Full, partial, none and worse are counts out of 3840 placements per scene.

| Scene | Title | Family | Threads | Baseline upset | Chain lines | Full | Partial | None | Worse | Partial villagers | Full share |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 0 | Bread Day | hold_insult | 3 | 4 | 92 | 207 (5.4%) | 176 | 3457 | 0 | 8 | 5.4% |
| 1 | Rain at the Well | patience | 3 | 4 | 94 | 16 (0.4%) | 61 | 3763 | 0 | 7 | 0.4% |
| 2 | Fair Day | hold_door | 2 | 4 | 101 | 42 (1.1%) | 38 | 3760 | 0 | 4 | 1.1% |
| 3 | Fish Day 1 | patience | 3 | 4 | 89 | 7 (0.2%) | 64 | 3769 | 0 | 7 | 0.2% |
| 4 | Dye Vats 2 | hold_insult | 3 | 4 | 79 | 1 (0.0%) | 5 | 3834 | 0 | 5 | 0.0% |
| 5 | Chapel Steps 3 | offer_help | 4 | 4 | 88 | 62 (1.6%) | 62 | 3716 | 0 | 5 | 1.6% |
| 6 | Clay Pit 4 | hold_door | 4 | 4 | 79 | 6 (0.2%) | 69 | 3765 | 0 | 5 | 0.2% |
| 7 | Net Mending 5 | patience | 3 | 4 | 92 | 5 (0.1%) | 46 | 3789 | 0 | 3 | 0.1% |
| 8 | Lamp Lighting 6 | hold_insult | 3 | 4 | 79 | 1 (0.0%) | 109 | 3730 | 0 | 8 | 0.0% |
| 9 | Ferry Queue 7 | offer_help | 4 | 4 | 85 | 48 (1.2%) | 69 | 3723 | 0 | 6 | 1.2% |
| 10 | Lamp Lighting 8 | hold_door | 4 | 4 | 79 | 7 (0.2%) | 70 | 3763 | 0 | 5 | 0.2% |
| 11 | Water Morning 9 | patience | 3 | 4 | 89 | 7 (0.2%) | 54 | 3779 | 0 | 3 | 0.2% |
| 12 | Ferry Queue 10 | hold_insult | 3 | 4 | 77 | 1 (0.0%) | 78 | 3761 | 0 | 6 | 0.0% |
| 13 | Bell Tower 11 | offer_help | 4 | 4 | 79 | 67 (1.7%) | 90 | 3683 | 0 | 7 | 1.7% |
| 14 | Nut Harvest 12 | hold_door | 4 | 4 | 79 | 6 (0.2%) | 73 | 3761 | 0 | 6 | 0.2% |
| 15 | Dye Vats 13 | patience | 3 | 6 | 124 | 4 (0.1%) | 55 | 3781 | 0 | 5 | 0.1% |
| 16 | Net Mending 14 | hold_insult | 3 | 4 | 80 | 1 (0.0%) | 29 | 3810 | 0 | 4 | 0.0% |
| 17 | Water Morning 15 | offer_help | 4 | 4 | 79 | 52 (1.4%) | 82 | 3706 | 0 | 6 | 1.4% |
| 18 | Nut Harvest 16 | hold_door | 4 | 4 | 88 | 3 (0.1%) | 48 | 3789 | 0 | 5 | 0.1% |
| 19 | Bell Tower 17 | patience | 3 | 4 | 89 | 8 (0.2%) | 110 | 3722 | 0 | 5 | 0.2% |
| 20 | Net Mending 18 | hold_insult | 3 | 4 | 78 | 1 (0.0%) | 4 | 3835 | 0 | 4 | 0.0% |
| 21 | Bell Tower 19 | offer_help | 4 | 4 | 79 | 74 (1.9%) | 90 | 3676 | 0 | 7 | 1.9% |
| 22 | Shearing Day 20 | hold_door | 4 | 4 | 83 | 3 (0.1%) | 47 | 3790 | 0 | 6 | 0.1% |
| 23 | Bread Queue 21 | patience | 3 | 4 | 89 | 7 (0.2%) | 71 | 3762 | 0 | 8 | 0.2% |
| 24 | Lamp Lighting 22 | hold_insult | 3 | 4 | 80 | 1 (0.0%) | 30 | 3809 | 0 | 4 | 0.0% |
| 25 | Market Gate 23 | offer_help | 4 | 4 | 93 | 72 (1.9%) | 126 | 3642 | 0 | 8 | 1.9% |
| 26 | Chapel Steps 24 | hold_door | 4 | 4 | 79 | 13 (0.3%) | 123 | 3704 | 0 | 5 | 0.3% |
| 27 | Shearing Day 25 | patience | 3 | 4 | 88 | 8 (0.2%) | 68 | 3764 | 0 | 7 | 0.2% |
| 28 | Bread Queue 26 | hold_insult | 3 | 4 | 81 | 1 (0.0%) | 107 | 3732 | 0 | 7 | 0.0% |
| 29 | Drying Roofs 27 | offer_help | 4 | 4 | 82 | 48 (1.2%) | 68 | 3724 | 0 | 7 | 1.2% |
| 30 | Clay Pit 28 | hold_door | 4 | 4 | 79 | 13 (0.3%) | 134 | 3693 | 0 | 7 | 0.3% |
| 31 | Wash Day 29 | patience | 3 | 4 | 86 | 7 (0.2%) | 63 | 3770 | 0 | 6 | 0.2% |
| 32 | Drying Roofs 30 | hold_insult | 3 | 4 | 79 | 1 (0.0%) | 129 | 3710 | 0 | 8 | 0.0% |
| 33 | Nut Harvest 31 | offer_help | 5 | 4 | 96 | 38 (1.0%) | 69 | 3733 | 0 | 7 | 1.0% |
| 34 | Bread Queue 32 | hold_door | 5 | 4 | 79 | 8 (0.2%) | 116 | 3716 | 0 | 6 | 0.2% |
| 35 | Ferry Queue 33 | patience | 5 | 4 | 84 | 7 (0.2%) | 70 | 3763 | 0 | 7 | 0.2% |
| 36 | Net Mending 34 | hold_insult | 5 | 4 | 79 | 1 (0.0%) | 36 | 3803 | 0 | 4 | 0.0% |
| 37 | Nut Harvest 35 | offer_help | 6 | 4 | 83 | 66 (1.7%) | 127 | 3647 | 0 | 7 | 1.7% |
| 38 | Lamp Lighting 36 | hold_door | 5 | 4 | 79 | 7 (0.2%) | 129 | 3704 | 0 | 7 | 0.2% |
| 39 | Lamp Lighting 37 | patience | 5 | 4 | 84 | 8 (0.2%) | 60 | 3772 | 0 | 5 | 0.2% |
| 40 | Rope Walk 38 | hold_insult | 4 | 4 | 78 | 1 (0.0%) | 13 | 3826 | 0 | 3 | 0.0% |
| 41 | Dye Vats 39 | offer_help | 6 | 4 | 83 | 65 (1.7%) | 122 | 3653 | 0 | 7 | 1.7% |
| 42 | Lamp Lighting 40 | hold_door | 5 | 4 | 79 | 6 (0.2%) | 110 | 3724 | 0 | 6 | 0.2% |
| 43 | Loom Street 41 | patience | 5 | 4 | 84 | 8 (0.2%) | 65 | 3767 | 0 | 5 | 0.2% |
| 44 | Fish Day 42 | hold_insult | 5 | 6 | 119 | 1 (0.0%) | 163 | 3676 | 0 | 8 | 0.0% |
| 45 | Ferry Queue 43 | offer_help | 5 | 4 | 83 | 67 (1.7%) | 146 | 3627 | 0 | 7 | 1.7% |
| 46 | Chapel Steps 44 | hold_door | 5 | 4 | 83 | 6 (0.2%) | 187 | 3647 | 0 | 7 | 0.2% |
| 47 | Chapel Steps 45 | patience | 5 | 4 | 85 | 7 (0.2%) | 67 | 3766 | 0 | 7 | 0.2% |
| 48 | Tile Yard 46 | hold_insult | 5 | 4 | 89 | 1 (0.0%) | 56 | 3783 | 0 | 4 | 0.0% |
| 49 | Hay Cart 47 | offer_help | 6 | 4 | 93 | 46 (1.2%) | 73 | 3721 | 0 | 7 | 1.2% |
| 50 | Sheep Pen 48 | hold_door | 6 | 4 | 79 | 7 (0.2%) | 115 | 3718 | 0 | 6 | 0.2% |
| 51 | Wash Day 49 | patience | 6 | 4 | 94 | 3 (0.1%) | 43 | 3794 | 0 | 5 | 0.1% |
| 52 | Bakers Row 50 | hold_insult | 4 | 4 | 78 | 1 (0.0%) | 13 | 3826 | 0 | 3 | 0.0% |
| 53 | Orchard Path 51 | offer_help | 5 | 4 | 79 | 54 (1.4%) | 133 | 3653 | 0 | 8 | 1.4% |
| 54 | Drying Roofs 52 | hold_door | 6 | 4 | 79 | 13 (0.3%) | 148 | 3679 | 0 | 7 | 0.3% |
| 55 | Bakers Row 53 | patience | 6 | 4 | 93 | 8 (0.2%) | 103 | 3729 | 0 | 6 | 0.2% |
| 56 | Dye Vats 54 | hold_insult | 4 | 4 | 79 | 1 (0.0%) | 34 | 3805 | 0 | 6 | 0.0% |
| 57 | Market Gate 55 | offer_help | 6 | 4 | 83 | 39 (1.0%) | 132 | 3669 | 0 | 8 | 1.0% |
| 58 | Water Morning 56 | hold_door | 5 | 4 | 83 | 3 (0.1%) | 106 | 3731 | 0 | 8 | 0.1% |
| 59 | Nut Harvest 57 | patience | 5 | 4 | 88 | 8 (0.2%) | 70 | 3762 | 0 | 6 | 0.2% |
| 60 | Fish Day 58 | hold_insult | 5 | 6 | 118 | 1 (0.0%) | 89 | 3750 | 0 | 7 | 0.0% |
| 61 | Wash Day 59 | offer_help | 5 | 4 | 79 | 12 (0.3%) | 99 | 3729 | 0 | 5 | 0.3% |
| 62 | Dye Vats 60 | hold_door | 5 | 4 | 79 | 7 (0.2%) | 119 | 3714 | 0 | 6 | 0.2% |

All 63 scenes: full-solution share 0.54% (1300 of 241920 placements); scenes with 0 full placements: 0; partial placements per scene min 4; partial villagers 3-8; families {'hold_insult': 16, 'patience': 16, 'hold_door': 16, 'offer_help': 15}.


## Generated scenes

- `scripts/karma_generator.gd` builds scene `index` from a seeded generator, its family, its difficulty band and one accepted attempt number from `scripts/karma_attempts.gd`. The same index always gives the same scene.
- Families (`scripts/karma_families.gd`): the lane pair (a rusher, a carrying victim, and in the patience family a second sitter with its partner), the insult root at tension 6, a helper for offer help, optional stall walls, the walker tail, and the third pair in later bands.
- Names, roles and titles come from original pools (`NAMES`, `ROLES`, `TITLES`). Villagers have distinct initials.
- Invalid layouts are rejected (`_valid`). Attempts are accepted only when they meet the targets above (`tests/tool_search.gd`).

## Screens checked

- `docs/screenshots/320x568_t100.png`: the How-to dialog is centred and about 45% of the screen tall; its Next button sits directly under the text.
- `docs/screenshots/414x896_t100.png`: the How-to dialog is compact over the square; the square and controls are unchanged.
- `docs/screenshots/320x568_t150.png`: at 150% the How-to text scrolls inside its box and Next stays on screen.
- `docs/screenshots/414x896_t100_play.png`: the square, controls and the first lines of "What caused what" are on screen together.
- `docs/screenshots/896x414_t100.png`: landscape, the How-to dialog centred over the square.

## Fixes from screenshots and review

- Round 1: the Well label overlapped neighbours (now inside its cell); the How-to text needed scrolling at 100% (now four short pages); the pickers were dropdowns that widened the page at 150% (now cycling buttons); the Menu label wrapped at 150% (now one line); the chain list was below the fold (now under the controls).
- Round 2: the chain text double space is fixed. The export preset excludes `tests/*` and `docs/*`. Four solution families replace the single one.
- Round 3: the families were reworked (carrying victims, second sitter for patience, blocker for hold the door, insult root at tension 6, lane victims with guarded partners).
- Round 4: a held insult gives no calm; sitters are anchored or not; the offer-help sitter lingers to tick 30; the generated attempts were re-searched. The How-to dialog was 90% of the phone screen tall with 2 to 3 lines per page; it now sizes to its text (centred, at most 90%, button under the text). The intention cap goal is still open (see above).

## Not built yet

- No device runs, no player sessions, no accessibility review with adults 40+. The age-fit claim is unvalidated.
- **Intention cap not met:** hold back the insult solves 36 of 63 (57%) and patience 32 (51%); the 50% goal is open.
- The difficulty ramp is measured by enumeration only.
- No sound, no haptics, no solve visual beyond text, no icon, no daily scene, no milestones, no gameplay analytics (first-party usage telemetry since 2026-12-19, switch in Settings).
- No duplicate or symmetry check between scenes.
- Not translated: English only.
- No VoiceOver or TalkBack pass. No notch-device check. No export or build-size measurement beyond the web preset.

## Credits

Atkinson Hyperlegible by Braille Institute of America, SIL Open Font License 1.1 (fonts/OFL.txt).
