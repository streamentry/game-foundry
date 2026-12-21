# Empty Boat design

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## Positioning

A short river run for adults about letting go. The player steers a small boat down sixty stretches of river. Each stretch has boats to avoid, calm water to drift in, and a river mouth to reach. The boat starts loaded with five pieces of cargo, and pieces can only be let go when the boat is calm. The Buddhist empty-boat parable is the source idea; the game names it nowhere and makes no claim about it.

Who: adults 40 and over (age band not yet validated). What: a calm river run with a simple rule to find. Not validated: demand, age fit, and anything about wellbeing.

## Three adjectives

- Dry
- Patient
- Loosely funny

## Palette (ink on paper, night river)

| Role | Hex | Intent |
| --- | --- | --- |
| Ink background | #0d1421 | Night water and the page background |
| Ripple lines and land | #2a3857 | Decorative land and the normal button fill |
| Bank paper | #d9cfb8 | River banks and button borders |
| Lantern amber | #f2b35b | Focus ring, button hover fill, progress fill |
| Panel and panel edge | #151e32 / #34456b | Dialog panels (faint lighter-navy 1 px edge) |
| Player hull and text | #f2ead8 | Brightest shape, body text, pressed fill, focus ring |
| Outline ink | #080c14 | Shape outlines on paper, so shapes read without colour |
| Other boats | #7d7b74 | The muted boats, drawn with a cross stripe |
| Disabled text | #a39e8f | Disabled button labels (lightened to reach 4.5:1) |
| Muted text | #b9b19e | Secondary labels and hints |
| Warning | #e0604e | Bump ring and the river mouth line, always with a text label |
| Calm water | #17213a | The calm band behind the words "Calm water" |
| Scroll track and grabber | #151d2e / #4a5876 | Thin scrollbar: low-contrast track, visible grabber |

Every text pair is listed in `scripts/palette.gd` (`TEXT_PAIRS`) and checked at 4.5:1 or better by `tests/test_contrast.gd`. Colour is never the only cue: cargo is a row of tags, a bump draws a ring, the river mouth has a labelled line, a dropped piece says "✓", and the stillness and cooldown bars come with text.

## Type

- Title 26 px; body and buttons 22 px; small labels 18 px. All sizes are rescaled by the text size setting (100%, 125%, 150%).
- Typeface: Fraunces (see Design system). Headings and button labels use its bold weight.
- Buttons are at least 48 px tall. Piece and steer buttons are 48 px.

## Layout

- One compact header: title and a Menu button.
- Header: title, Pause and Menu. After a win Pause reads Next stretch; after a loss it reads Try again. Restart lives in the menu behind a confirm.
- Nothing overlays the river. Two short status lines sit above it, with the stillness and cooldown bars under them. The river takes all the space that is left.
- Portrait: steer buttons, then a 2-column piece grid below the river. Landscape (text at 100%): the river on the left at about half the width, the controls on the right.
- A dropped piece is a quiet "left behind" chip in its grid slot, not a button; remaining pieces stay normal buttons.
- At 125% or 150% text, the layout stacks in portrait, the piece buttons go to one column, and the page scrolls.
- The first-run "How to play" is a centred dialog, at most 90% of the screen wide. While it is open the game's buttons are hidden, so the dialog's Start button is the only control on screen.

## Button states

Flat boxes from the palette, set on one theme for the whole screen:

| State | Fill | Border | Text |
| --- | --- | --- | --- |
| Normal | Ripple lines | Bank paper | Player hull |
| Hover | Lantern amber | Lantern amber | Ink |
| Pressed | Player hull | Player hull | Ink |
| Disabled | Ink background | Ripple lines | Disabled text |
| Focus | none (ring) | Lantern amber, 2 px | unchanged |

## Stillness rule

Letting go needs calm. A piece can be let go only when all of these hold, checked in this order:

1. The run is still going.
2. The cooldown since the last drop has ended (3 s on Normal, 2.5 s on Slow).
3. The controls have been released for the drift window (1.5 s on Normal, 1.2 s on Slow).
4. Fluster is at or below 20.

A refused drop returns a reason (`run over`, `not carried`, `wait`, `still steering`, `too flustered`) and leaves the run unchanged. The message above the river says the reason in words; the stillness bar and cooldown bar show progress.

Slow is never stricter than Normal. Slow scrolls more slowly, its drift window and cooldown are shorter, and its steering, lock and Fluster settle per stretch travelled, so the same stretch is played the same way on both paces. A test checks that the drifting policy's margin on Slow is never below Normal's, in whole Fluster points.

## Stretches

Sixty stretches are generated from their index (`scripts/stretches.gd`). Each has calm water first, then traffic. Traffic density, the speed and width of the boats' cut-across swings, river width, bends and stretch length all rise gently with the index. Calm water shrinks as the index rises.

## Level plan: five reaches

The sixty stretches run as one river in five reaches of twelve (`Stretches.REACHES`, `REACH_SIZE`). Each stretch has a short name (`Stretches.NAMES`, `title_of`), shown in the stretch list, on Continue and in the win line; the first stretch of each reach carries the reach name. Names are original plain river words.

