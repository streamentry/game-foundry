# DESIGN.md: The Gateless Gate

## Positioning

A quiet puzzle for adults aged 40 and older: twenty-four original rooms, each a koan-like paradox where the
obvious press keeps the way shut. The player solves a room by doing something that looks like the wrong move:
walking away, sitting, putting a thing down, shutting a lid, letting time pass, or going back to where they
started. Original riddles and layouts only. It makes no claim about mood, health, memory, thinking ability or
any other benefit; it describes what the player does. Audience fit for 40+ is `not validated`; the 40–49,
50–64 and 65+ bands are untested.

## Three adjectives

- **Spare**: one five-by-five board, four moves, a few verbs.
- **Patient**: nothing is timed against the player. Idle time is an allowed move, and a ring shows its progress.
- **Honest**: a refused press says why, and hints arrive only after real trying.

## The rule the room hides

Goal-seeking presses are the four moves that take the figure one square closer to the exit on the room's plain
map (walls only), plus open lid. Pressing only those never passes any room. Each room needs one or more of:

| Koan kind | What the room requires | Koan verb or act |
| --- | --- | --- |
| gate | the figure has walked away from the gate | a move away |
| return | the figure has left the start and come back onto it | a move away, then back |
| stillness | the way is revealed after idle time | WAIT (time passes) |
| chest | the lid has been lifted, shut, and the figure has walked off | shut lid, then a walk |
| guardian | the staff is put down, or the figure sits empty-handed | PUT DOWN, SIT |
| mirror | presses reverse behind a glass wall until the figure rests and sits | rest, then SIT |
| rotate | the floor turns with each step until SIT | SIT |
| echoes | crowded squares refuse entry while the room is loud | idle time between them |
| key | the key lies on the pad, put down there (picking it up again re-opens nothing) | PUT DOWN |

Rooms combine kinds (for example the Turning Key needs SIT and PUT DOWN). `tests/test_rooms.gd` proves each room.

## Palette (tokens in `scripts/palette.gd`)

| Role | Hex | Intent |
| --- | --- | --- |
| Paper (background) | `#E1E8DC` | Pale sage ground |
| Ink (primary text, borders) | `#1F2E2A` | Forest ink for text and outlines on paper and floor |
| Muted (secondary) | `#3D4F48` | Secondary text and crowded-square rings |
| Floor | `#F3F7F1` | Board cells, button fill and card surface |
| Wall | `#2E3F39` | Solid shape, deep forest-grey |
| Gate open / shut | `#E9C46A` / `#8E2F2F` | Gold light and deep red; framed outline with a cross when shut; never colour alone |
| Figure | `#1F5C55` | Teal round figure; seated shape differs |
| Guardian | `#8A4B2A` | Triangle silhouette |
| Stillness ring | `#1F5C55` on `#D8CDBB` | Fill with a numeric countdown in the status line |

`TEXT_PAIRS` in `scripts/palette.gd` lists each text colour with its background; `tests/test_contrast.gd` requires 4.5:1 for each.

## Type and touch

- Body text 22 px, title 24 px at 100%. Text scale 125% and 150% from Menu.
- Every button is at least 48 px tall. The arrows are 64 by 56 px icon buttons named Up, Down, Left and Right; the verbs are a column beside them. The verb column and the D-pad are sized so their labels fit on one line at 100%.
- The page scrolls vertically only, and only when the text is larger than the screen. A drag or touch over the board
  never scrolls the page.

## Hints, pace and stillness

- HINT is offered after four refused presses in a room, or after 40 accepted moves with no change to the room.
  Each room has two nudges; the second is plainer. No timer starts the hint.
- Pace: standard waits 6 s of stillness; gentle waits 4 s. Gentle is never stricter than standard (tested).
- The ring fills while the room is idle and empties on any accepted press. A refused press does not reset it, so a stray tap does not undo progress.

## Motion

- Reduce motion (Menu) turns off the figure's easing. The rules outcome is identical either way (tested).
- Nothing animates decoratively: no pulses, shakes or bursts.

## Accessibility notes

- Shape and text carry every state. Colour is a second cue.
- The board, ring and every button have accessible names. The board's name gives the figure and exit positions and whether the way is open.
- Settings are one tap from the game screen (Menu): pace, text size, reduce motion.
- Still to verify: contrast of the rendered screens against the palette; VoiceOver and TalkBack; behaviour with adults 40+ (see `docs/playtest.md`).

## Design system

- **Typeface:** Alegreya (variable; `fonts/Alegreya-Variable.ttf`), by The Alegreya Project Authors, SIL Open Font License 1.1 (`fonts/OFL.txt`). Body text uses the regular weight. Titles and button labels use wght 700 via a `FontVariation` built in `scripts/palette.gd` (`bold_font()`). It is also the project's `theme/custom_font`.
- **Palette:** the tokens in `scripts/palette.gd`.

| Token | Hex | Role |
| --- | --- | --- |
| `PAPER` | `#E1E8DC` | Pale sage ground (background) |
| `INK` | `#1F2E2A` | Forest ink: text, borders, button outlines |
| `MUTED` | `#3D4F48` | Secondary text, disabled button outline |
| `FLOOR` | `#F3F7F1` | Panels, cards, buttons, board cells |
| `LINE` | `#6E8377` | Board grid frame |
| `WALL` | `#2E3F39` | Walls and the solid shape |
| `GATE_OPEN` | `#E9C46A` | Gold light of an open gate (signature accent) |
| `GATE_SHUT` | `#8E2F2F` | Deep red for a shut gate |
| `FIGURE` / `FOCUS` / `RING_FILL` | `#1F5C55` | Teal figure, focus ring, stillness ring |
| `GUARD` | `#8A4B2A` | Guardian triangle |
| `PAD` / `RING_TRACK` | `#9DB8A9` / `#B4C6B6` | Pad marker and ring track |
| `BUTTON_PRESSED` / `BUTTON_DISABLED` | `#D3DDD0` / `#DCE4D8` | Button states |
| `TEXT_DISABLED` | `#4E5F58` | Disabled label (5.2:1 on the disabled fill) |

- **Shape language:** square corners (radius 0) everywhere. Buttons and panels have a 2 px forest border. Buttons take a 3 px border on hover and a 4 px teal border on focus. The How to play and Menu cards have a 4 px hard forest shadow offset to the bottom right (25% ink, no blur). No rounded pills.
- **Icon:** `icon.png` (generated by `tools/make_icon.py`, Pillow only). A deep forest field holds a plain open gateway: two thick sage posts and one thick sage lintel, with a gold rectangle of light filling the opening. It refers to the title and the room's rule: the way is shut to the pressing figure and opens only when the press stops. The motif reads at 60 px (`docs/icon-60.png`).
- **Distinct from the other mindful-mechanics games:** it is the only one with square, architectural frames: a pale sage ground with forest ink, a calligraphic serif, square architectural frames with hard shadows, and a gateway icon.

