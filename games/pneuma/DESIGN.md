# Pneuma design

## Concept (one sentence)

A paper kite is flown through gaps with one input: press and hold to lift, let go to glide and sink. For adults aged 40 and over, who like precise, readable skill games. The age band within 40+ is `unknown` and the fit is `not validated` (see docs/playtest.md).

## Position

The mechanic is the lesson. Quick switching stirs the air and pushes the kite off its line; a steady, unhurried rhythm keeps the air quiet. The game describes what the player does and makes no health, breathing-benefit, calm or cognitive claims. The onboarding explains the controls only.

## Three adjectives

- **Readable**: one input state at a time; a gap is either open or closed for the kite.
- **Patient**: nothing punishes a slow hand; Slow pace stretches the whole flight.
- **Tactile**: the kite's inertia and the air's buffet are the feedback.

## Loop

Read the next gap (outlined thicker) -> press and hold to lift, or let go -> watch the Lift bar, the Air bar and the kite -> pass the gap or lose the run -> hint after repeated losses -> finish the course to open the next.

## Palette

Defined in `scripts/palette.gd`, built into one Theme in `scripts/theme_builder.gd`.

| Role | Hex | Use |
| --- | --- | --- |
| Paper | #F4EFE3 | Background; ink on paper is 12.8:1 |
| Ink | #1F2A2E | Text and outlines |
| Teal | #2F6F73 | Kite, buttons, passed-gate ticks; paper text on teal is 5.0:1 |
| Teal hover | #2A6568 | Button hover; paper text 5.8:1 |
| Teal deep | #24565A | Pressed button; paper text 7.2:1 |
| Disabled | #5B6E70 | Locked courses; paper text 4.7:1 |
| Kraft | #C9B98F | Gate pillars, focus ring |
| Rust | #A8432A | Crash cross and high Air fill; always with text or a mark |
| Mist | #D5E3E0 | Guide ring backdrop |

Colour is never the only cue: passed gates get a tick, crashes get a cross and words, the next gate is outlined thicker, the Air bar carries a percentage and a mark, holding shows an arrow on the Lift bar.

## Type

Body and buttons 22 px, small 18 px, title 32 px at 100 percent. Text size settings: 100, 125 and 150 percent, applied to every font through the Theme. Labels wrap; buttons keep whole labels and wrap as rows.

## Layout

Portrait: board above controls. Landscape (wider than 1.1 times tall): board and controls side by side. The page scrolls vertically only. Safe-area insets come from `scripts/safe_area.gd`.

## Signature interaction

Hold to lift, let go to glide. Inertia means the kite eases into a rise and into a sink. Each switch between holding and letting go adds air, which decays over time and gusts the kite. A steady rhythm meets each gate at the same height; a quick rhythm arrives everywhere at once.

## Accessibility notes

- No timers and no reflex requirement: the next gap waits for the kite.
- Press and hold on the board or the large button; Space holds on a keyboard. No swipes are needed.
- The guide ring is a visual aid only; Reduce motion stills it.
- Every control has text; the board and icon-less controls carry accessibility names that update with state.
- No microphone, sensors, network or accounts.
- Not yet tested: screen readers, reduced-motion review with players, adults 40+ playtests.