| Reach | Stretches | What changes (from `stretches.gd`) |
| --- | --- | --- |
| Reed Shallows | 1–12 | Opening: stretches 1–5 have 300 units of empty river after the calm water and bumps at 60% cost (introduce). Full cost from 6 (test). |
| Mill Reach | 13–24 | More boats and slightly narrower water; calm water starts to shorten. |
| Willow Bends | 25–36 | Bends grow; boats swing wider and faster. |
| Stone Narrows | 37–48 | Water narrows further on average; calm water is shorter. |
| Salt Estuary | 49–60 | Densest traffic and shortest calm water: the combine stage (drifter bumps rise most here, see README ramp). |

One rule (let go only when calm) is introduced in Reed Shallows and pressured by every later change; there is no second mechanic, so G6 "a new idea every 8–12 levels" is met only as rising pressure per reach, not as new rules. Not playtested.

Journey markers: each cleared stretch keeps its calmest peak Fluster (`profile.best_peak`, shown as "calmest peak N"); a dry milestone line follows the win when the cleared count first reaches 10, 25, 50 or 60, or when a reach's last stretch is first cleared (`Copy.milestone_for`).

## Feedback tiers

| Moment | Feedback |
| --- | --- |
| Hold steer / drag | Boat moves the same frame; stillness bar empties. |
| Drop refused | Message above the river says why; nothing else moves. |
| Piece let go | Outline and cargo tags shrink at once; the slot becomes a "left behind" chip; cooldown bar restarts. |
| Bump | Coral ring around the boat (pulses unless Reduce motion); Fluster rises in the status line. |
| Reach the mouth (largest) | Static mouth scene: "Mouth reached" label and one amber lantern per piece let go (`RiverView.win_marks`); win line with peak Fluster, calmest-yet note and any milestone line. No sound, no flashing. |

## Event list (defined, not instrumented)

No game-specific event-funnel analytics by design; these names exist so a future, disclosed, store-provided measurement can use them: `first_launch`, `howto_closed`, `stretch_start(index, pace)`, `stretch_won(index, peak)`, `stretch_lost(index)`, `stretch_quit(index)`, `hint_shown(index, level)`, `milestone(kind)`. There is no daily mode, so no `daily_play`.

## Why

The parable is about letting go as a settled act, not a reflex. Dropping everything at once is not allowed: each drop needs stillness first. Keeping everything means steering constantly with a heavy boat, so the boat is bumped more often and can never settle. Constant steering never gets calm enough to drop. A player who drifts in calm water and lets go one piece at a time reaches the mouth. Onboarding names the controls only; the rule is left for the player to find.

## Signature interaction

Letting go. Each piece button removes one item for good, but only when the message above the river says the boat is ready. The boat's outline and cargo tags shrink at once, so cause and effect are on the same screen.

## Accessibility notes

- Steering works with hold-to-steer buttons or a press and drag on the river. Touch and mouse drags on the board are accepted by the board, so the page never scrolls under a finger (`tests/test_scene.gd`).
- Reduce motion (Settings) stops the scrolling river ripples and the bump pulse. The rules are unchanged; a seeded run ends identically with the setting on and off.
- Text size 100%, 125% and 150% (Settings).
- No timer ends a run by itself: a run ends only by Fluster or the river mouth. Pause is always available.
- Text is plain, with no praise and no health or wellbeing language.
- Not yet checked: VoiceOver on a device, and any playtest with adults 40+.

## Design system

- Typeface: Fraunces by The Fraunces Project Authors, SIL Open Font License 1.1. Source file `fonts/Fraunces-Variable.ttf` (licence `fonts/OFL.txt`). The game uses two instances built as resources: `fonts/body.tres` (wght 400, opsz 14, WONK 0, SOFT 50) for body text and `fonts/bold.tres` (wght 700, opsz 24) for headings and buttons. The raw TTF defaults to Black with WONK on, so it is never used directly. Loaded by `Palette.body_font()` and `Palette.bold_font()`; `body.tres` is the Theme default font and `theme/custom_font`.
- Palette: the table above, with every value in `scripts/palette.gd`. Lantern amber (#f2b35b) is the one warm accent, used for focus, hover and progress only. Warning coral is kept for warnings.
- Shape language: 14 px corner radius on every panel, chip, band and button. Buttons and chips have 1 px or 2 px borders as in the table. Dialog panels have a faint lighter-navy 1 px edge and a soft shadow (size 10, black at 40%, 4 px down). The focus ring is 2 px lantern amber. Touch targets stay at least 48 px.
- Icon: `tools/make_icon.py` writes `icon.png` (1024, full bleed), `icon_bg.png` and `icon_fg.png`. Motif: a cream hull, open at the top like an empty rowing boat, on night navy water, with two lighter-navy ripple arcs beneath it and one amber lantern dot above the bow. The hull stands for the empty boat of the rules (cargo let go, the hull left bare). The lantern is a visual accent with no rule meaning. Original abstract art, no text.
- Visual difference: a dark night-river game in a soft serif face, with a warm amber lantern accent and 14 px rounded panels; with Second Arrow it is one of only two dark games, and the only one lit by amber.
