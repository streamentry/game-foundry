# DESIGN: The Second Arrow

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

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

## Design system

**Typeface.** Manrope (variable font, `fonts/Manrope-Variable.ttf`), by The Manrope Project Authors, SIL Open Font License 1.1 (`fonts/OFL.txt`). Body text uses the regular weight; titles and button labels use wght 700 through a `FontVariation` in `scripts/palette.gd`. The same font is set as the project's `theme/custom_font`, and custom-drawn board text reads it from `Palette.body_font()`.

**Palette.** Unchanged from the mindful-mechanics base: the dark slate-teal ground and cream ink carry this game, and the sage accent is kept. Every text pair is at least 4.5:1 (tests/test_contrast.gd).

| Token | Hex | Role |
| --- | --- | --- |
| BACKGROUND | #1F2A2E | Dark slate-teal ground (one of two dark games in the set) |
| INK | #F4F1E8 | Cream ink: text, focus ring, the solid First Arrow in the icon |
| INK_DARK | #13191B | Text on the sage primary button |
| PANEL | #2A3A3E | Button and card fill |
| PANEL_HOVER | #3A4F54 | Hover and pressed fill |
| ACCENT | #8FB8A8 | Sage: primary button, steadiness arc, ridge line in the icon |
| ACCENT_HOVER | #A8CCBD | Primary button hover and pressed |
| DISABLED_INK | #B9C2C0 | Locked stage text |
| FOCUS | #F4F1E8 | 3 px focus ring |
| RING / RIM / POOL | #33474C / #4D676C / #3E6259 | Board rings, ridge rim and centre pool |
| FIRST | #E8C872 | Warm sand: First Arrow telegraph |
| SECOND | #D98C6A | Clay: Second Arrow circles and squares |
| HOT | #E0533D | Vermilion diamond: hot Second Arrow |

**Shape language.** Buttons are pills (corner radius 40, which Godot caps at half the height, so every button is fully rounded at every text size). Normal buttons have no border. The focus ring is a 3 px cream outline drawn 4 px outside the button, so it sits on the dark ground and stays at 3:1 or more against both the sage and the panel fills. Panels and the overlay card have 20 px corners, no border, and a soft shadow (size 8, black at 35% alpha).

**Icon.** Generated by `tools/make_icon.py` (original abstract art, no text). A dark slate field holds one solid cream arrow pointing down-right and landing on a single sage ridge line. A second arrow, drawn as a faint outline and turned aside above the ridge, is the one not taken. In the rules, the solid arrow is the First Arrow the player cannot avoid, the ridge is the steadiness the player keeps, and the outline is the Second Arrow the player declines. The motif reads at 60 px (`docs/icon-60.png`).

**What sets it apart.** Of the mindful-mechanics games, it is one of two on a dark ground, and it pairs pill-shaped, shadowed controls and a Manrope typeface with an icon built on one ridge and the arrow not taken.

## Stage names, win reward and badges (2026-12-06)

- **Stage names.** `Stages.stage_name(i)` gives each of the 60 stages an original two-word landscape name. The play header stays "Stage N · Wave a/b" because a longer header overflowed the 568×320 landscape side column (test_fold failed by 8 px). Names appear in the stage-select "Up next" line and in each tile's screen-reader name.
- **Settled ridge.** On a win the board draws a static sage ring and 1–3 ink stones under the centre, by steadiness left (`Rules.win_tier`: 3 at 85% or more, 2 at 50% or more, else 1). Tier is shown by stone count, never colour alone. The line describes the run (Still, Settled, Steady); there is no score, rank or best. Nothing animates, so reduce motion changes nothing.
- **Badges.** The shared `milestones.gd` counts distinct stages cleared (either pace) and awards named badges at 10, 25, 50 and 60. Badges are never lost.
- **High contrast.** Settings toggle, default off: brighter board colours with ≥7:1 contrast and an ink outline on arrows. Shapes and rules are unchanged.

## Planned events (not built)

The game has no game-specific event-funnel analytics and the brief forbids them in this prototype. If measurement is approved later, the minimal event list is: first_open, stage_start, stage_win (stage, pace, tier), stage_loss (stage, pace), settings_change (key only), badge_earned. None is implemented; no game content leaves the device.

## Stage plan (L3, L6)

`tests/test_stage_plan.gd` proves all 60 stage seeds and all 60 wave-schedule fingerprints are distinct at both paces. Difficulty rises monotonically (waves, speed, gaps). There are no breather stages yet (L6 still open): a later change could lower speed on every tenth stage, but test_levels' ramp table would need re-measuring first.
