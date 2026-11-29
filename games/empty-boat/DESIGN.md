# Empty Boat design

## Positioning

A short river run for adults about letting go. The player loads a boat with five ego items and gets further by letting them go. The Buddhist empty-boat parable is the source idea (letting go of self-importance); the game names it only in passing and makes no claim about it.

## Three adjectives

- Dry
- Patient
- Loosely funny

## Palette (ink on paper, night river)

| Role | Hex | Intent |
| --- | --- | --- |
| Ink background | #111722 | Night water, deep base; paper text is far above 7:1 on it |
| Ripple lines | #2b3446 | Decorative water, and the normal button fill |
| Bank paper | #d9cfb8 | Edges of the river, button borders, hover fill |
| Player hull | #f2ead8 | Brightest shape, the thing to follow; pressed fill and focus ring |
| Outline ink | #0b0e14 | Shape outlines on paper, works without colour |
| Other boats | #7d7b74 | Muted grey with a cross stripe, so they read without colour; disabled button text |
| Warning | #e0604e | Bump flash and river mouth line, always paired with a shape or text cue |

Colour is never the only cue: cargo is shown as a row of squares, bumps flash a ring and text, the river mouth has a labelled line, and a disabled drop button is explained in text above the buttons.

## Type

- Title 30 px, body and buttons 22 px minimum, plain system sans via Godot's default font.
- Buttons 52 px tall, steer and drop buttons 64 px. Drop labels wrap inside their button, so "Reputation" fits at 414 px width.

## Button states

Flat boxes from the palette, set on one theme for the whole screen:

| State | Fill | Border | Text |
| --- | --- | --- | --- |
| Normal | Ripple lines | Bank paper | Hull |
| Hover | Bank paper | Bank paper | Ink |
| Pressed | Player hull | Player hull | Ink |
| Disabled | Ink background | Ripple lines | Other boats grey |
| Focus | none (ring) | Player hull, 3 px | unchanged |

## Stillness rule

Letting go needs calm. A drop is allowed only when all of these hold, checked in this order:

1. The run is still going.
2. The cooldown since the last drop has ended (3 s on Normal, 2.5 s on Slow).
3. The player has not steered for the drift window (1.5 s on Normal, 1.2 s on Slow).
4. Fluster is at or below 20.

A refused drop returns a reason (`run over`, `not carried`, `wait`, `still steering`, `too flustered`) and leaves the run unchanged. Slow is never harder than Normal.

Why: the parable is about letting go as a settled act, not a reflex. Dropping everything at once was always the best move; stillness makes the choice cost attention and timing. The numbers are tuned so keeping everything loses on the test seeds, constant steering never gets calm enough to drop, and a player who drifts and lets go one item at a time reaches the mouth.

## Signature interaction

Letting go. Each drop button removes one item for good, but only when the line above says the boat is calm. The boat's outline and cargo row shrink at once, so the cause and effect are visible on the same screen, and a cooldown bar shows when the next drop is possible.

## Accessibility notes

- Steering works with hold-to-steer buttons or a drag on the river.
- No timers that end the run by themselves: the run ends only through Fluster or the river mouth. Pause is always available.
- The stillness rule is shown as text ("Steering. Release the controls for 0.8 s more.") and as a cooldown bar, not colour alone.
- Pace is a choice (Slow or Normal) and changing it restarts the run.
- Text is plain, with no praise or health language.
- Not yet checked: VoiceOver labels, reduced motion, contrast of the disabled button text, layout at 320 px width.
