# Pneuma design

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Concept (one sentence)

A paper kite is flown through gaps with one input: press and hold to lift, let go to glide and sink. For adults aged 40 and over, who like precise, readable skill games. The age band within 40+ is `unknown` and the fit is `not validated` (see docs/playtest.md).

## Position

The mechanic is the lesson. Quick switching stirs the air and pushes the kite off its line; a steady, unhurried rhythm keeps the air quiet. The game describes what the player does and makes no health, breathing-benefit, calm or cognitive claims. The onboarding explains the controls only.

## Three adjectives

- **Readable**: one input state at a time; a gap is either open or closed for the kite.
- **Patient**: nothing punishes a slow hand; Slow pace stretches the whole flight.
- **Tactile**: the kite's inertia and the air's buffet are the feedback.

## Loop

Read the next gap (outlined thicker) -> press and hold to lift, or let go -> watch the Lift bar, the Air bar and the kite -> pass the gap or lose the run -> hint after repeated losses -> finish the course: the clear bloom, the course's lowest Air peak, and a Next course button that opens the next course (holding the board replays this one).

## Design system

**Typeface:** Nunito (variable font, `fonts/Nunito-Variable.ttf`), licence SIL Open Font License 1.1 (`fonts/OFL.txt`). Body text is weight 400 via `fonts/body.tres` (the raw .ttf defaults to 200); titles and buttons weight 700. `fonts/body.tres` is the Theme default and the project's custom font.

**Palette** (defined in `scripts/palette.gd`, built into one Theme in `scripts/theme_builder.gd`):

| Token | Hex | Role |
| --- | --- | --- |
| PAPER | #DDEDEE | Aqua mist page ground; ink on paper 9.9:1 |
| PANEL | #F3F9F8 | Pale mist white: buttons, panels, board; ink on panel 11.2:1 |
| INK | #163C40 | Deep teal text, outlines, bar frames |
| TEAL | #2F6F73 | Accent: kite, button edges, lift and Air fills, scrollbar grabber |
| TEAL_HOVER | #D6E9E7 | Button face on hover; ink 9.5:1 |
| TEAL_DEEP | #24565A | Pressed button face, focus ring, board edge while holding; panel text 7.7:1 |
| TEAL_SOFT | #7FAFAC | Soft 2 px edge of panels and board |
| DISABLED | #3E5557 | Disabled button text (locked courses); 6.0:1 on DISABLED_FACE |
| DISABLED_FACE | #D3E2E1 | Disabled button face |
| KRAFT | #8E7A4C | Gate pillars and halo. Deepened from #C9B98F, which was 1.6:1 on paper; the pillars need 3:1 |
| RUST | #A8432A | Crash cross and high Air fill; 5.0:1 on paper |
| MIST | #528C8A | Guide disc (3.2:1 on paper); its arc is PANEL (3.6:1) |

**Shape language:** panels and the board have radius 24 px; buttons are full capsules (radius clamped to half the height). Borders are 2 px soft teal (buttons 2 px teal); the focus ring and the holding board edge are 4 px. No shadows anywhere. Touch targets stay at 48 px or more.

**Icon** (`icon.png`, made by `tools/make_icon.py`): a kraft dot, the held breath, with three rings of air that spread outward on a deep teal field. The rings are the stirred air that each switch between holding and letting go leaves behind, the same air the Air bar measures. No text or letters.

**What sets it apart:** Pneuma is the set's aqua-mist game: aqua mist with pale capsule buttons, deep teal ink and a rings motif.

Colour is never the only cue: passed gates get a tick, crashes get a cross and words, the next gate is outlined thicker, the Air bar carries a percentage and a mark, holding shows an arrow on the Lift bar.

## Type

Nunito throughout: body and buttons 22 px, small 18 px, title 32 px at 100 percent; titles and buttons weight 700. Text size settings: 100, 125 and 150 percent, applied to every font through the Theme. Labels wrap; buttons keep whole labels and wrap as rows.

## Layout

Portrait: board above controls. Landscape (wider than 1.1 times tall): board and controls side by side. The page scrolls vertically only. Safe-area insets come from `scripts/safe_area.gd`.

## Signature interaction

Hold to lift, let go to glide. Inertia means the kite eases into a rise and into a sink. Each switch between holding and letting go adds air, which decays over time and gusts the kite. A steady rhythm meets each gate at the same height; a quick rhythm arrives everywhere at once.

## Clear moment and feel (added 2026-12-05)

| Event | Visual | Vibration (phones, Settings > Vibration) |
| --- | --- | --- |
| Gate passed | tick on the gate (unchanged) | one 12 ms pulse at 35 percent |
| Course cleared | three rings spread from the kite over 0.9 s with ease-out and fade to nothing (`scripts/bloom.gd`); pennants on the passed gates; a CLEARED stamp (INK on PANEL, tilted 4 degrees); Next course button | three soft pulses within 270 ms |
| Run lost | cross on the kite and the reason in words (unchanged) | two 24 ms pulses |

Reduce motion: the rings are drawn once at their end size, with no movement. No flashes: ring alpha only fades. Vibration is on by default and sends nothing when off, on desktop or headless (`scripts/haptics.gd`). The game still has no sound.

## Records and milestones (added 2026-12-05)

Each clear records the flight's Air peak as a whole percent; the lowest is kept per course (`calm_best` in the save, `-1` for none; old saves load with no records). The clear line reads "Air peak 22%. First clear.", "A new low." or "Your lowest: 18%.". The course list shows "Cleared, lowest Air 18%" and a summary line. Milestones at 10, 25, 50 and 60 cleared courses: First Ten Skies, Quarter Course, Half the Coast, Whole Coast, shown once on the clear that earns them and always in the course list. None of these strings use the hidden-rule or benefit words (`test_records.gd`).

## Event list (E2)

No game-specific event-funnel analytics are built or sent. If store-provided measurement ever needs in-game events, these are the names: `first_launch`, `intro_done`, `course_start` (level, pace), `course_clear` (level, air_peak), `course_lost` (level, reason), `hint_shown` (level, stage), `next_course`, `setting_changed` (name, value). Adding any of them needs a privacy review and updated store answers first.

## Level plan

Courses 1-2 are wide and teach the hold alone; 3-5 narrow the gap; 6-15 rotate three hold lengths (1, 1.5 and 2 s); crosswinds start at course 16 on every second course; the gap narrows from 10 to 8 units across 6-60 (README ramp table, asserted in `test_levels.gd`). No breather courses yet (L6 still fails).

## Accessibility notes

- No timers and no reflex requirement: the next gap waits for the kite.
- Press and hold on the board or the large button; Space holds on a keyboard. No swipes are needed.
- The guide ring is a visual aid only; Reduce motion stills it.
- Every control has text; the board and icon-less controls carry accessibility names that update with state.
- No microphone, sensors, network or accounts.
- Not yet tested: screen readers, reduced-motion review with players, adults 40+ playtests.
