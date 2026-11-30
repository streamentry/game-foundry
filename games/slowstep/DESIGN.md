# Slowstep design

## Positioning

A quiet cadence game for adults who like walking slowly. The player paints a landscape by taking even steps. It rewards steadiness, not speed or step counts. It makes no health, stress or wellbeing claims.

## Three adjectives

- **Unhurried**: no timers that punish, no countdowns, no fail state.
- **Even**: the rules reward a steady rhythm, and the art reads the rhythm as brush marks.
- **Plain**: ink, paper and short sentences. No ornament that competes with the painting.

## Palette

| Role | Hex | Intended use |
| --- | --- | --- |
| Paper (board) | `#EFEBE1` | Board background |
| Panel | `#E6E0D2` | Message panel and text surface |
| Ink | `#2B2F33` | Text, clean strokes, board border |
| Wash | `#7D8F99` | Loose and smudge strokes, ridges (decorative, never text) |
| Moss | `#6F7F5F` | Trees |
| Caution | `#9C5A3C` | Smudge rings |

Contrast intent: ink on panel is roughly 10:1 by sRGB luminance estimate, above the 7:1 target for body text. Wash and caution are never used for text. These are estimates; re-measure with a contrast tool before release.

## Type sizes

- Title 30 px, body and buttons 22 px, Step button 32 px. Nothing below 22 px.
- Buttons at least 52 px tall; the Step button at least 100 px (88 px in landscape so the whole walk screen fits a 320 px-high phone).

## Signature interaction

One large Step button, or the space bar, for each step. The walk starts from blank paper. Step k paints piece k of a fixed picture for that walk: a clean step inks it, a loose step washes it in grey, and a rushed or erratic step leaves a grey blot with a caution ring where the piece would have gone. Leaving the app during a walk also blots the next piece. Prompts appear one at a time in the message panel, not on top of the painting.

## Accessibility notes

- Shape and text carry meaning: clean, loose and smudge marks differ in weight and outline, not only in colour.
- No timers, no game-over state and no ranking. The result screen shows counts of clean strokes and smudges only.
- The newest stroke fades in over about half a second. This is the only motion. Reduce motion (Menu) turns the fade off; the painting and the rules are the same either way.
- Prompts are short and do not require reading the painting to understand them.
- Text size (100, 125, 150%) and Reduce motion are in the Menu. Board and controls have accessible names. Not yet tested with screen readers, one-handed use or adults 40+.
