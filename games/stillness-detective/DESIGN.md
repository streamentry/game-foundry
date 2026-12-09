# Stillness Detective: design

## Positioning

A quiet room, five clues and one deduction for an adult who likes patient puzzles. Audience: adults 40 and over; the age band is not yet observed (see `docs/playtest.md`). The game makes no claim about health, wellbeing, memory or attention.

## Three adjectives

- **Still**: nothing moves unless the player moves it.
- **Patient**: progress is visible and waits for the player.
- **Exact**: the rules are plain and each answer follows from the clues.

## Structure

Five cases, played in order. Case 1 is open at the start; each solved case opens the next. A case is one room drawn from simple shapes, five clues, and a three-option question. Found clues stay in the notebook and survive a restart. Holds in progress do not.

## Palette

Tokens are in `scripts/palette.gd`. One `Theme` is built from them in `scripts/theme_builder.gd`; no control uses Godot's default theme.

| Token | Hex | Role |
| --- | --- | --- |
| `PAPER` (background) | `#E6E3EC` | Dusk lavender-grey ground |
| `PANEL` | `#F2F0F6` | Overlays and the how-to sheet |
| `INK` (text, card rules) | `#2B2A33` | About 11:1 on paper |
| `ACCENT` (indigo: rings, bar, hints, focus) | `#3D5A80` | About 5.5:1 on paper |
| `WALL` and `WALL_*` (per-room walls) | `#CBC5DA`, `#C9C3D6`, `#BDB6CC`, `#D3CCDD`, `#CCC4D8`, `#DAD4E4` | Lavender-grey room walls, one tint per case |
| `BUTTON`, `_HOVER`, `_PRESSED`, `_DISABLED` | `#DCD6E6`, `#CFC7DD`, `#BDB3CF`, `#ECEAF2` | Pale lavender buttons; label contrast at least 4.5:1 in every state |
| `BORDER` (button outline) | `#8D85A3` | Button outline, 1 px |
| `MARK` | `#3A6145` | Found-clue shapes, always with a shape and a title |
| `WAVE` (amber clue colour) | `#F2B873` | Strong contrast on the night overlay |
| `NIGHT` | `#0D0D12` at 94% | Dims the room while eyes are closed |

Each case sets its own wall and floor colours. Colour is never the only cue: every clue has a title, a shape and a text status.

## Type

- Title (header and menu): 28 px at 100%, scaled to 125% and 150%.
- Body, buttons, notebook and status: 22 px.
- Small and hint text: 18 px minimum at 100%.
- Touch targets: 52 px tall (scaled up at larger text), at least 48 px.

## Signature interaction

Progress is a ring drawn on the object plus a bar and a percentage. Holding still, resting a finger or leaning in fills it; a stray touch, a large move or a repeated lift empties or halves it. Gentle and Standard change only the timing and tolerance; Gentle is never stricter than Standard (tests in `tests/test_rules.gd` and `tests/test_cases.gd`).

## Clue techniques

- **Settle**: no touch, no move, no eye toggle.
- **Dim**: eyes closed, focus near the target.
- **Watch**: finger on the target, focus steady; the steam bends as the clue fills.
- **Lean**: finger on a small target, focus steady.

A clue marked "after" waits until its prerequisite is in the notebook. Chained clues appear from case 2 onward.

## Rules summary

| Setting | Hold scale | Movement tolerance | Lift grace (watch, lean) | One stray (tap or large move) | Restless (strays within 1.5 s) |
| --- | --- | --- | --- | --- | --- |
| Standard | 1.0 | 10 px | 0.25 s | Zeroes progress | Zeroes progress |
| Gentle | 0.8 | 28 px | 0.8 s | Halves progress | Zeroes progress |

Hints: after about 60 s of touching in a case without a new clue, the room offers a question ("Has anything in the room moved on its own?"). After about 120 s, a plainer hint. Nothing else in the game says how a clue is found.

## Onboarding

The how-to overlay describes controls only: touch and hold an object, Close eyes dims the room, the notebook lists clues, the menu holds the settings. `HIDDEN_RULE_WORDS` in `scripts/copy.gd` lists phrasings that would give the rule away; tests check the onboarding, the case intros and the progress cues against it.

