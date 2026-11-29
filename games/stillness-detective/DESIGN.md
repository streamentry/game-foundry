# Stillness Detective: design

## Positioning

A quiet dawn teahouse with one small question: what happened here last night? Five clues come only from stillness, not speed. The game is for an adult who enjoys puzzles and attention, and it makes no claim about health or wellbeing.

## Three adjectives

- **Still**: nothing moves unless the player moves it.
- **Patient**: progress is visible and waits for the player.
- **Exact**: the rules are plain and the answer is a single logical deduction.

## Palette

Tokens are defined in `scripts/room_view.gd` and `scripts/main.gd`.

| Role | Hex | Intent |
| --- | --- | --- |
| Paper (background) | `#F4EEE3` | Warm off-white surface |
| Ink (text, hands, reticle) | `#2B2A33` | About 12:1 on paper |
| Wall | `#E8DCC6` | Room backdrop, decorative |
| Floor / board | `#C9A47A` / `#B08C62` | Warm wood, low contrast by design |
| Accent (progress rings, thread) | `#3D5A80` | About 6.8:1 on paper |
| Evidence mark | `#4F7A5A` | Found-clue shapes, paired with a shape each |
| Wave (dim mode) | `#F2B873` | Strong contrast on the near-black night overlay |
| Night overlay | `#0D0D12` at 94% | Dims the room when eyes are closed |

Steam (`#8A8294`) is decorative and never carries information on its own. Every clue also has a text label and a distinct shape.

## Type sizes

- Title: 28 px
- Body, buttons, notebook and status: 22 px minimum
- Touch targets: 52 px tall, at least 48 px required

## Signature interaction

Progress is a ring that fills while the player holds still, rests a finger, or leans in. On Standard any interruption empties it and the text says "the dust stirs again". On Gentle a single stray halves it instead, and a brief lift on watch or lean pauses it. Evidence marks appear only when a clue is found. Each of the five techniques has its own visual cue: a settling ring, a pulse of waves at the clock, steam that bends under a held finger, and rings on the latch and scroll.

## Rules summary

- Settle: 8 seconds with no touch, no focus movement and no eye toggle.
- Dim: eyes closed, focus within 70 units of the clock, 4 seconds, and no new tap.
- Watch: finger down on the steam, focus steady, 5 seconds.
- Lean: finger down on the latch or the scroll, focus steady, 3 seconds.
- Movement is worked out in the rules from successive focus positions. The resting point is where the focus last came to rest; a focus within the tolerance of it is not movement.

| Setting | Hold scale | Movement tolerance | Lift grace (watch, lean) | One stray (tap or large move) | Restless (strays within 1.5 s) |
| --- | --- | --- | --- | --- | --- |
| Standard | 1.0 (8, 4, 5, 3 s) | 10 px | 0.25 s | Zeroes progress | Zeroes progress |
| Gentle | 0.8 (6.4, 3.2, 4, 2.4 s) | 28 px | 0.8 s | Halves progress | Zeroes progress |

A touch on settle pauses the clue on Gentle and zeroes it on Standard. A tap that comes back within the grace period on watch or lean is not a stray unless it is restless.
- One note is open at a time. Found clues stay in the notebook.
- The question unlocks after all five clues. Wrong answers only show "Not quite".

## Accessibility notes

- No timers, fast reactions or required rapid gestures. Taps and moves cost progress by design; they are never the route to a clue.
- Two settings, Standard and Gentle. Gentle only loosens the rules: shorter holds, tolerance for small movement, a lift grace period and halved progress on a single stray. It is never stricter than Standard, and the rule tests check this on scripted traces.
- Every control is text-labelled and at least 48 px tall. Text is at least 22 px.
- Colour is never the only cue: clues have shapes and words.
- Eyes-closed mode dims the room but keeps a text instruction and the focus reticle visible.
- Layout scrolls vertically inside safe 16 px margins and never scrolls horizontally.

## Not yet tested

Adults 40 and over have not played this prototype. Contrast values are design intent, not measured results on devices.
