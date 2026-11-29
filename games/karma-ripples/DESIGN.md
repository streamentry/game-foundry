# Ripples design

## Positioning

A small, original village-square puzzle about cause and effect, for adults aged 40 and older (primary audience per `AGENTS.md`; age fit not validated with players). A fixed 60-second loop shows how one person's reaction spreads to the next. The player can place one small intention before the loop runs. The lesson is in the chain the game shows afterwards, not in any stated advice. No health, calm, memory or wellbeing claim is made or implied.

## Three adjectives

- **Legible**: every upset has a visible cause in the end list.
- **Unhurried**: the loop is fixed and paced by the player; nothing times out a choice.
- **Plain**: one intention, one villager, one moment. No hidden stats.

## Palette (hex, with contrast intent)

Defined in `scripts/palette.gd`; every text colour and its background is listed in `TEXT_PAIRS`, checked by `tests/test_contrast.gd` (all at least 4.5:1).

| Token | Hex | Use | Intent |
| --- | --- | --- | --- |
| Paper | `#F4EFE6` | screen background | base surface |
| Ground | `#E8DDCB` | square ground | low-contrast field |
| Line | `#B9AA94` | grid lines | decorative only |
| Ink | `#1F2A30` | all text, rings | about 12:1 on Paper |
| Well | `#3B4F56` | well | dark, distinct from people; label in Paper |
| Calm | `#2A6F61` | calm circles | Paper initials |
| Irritated | `#8A5A08` | irritated squares | Paper initials |
| Upset | `#A8402A` | upset triangles | Paper initials |
| Face / Hover / Pressed | `#FBF7EF` / `#EDE4D2` / `#DCCDB2` | button states | Ink text, focus ring in Ink |
| Disabled | `#E4DCCD` / `#4B575D` | disabled buttons | dimmed but still readable |

Colour only reinforces mood; the shape (circle, square, triangle) and the word in the status line carry the meaning.

## Type and layout

- Body text 22 px, title 32 px, small text 18 px at 100%. One Theme is built in code (`scripts/ui_theme.gd`); text size 125% or 150% rescales every size at once.
- Every button is at least 48 px tall. Layout uses containers; the page scrolls vertically only, with 16 px side gutters.
- Portrait: header, square, then the controls (Intention, Villager, timeline, Place / Play / Step) all fit on a 320 x 568 screen at 100%. The "What caused what" list sits under the controls, then the status text.
- Landscape: square on the left, controls on the right.
- While a dialog is open, the page controls under it are hidden; the square stays visible behind the dim layer.

## Screens

- **Main**: tap a villager on the square, or tap the Villager button to step through them; tap the Intention button to step through the four intentions; move the timeline to a moment; Place; Play or Step.
- **How to play**: four short pages on first run, then from Menu. Controls only; never states the hidden rule (`scripts/copy.gd`, `HIDDEN_RULE_WORDS`).
- **Menu**: Scenes, Settings, How to play, Restart this scene.
- **Scenes**: 63 scenes. Scene 1 is open; each later scene opens once the one before it is solved (solved = 0 upset at the end).
- **Settings**: Pace (Slow: one tick a second; Normal: two ticks a second), Text size (100, 125, 150%), Reduce motion. Sound is not built.

## Signature interaction

One intention, placed before Play, at a chosen moment of the loop. The intention is a window of 16 ticks (8 seconds), not a permanent change. Afterwards the square runs by itself, and the end screen traces the cause of every mood change.

## Scenes and difficulty targets

- Scenes 0 to 2 are handmade (Bread Day: hold back the insult; Rain at the Well: patience; Fair Day: hold the door). Scenes 3 to 62 are generated (`scripts/karma_generator.gd`).
- Four solution families, one per intention kind, each driven by its own trouble thread (`scripts/karma_families.gd`):
  - **hold_door**: a sitting villager in a lane, who is bumped by the rusher. The victim carries letters and never leaves; holding the door lets the rusher pass without a bump. A blocker stands past the victim's side cell, so the bumped victim stays stuck and upset.
  - **patience**: the same lane, but the sitter leaves in time, and a second sitter further along the lane has its own partner. Patience on the rusher lets both leave; holding the door fixes only the first, so the second bump still leaves two upset.
  - **hold_insult**: a first speaker who starts upset (tension 6). Holding back the insult three times calms them; patience alone cannot.
  - **offer_help**: a carrier bumped in the lane drops the letters, with a helper two cells away. Offering help during the drop clears the drop and the tension.
- Every family then shares a snap tail: the root snaps a walker, the walker carries the grudge away to plant it on a second pair, and in later bands on a third pair. The morning stays upset without a fix.
- Families rotate: scene i (3 to 62) gets family `(i - 2) mod 4`, so no two neighbouring scenes share one and each family is 25% of generated scenes.
- Difficulty bands (10 scenes each) narrow the timing window (the sitter lingers 5 to 8 ticks in band 0, 1 to 2 in band 5), add stall walls from band 3, and from band 3 require the third pair. The patience family in bands 4 and 5 is combined: the victim also carries letters, so only patience on the rusher resolves both the bump and the drop.
- Names, roles and titles come from original pools. Villagers have distinct initials.
- Each scene records its intended family (`family`) and whether it is combined (`combined`). An accepted generator attempt per scene is recorded in `scripts/karma_attempts.gd`, with the intended kind's earliest full placement; `tests/tool_search.gd` produces the table.
- Every scene must satisfy the targets in `tests/test_levels.gd`: no-intention meltdown (3 or more upset), a recorded solution with 0 upset, at least 4 partial placements across at least 2 villagers (3 in scenes 43 and up), and full placements under 10% of the sampled placements (every 8th tick).
- Measured cap (`tests/test_levels.gd`): hold back the insult fully solves 56 of 63 scenes, hold the door 41, patience 33, offer help 16. The round-3 goal of at most 31 of 63 per kind was not reached; the test sets the best measured value (56).
- `tests/test_rules.gd` checks the families: every scene records one, at least four appear, no family takes more than 40% of scenes, no two neighbours match, and each recorded solution uses the intended kind and untangles the scene. The other kinds that also untangle at the same villager and tick are printed.
- Ramp (`tests/test_levels.gd`): from the first to the last bucket the full-solution share falls, and the mean threads and mean chain length rise.

## The twist (per scene)

- Blow-up: the moment the last villager turns upset in a no-intention run. The loudest villager is the last snapper before that moment.
- Grasping: an intention on the loudest villager at the blow-up tick, all four kinds. None untangles the square (tests/test_rules.gd).
- Letting go: the recorded solution, an earlier placement, untangles the square.

## Hints and progress

- A hint appears after three unsolved runs of the same scene. The first is a question. After six, it is plainer (`scripts/hints.gd`).
- Progress, settings and the in-progress run save to `user://` after each change. A run resumes by replaying its intention and tick. Version 1 saves migrate; corrupt or wrong-typed data falls back to defaults (`scripts/progress.gd`).

## Accessibility notes

- Shapes plus words for mood; no colour-only signals.
- Text size 100/125/150%; reduce motion removes the decorative snap rings and overlay fades.
- Touch targets at least 48 px for buttons. The board's villager cells are about 36 px on a 320 px phone; the Villager button is the 48 px route to the same choice.
- No timer punishes slow play. Pace only changes how fast the loop runs; Place, Restart and Menu are always available.
- Not yet tested with adults 40+. Font size and contrast are targets checked by the layout and contrast tests, not validated with players.