## Solve moment and feedback tiers

A correct answer plays one calm reveal (`RoomView.play_solve`, 1.2 s, cubic ease-out, ends exactly at `solve_t = 1.0`): a warm amber wash, one fine indigo thread from each found clue toward the room centre (staggered by clue order), a centre dot, and a CASE CLOSED stamp (IBM Plex Serif Bold on a panel plate, 3 px ink frame, tilted -6°, settling from 1.15x). Nothing flashes. Reduce motion shows the final look at once. A solved room keeps the look when reopened; Restart clears it (`tests/test_solve_reveal.gd`).

| Event | Sound (CC0 Kenney, glass family, `assets/sfx/`) | Vibration | Visual |
| --- | --- | --- | --- |
| Clue enters the notebook | `chime` | 18 ms | mark appears, note opens |
| Correct answer (case closed) | `solve` (loudest) | 60 ms | lamplight reveal and stamp |
| Wrong answer | `error` (soft) | none | "Not quite" text |
| Next case | `page` (quietest) | none | new room |

Sound and Vibration are separate menu switches, saved with the game. Nothing plays at launch. `scripts/feedback.gd`, `tests/test_feedback.gd`.

## Case file

Each solved case adds "Read the case file" under it in the case list: the five clues, numbered, each with its note, then the finding and the closing line (`scripts/case_file.gd`, pure; `tests/test_case_file.gd`). The case list header counts closed cases ("1 of 5 cases closed").

## Accessibility notes

- No timers, fast reactions or required rapid gestures. Taps and moves cost progress by design; they are never the route to a clue.
- High contrast (menu, off by default): white ground, near-black ink, deep indigo accent, 2 px button outlines, 9 px progress rings; every text pair at least 7:1 (`Palette.TEXT_PAIRS_HC`, lowest 10.1:1).
- Clue marks are at least 3:1 on every room wall (`MARK` darkened to `#3A6145`, the boathouse oil mark to `#6E5418`) and differ by shape within each case (`tests/test_marks.gd`).
- Text size 100%, 125% or 150%. Reduce motion removes the wave pulse and the steam sway; the rules are identical either way (tested).
- Every control is text-labelled. The room is named and its name carries the count of clues found.
- Layout scrolls vertically inside 16 px margins; a drag on the room never scrolls the page.

## Not yet tested

Adults 40 and over have not played this prototype. Contrast and touch sizes are checked by script on the layouts in `tests/test_layout.gd`; no physical device has been used.

## Design system

- **Typeface**: IBM Plex Serif, regular for body text and bold for titles, headers and button labels. Files: `fonts/IBMPlexSerif-Regular.ttf` and `fonts/IBMPlexSerif-Bold.ttf`; licence `fonts/OFL.txt` (SIL Open Font License 1.1, Copyright 2017 IBM Corp.). Loaded by `ThemeBuilder.body_font()` and `ThemeBuilder.bold_font()`; `project.godot` sets the regular file as the custom GUI font.
- **Palette**: see the Palette table above. Dusk lavender-grey ground, ink text, indigo accent, amber wave.
- **Shape language**: case-file cards. Corner radius 4 px on buttons, panels, bars and focus rings. Panels have a 1 px ink rule and a 4 px top rule (`TOP_RULE_WIDTH`); Godot's StyleBoxFlat takes one border colour, so the top rule is ink, not the indigo accent. No shadows anywhere.
- **Icon**: `tools/make_icon.py` writes `icon.png` (1024 px, RGB, full bleed), `icon_bg.png` and `icon_fg.png`. Motif: a pale lavender floor-plan square with one amber wave mark inside it, on a night-indigo field (`#232A44`). The square is the room the player sits in; the wave is the clue that only appears when the player holds still long enough. The motif reads at 60 px (`docs/icon-60.png`).
- **Visual difference**: a serif face on a lavender-grey ground with file-card panels, the only lavender-and-indigo game in the set, with a case-file look.
