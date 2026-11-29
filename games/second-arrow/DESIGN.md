# DESIGN: The Second Arrow

## Positioning

A calm top-down ridge where pain is unavoidable and suffering is optional. The game is about what you add after something happens: the fighting, blaming and spiralling are what multiply, and they can be let go one at a time. It is a recognition and tapping game, not a reflex test.

Audience: adults aged 40 and older (age band not validated). Research prototype; not validated with players.

## Three adjectives

Still. Deliberate. Honest.

## Palette

| Role | Hex | Intent / contrast |
| --- | --- | --- |
| Background | #1F2A2E | Deep slate, base surface |
| Ring | #33474C | Low-contrast guide rings |
| Rim | #4D676C | Outer edge of the ridge |
| Centre pool | #3E6259 | Calm focal point |
| Steadiness arc | #8FB8A8 | Steadiness shown as an arc, plus the number |
| First Arrow | #E8C872 | Warm sand, telegraph triangle |
| Second Arrow | #D98C6A | Clay circles and squares by label |
| Hot Second Arrow | #E0533D | Vermilion diamond, shape plus colour |
| Ink | #F4F1E8 | Text on dark; measured in tests/test_contrast.gd |
| Button fill (accent) | #8FB8A8 with ink #13191B | Measured in tests/test_contrast.gd (at least 4.5:1) |
| Button fill (panel) | #2A3A3E with ink #F4F1E8 | Measured in tests/test_contrast.gd (at least 4.5:1) |

Colour is never the only cue: First Arrows are triangles, hot arrows are diamonds, and every label is written out.

## Type

Title 32 px; all other text and buttons 22 px. Buttons are at least 56 px tall. Labels autowrap rather than shrink.

## Signature interaction

The telegraph-then-choose window. A First Arrow announces itself; you may absorb or brace, but it lands either way. The board shows the consequence of each choice (fewer or more second arrows) only after it resolves, so the lesson is learned by playing, not by a tooltip.

Seeds vary the timing and load within stated ranges: First Arrow gaps (close pairs, steady gaps, lulls), second arrow counts per landing, speeds and shape. The First Arrow schedule does not depend on the player's choices, and the choice rule never changes. Nothing varies the telegraph window or the tap reach.

## Accessibility notes

- No timers that must be beaten by reflex: Slow pace and a tap every 2 seconds is a complete path (tested).
- DISSOLVE NEAREST is a large button, so a precise tap on the board is optional.
- Every action gives a text message; invalid actions say why.
- Motion is limited to arrows drifting, some with a slight curve or sway, and a steadiness arc; there is no flashing.
- Curving and wobbling second arrows keep the same tap reach as straight ones, and the telegraph window does not change with the seed.
- Copy avoids health, mood and cognition claims. The on-screen line is: "Some things just happen. What you add afterwards is up to you."
- Contrast is checked by tests/test_contrast.gd: every text pair in scripts/palette.gd is at least 4.5:1.
- Not yet verified on devices or with adults 40+; age fit not validated.
