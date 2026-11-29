# Note & Dissolve: design

## Positioning

A recognition game about noticing a passing thought, naming it with its label, and keeping the centre clear. Audience: adults aged 40 and older (age band recorded per playtest; not validated). The player is not asked to be fast. The reactive verbs (grab, strike) are available and tempting; the calm verb (name) is the one that clears a session. This is a prototype for testing that counter-intuitive rule. It is not a wellbeing product and makes no claim about calm, stress, mood, memory or cognition.

## Three adjectives

- Unhurried
- Exact
- Still

## Sessions

Sixty sessions are generated from their index in `scripts/sessions.gd`; nothing is stored. Each session is a number of arrival waves; each wave brings a burst of thoughts at the same moment.

| Sessions | Labels | Burst per wave | Neutral every | What changes |
| --- | --- | --- | --- | --- |
| 1–8 | 2 | 1 | 4th | Start: Remembering and Wanting only |
| 9–16 | 3 | 2 | 4th | Anger joins (first red thoughts); bursts of two |
| 17–18 | 3 | 2 | 3rd | More neutral thoughts |
| 19–24 | 4 | 2 | 3rd | Planning joins |
| 25–32 | 4 | 3 | 3rd | Bursts of three |
| 33–34 | 5 | 3 | 3rd | Worry joins |
| 35–60 | 5 | 3 | 2nd | Every second thought is neutral; narrower ring and faster drift throughout |

Neutral thoughts (Remembering) are in every session: they can only be named, so a session cannot be cleared by grabbing or striking alone. Slow pace is the gentler setting of the same session: slower drift and longer gaps. Normal is always faster.

## Palette

| Role | Hex | Intent |
| --- | --- | --- |
| Background (sand) | #F4EFE6 | Page surface; light, low glare |
| Courtyard ground | #E9E1CF | Board base and ground buttons |
| Ring band | #DCD1B8 | Marks the naming zone without a hard edge |
| Ink | #1D262B | All text and outlines |
| Craving gold | #E0A526 | Grabbable thoughts; ink text on the button |
| Aversion red | #B8402F | Strikable thoughts; white text on the button |
| Neutral slate-blue | #4E6B82 | Remembering; white text on the button |
| Outline | #2A1E0C | Dark edge on every shape so colour is never the only cue |

Every text colour on every background is listed in `scripts/palette.gd` (`TEXT_PAIRS`) and checked at 4.5:1 or better by `tests/test_contrast.gd`.

## Type sizes

- Title: 28 px. Body, status, buttons: 22 px. Text size options: 100%, 125%, 150%, applied through one theme (`apply_text_scale`).
- Font: Godot default. No custom face yet.

## Signature interaction

Each label has its own shape as well as colour: circle (Wanting), diamond (Planning), spiky star (Anger), jagged arrow (Worry), square (Remembering). Each name button shows the label and its shape.

- Name: press a name button while a matching thought is inside the ring. The oldest matching one is named.
- Grab: press and hold a gold thought for 0.6 s. The ring around it fills, and the status line shows the percentage. Moving more than 24 px cancels the hold.
- Strike: swipe at least 28 px across a red thought, or tap it to select it and press Push away (the same split, one tap).
- Every touch or mouse event on the courtyard is consumed there, so a gesture never scrolls the page.

## Hidden rule and hints

Onboarding (`scripts/copy.gd`, `HOW_TO_PLAY`) explains the controls only. It never says that grabbing or striking creates thoughts, or that naming removes them. `HIDDEN_RULE_WORDS` lists the words that must not appear there; `tests/test_copy.gd` checks it and checks the store listing.

Hints appear after two failed attempts at the same session: first a question ("What happened to the thoughts you grabbed?"), after three failures a plainer hint. The thresholds are `Rules.HINT_AFTER_FAILS` and `Rules.PLAIN_HINT_AFTER_FAILS`.

## Difficulty

The ramp is measured in `tests/test_levels.gd` with a scripted noter that names the wrong label on one press in six, on Slow:

| Sessions | Clear rate | Average clutter |
| --- | --- | --- |
| 1–10 | 100% | 0.00 |
| 11–20 | 100% | 0.00 |
| 21–30 | 100% | 0.00 |
| 31–40 | 80% | 0.30 |
| 41–50 | 70% | 0.40 |
| 51–60 | 0% | 4.40 |

This is a model of play, not evidence about people.

## Accessibility notes

- Touch targets: name and action buttons at least 56 px tall and wider than their text; menu and pace buttons 48 px or taller; courtyard hit radius 34 px.
- Every label has a shape and text in addition to colour.
- No timer: thoughts drift continuously, Slow is the default pace, and clutter at five is the only failure. A session ends after the last thought leaves.
- Grab needs a hold (no single-tap route yet; see the QA checklist, X2). Strike has a swipe and a single-tap route: tap a red thought, then press Push away.
- Layout: the courtyard and the name grid are the first screen at 100% text on every viewport (`tests/test_fold.gd`). Portrait stacks the header, courtyard and grid; landscape puts the courtyard on the left and the grid on the right. The clutter count, thoughts to come and held number sit in the courtyard's bottom-left corner, Push away in its bottom-right corner, and messages at its top. The how-to panel opens over the courtyard on first run and from Menu.
- Scrollbars use the palette: a thin INK track and a visible grabber.
- Reduce motion keeps the held number fully visible instead of fading it (the held number is not faded in this build, so the setting changes nothing yet).
- Not tested with adults 40+ and not tested with a screen reader.
