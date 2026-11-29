# Note & Dissolve: design

## Positioning

A quiet recognition game about noticing a passing thought, naming it correctly, and letting it go. The player is not asked to be fast. The reactive verbs (grab, strike) are available and tempting; the calm verb (note) is the one that clears the courtyard. This is a prototype for testing that counter-intuitive rule, not a wellbeing product: the game makes no claim about calm, stress, mood, memory or cognition.

## Three adjectives

- Unhurried
- Exact
- Still

## Palette

| Role | Hex | Intent |
| --- | --- | --- |
| Background (sand) | #F4EFE6 | Page surface; light, low glare |
| Courtyard ground | #E9E1CF | Board base and inactive pace button |
| Ring band | #DCD1B8 | Marks the noting zone without a hard edge |
| Ink | #1D262B | All text and outlines; highest contrast on sand |
| Craving gold | #E0A526 | Grabbable thoughts; ink text on the button |
| Aversion red | #B8402F | Strikable thoughts; white text on the button |
| Neutral slate-blue | #4E6B82 | Remembering; white text on the button |
| Outline | #2A1E0C | Dark edge on every shape so colour is never the only cue |

Contrast intent: body text and button labels aim for WCAG AA (4.5:1 or better). These pairs have not been measured with a tool yet; check before any release.

## Type sizes

- Title: 28 px
- Body, status, messages, buttons: 22 px
- Floating held number: 22 px
- Font: Godot default. No custom face yet.

## Signature interaction

Each label has its own shape, not only its own colour: circle (Wanting), diamond (Planning), spiky star (Anger), jagged arrow (Worry), square (Remembering). The button names the label and its shape. Players learn to match shape to label, then press the label while the thought is in the ring.

- Note: press a label button while a matching thought is inside the ring. The oldest one dissolves.
- Grab: press and hold a gold thought for 0.45 s. The hold ring fills as feedback.
- Strike: tap a red thought.

## Accessibility notes

- Touch targets: label buttons 72 px tall, pace and restart 56 px, courtyard hit radius 34 px.
- Every label has a shape and text in addition to colour.
- No timer forces a choice: thoughts drift slowly, Slow pace is the recognition-first option, and clutter is the only failure.
- Tap and hold are the only inputs; there is no fast-gesture requirement.
- Not yet tested with adults 40+. Not yet tested with screen readers; buttons have text labels.
