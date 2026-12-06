# Slowstep design

## Positioning

A quiet cadence game for adults aged 40+ who like walking slowly (Game Foundry's primary audience; the first market hypothesis is U.S. adults 50–75 who already play familiar mobile games). Age fit is not validated. The player paints a landscape by taking even steps. It rewards steadiness, not speed or step counts. It makes no health, stress or wellbeing claims.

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

## First session

A fresh install opens straight onto the walk: no overlay, Step enabled. The message panel says "Tap Step as each foot lands. Your first step paints the first mark." until the first step. How to play stays in the Menu. If a save file exists but cannot be read, a fresh page opens and the panel says so once, calmly, until the first step (`Progress.load_result()`).

## Feedback tiers

| Event | Feedback | Reduce motion |
| --- | --- | --- |
| Step (any) | The next piece appears on the same frame; the newest clean or loose piece fades in with ease-out (1 − (1 − r)²) over about 0.5 s | Drawn at full strength at once |
| Prompt (every five clean steps) | One sentence replaces the message text | Same |
| Walk finished (the signature moment) | A round moss seal with the walk number, tilted −6°, settles from 1.25× to 1.0× over 0.28 s in the painting's lower-right corner. Every finished walk gets the same seal, smudged or not | Seal drawn at full size at once |

No sound, haptics or flashes. The seal also appears on paintings reopened from the Gallery.

## Event list

`step` (Step button or space bar → `Rules.add_step`), `app_left` (focus out or pause during a walk → `Rules.app_switched`, blots the next piece), `walk_finished` (last step → Gallery record, seal), `new_walk`, `restart_confirmed`, `length_changed` (before the first step only), `pace_changed`, `text_scale_changed`, `reduce_motion_toggled`, `high_contrast_toggled`, `gallery_open`, `painting_open`, `painting_deleted` (after confirm), `how_to_play_open`. None is logged or sent anywhere; the list documents behaviour only.

## Landscape names

Each walk's landscape family has a display name (`Painting.FAMILY_NAMES`): Hills, River, Forest edge, Coast, Village, Mountain pass. The locked walk caption, Gallery entries ("Walk 7 · River, …") and the painting view name it. The Gallery header has one line, "Landscapes painted: N of 6: …", from finished walks only. No reward or reminder is attached to it.

## Accessibility notes

- Shape and text carry meaning: clean, loose and smudge marks differ in weight and outline, not only in colour.
- No timers, no game-over state and no ranking. The result screen shows counts of clean strokes and smudges only.
- The newest stroke fades in over about half a second, and the finishing seal settles in 0.28 s. These are the only motions. Reduce motion (Menu) turns both off; the painting and the rules are the same either way.
- Prompts are short and do not require reading the painting to understand them.
- Text size (100, 125, 150%), Reduce motion and High contrast are in the Menu. High contrast darkens the washes and blots, thickens the ink line and smudge ring, and puts text and borders in a near-black ink at 7:1 or more (`Palette.HC_TEXT_PAIRS`, `tests/test_contrast.gd`). Board and controls have accessible names. Not yet tested with screen readers, one-handed use or adults 40+.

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
