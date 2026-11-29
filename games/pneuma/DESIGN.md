# Pneuma design

## Positioning

A one-handed kite game for adults who like precise, readable skill games. The player learns that how they hold and release changes the wind. It makes no health, breathing-benefit or calming claims; it describes only what the player does.

## Three adjectives

- **Readable**: one input state at a time, a gap is either open or closed.
- **Patient**: nothing punishes a slow hand; speed is set by the player.
- **Tactile**: the kite's inertia and the wind's buffet are the feedback.

## Palette

| Role | Hex | Use and contrast intent |
| --- | --- | --- |
| Paper | #F4EFE3 | Background; ink on paper is about 13:1 |
| Ink | #1F2A2E | Outlines and text; high contrast on paper |
| Teal | #2F6F73 | Kite, buttons and passed-gate ticks; cream text on teal is about 5:1 |
| Teal deep | #24565A | Pressed button state |
| Kraft | #C9B98F | Gate pillars; decorative, outlined in ink |
| Rust | #A8432A | Crash cross and high turbulence fill; always paired with text |
| Mist | #D5E3E0 | Breath ring backdrop |

Colour is never the only cue: passed gates get a tick, crashes get a cross and words, the next gate is outlined thicker, the turbulence bar carries a percentage.

## Type

- Title 32 px; body and buttons 22 px minimum; labels wrap rather than shrink.
- Buttons are at least 56 px tall; the hold button is 120 px.
- Layout assumes 414 x 896 portrait, 16 px side margins.

## Signature interaction

Hold to rise, let go to glide. Inertia means the kite floats briefly at the top of a rise and eases into a sink. Fast switching adds turbulence, a deterministic buffet that pushes the kite off its line, so a panicked rhythm loses to a steady one.

## Accessibility notes

- No timers, no reflex requirement: the next gate waits until the kite reaches it.
- The breath ring is a visual suggestion only; it is never required.
- Keyboard fallback: Space holds. Large touch target for the hold action.
- Pace Slow stretches the whole flight, so more time is available without changing the rhythm.
- No microphone; no motion-only feedback for essential states.
- Not yet tested for contrast tooling, screen readers, or reduced motion; the buffet is the only motion effect.
