# Slowstep design

## Positioning

A quiet cadence game for adults who like walking slowly. The player paints a landscape by taking even steps. It rewards steadiness, not speed or step counts. It makes no health, stress or wellbeing claims.

## Three adjectives

- **Unhurried**: no timers that punish, no countdowns, no fail state.
- **Even**: the rules reward a steady rhythm, and the art reads the rhythm as brush marks.
- **Plain**: ink, paper and short sentences. No ornament that competes with the painting.

## Palette

The old cream palette is replaced by the design system below; the table here lists the same tokens with their current values.

| Role | Hex | Intended use |
| --- | --- | --- |
| Paper (board) | `#E9EAD3` | Board background |
| Panel | `#DFE3C2` | Message panel and text surface |
| Ink | `#2B2F33` | Text, clean strokes, board border |
| Wash | `#7D8F99` | Loose and smudge strokes, ridges (decorative, never text) |
| Moss | `#4F6340` | Borders, trees |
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

## Design system

- **Typeface:** Figtree (variable file `fonts/Figtree-Variable.ttf`, default instance Light 300), licensed under the SIL Open Font License 1.1 (`fonts/OFL.txt`). Body text is `fonts/body.tres`, a `FontVariation` at wght 400 and the project's theme font. Headings and button labels are a `FontVariation` at wght 700 built on body.tres in `scripts/theme_builder.gd`. Nothing uses the raw ttf directly.
- **Palette** (tokens in `scripts/palette.gd`):

| Token | Hex | Role |
| --- | --- | --- |
| `PAPER` | `#E9EAD3` | Lichen ground: page and painting background |
| `PANEL` | `#DFE3C2` | Message panel and text surface |
| `INK` | `#2B2F33` | Text, clean strokes, focus ring |
| `MOSS` | `#4F6340` | Signature accent: 2 px borders on buttons and panels, tree marks; darkened so it is safe for text |
| `WASH` | `#7D8F99` | Loose and smudge washes, disabled borders (never text) |
| `CAUTION` | `#9C5A3C` | Smudge rings (never text) |
| `BUTTON` / `_HOVER` / `_PRESSED` | `#F4F6E4` / `#E6EBC9` / `#D4DBB0` | Button states |
| `BUTTON_DISABLED` | `#DADFC6` | Disabled button fill |
| `DISABLED_TEXT` | `#55595E` | Disabled button text |
| `TRACK` / `GRABBER` | `#D4D9BA` / `#6E7377` | Progress track and scroll bar |

- **Shape language:** smooth paths. Buttons, panels, the focus ring and the painting frame use a 18 px corner radius. Borders are 2 px in moss (pressed buttons use 3 px ink). No shadows anywhere. Progress bars use a 9 px radius.
- **Icon** (`icon.png`, drawn by `tools/make_icon.py`): a deep moss field with a gently curving footpath of five lichen-coloured stepping stones rising from bottom-left to top-right, the nearest stone largest. It stands for the walk itself: one step at a time, each step a place to set the foot, with the path leading toward the finished painting. The icon uses no letters or text.
- **What sets it apart:** the painting sits on a lichen-green page inside a soft, rounded moss frame, the only lichen-green ground in the set, set in Figtree.
