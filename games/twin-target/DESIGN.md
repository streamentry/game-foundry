# Twin Target design

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Feel: a grown-up tabletop arithmetic ritual, not a school exam. Two round target motifs are the distinctive identity. Warm paper #F4F0E6, ink #193B3E, terracotta #A64B26, pale card #FFFAF0. Ink/paper contrast approximately 10:1 (verify captures). Use default Godot font in this slice; production candidate pairing OFL Source Serif 4 / Atkinson Hyperlegible, not bundled yet. 2-column large cards, minimum 54px control height, 17px helper text, adjustable card and feedback text. No color-only selection: arrow, dot, check. Scroll rather than hide controls. No forced timing, streak loss, audio or motion requirement.

First session: two visible targets, a short instruction, three card combinations per target. Signature moment is both checkmarks and the joined twin rings (see Solve moment below); optional haptic not implemented. No claim of brain benefits. Native visual review, large text and accessibility tests required before release. Screenshots must be actual captures. Original geometric placeholder icon.

## Loop (G1)

Read the two targets → pick one (ring and button marked ▶) → tap card, operator, card → expression line and cards update → one value left: solved (ring fills, ✓) or "Not quite" → reset for the other target → both solved: rings joined by an ink bridge → Next hand.

## Help ladder (G8, 2026-12-12)

Hint press 1 names a stepping stone only ("A good first step makes 5."); press 2 in the same position names and pre-selects the step ("Try 2 + 3."), the player still taps the second card. Any move, undo or reset returns the ladder to step 1. No hint counter, no penalty. Pure rule: `Rules.hint_for`, tested over all 48 targets (`tests/test_hint.gd`, `tests/test_hint_ui.gd`).

## Solve moment and motion (A6, F3, F4)

`twin_rings.gd` draws two ink target rings above the goal buttons. Active target: thicker outer ring. Solved: terracotta centre, pale number, drawn check mark (shape, not colour). Both solved: an ink line joins the rings. The only motion is a 0.22 s ease-out ring pop on the solve that ends exactly at rest; "Reduce motion" (saved, optional key in the v1 save) makes it instant. Effects never gate input.

| Event | Motion | Reduced motion |
|---|---|---|
| Target solved | ring radius +12 % → rest, 0.22 s ease-out | none, state drawn at once |
| Both solved | bridge line drawn | same |

## Journey (P2, P4)

Practice line: "Practice • hand 3 of 24 • 7 of 48 targets" (practice completions only; daily solves never subtract). One calm status sentence when 1, 6, 12 or 24 hands have both targets. No streaks or badges. Save keys keep the original `p:<id>:<t>` format (ids arrive from JSON as floats, e.g. `p:1.0:0`); `progress.gd` accepts both forms.

## Layout gates (U1–U4)

Safe area: vendored `safe_area.gd` (verbatim template) insets the content; background bleeds. Tests: `test_text_size.gd` (≥16 px text, ≥48 px buttons, no horizontal overflow at 375×667 and 414×896, both text sizes), `test_contrast.gd` (all text pairs ≥4.5:1), `test_safe_area.gd`.

## Hand plan by solver effort (L4, G6)

Route count = ordered legal move sequences reaching the target (`Rules.count_routes`, `tests/test_routes.gd`). Fewer routes ≈ harder to find; this is solver effort only, not observed difficulty. Practice opens with wide targets (hands 1–8: first targets 144–200 routes) and moves to narrow ones (hands 9–24: mostly 4–72). Narrowest: hand 22 target 44 (4), hands 9 and 10 second targets (8). Hand order is unchanged; a breather/reorder pass needs playtest retries first.

## Events (E2, definitions only; nothing is collected)

first_launch, hand_start (mode, hand id), target_solved (target index, hint level reached), both_solved, hint (level), undo, reset, daily_play, challenge_copied. no third-party analytics SDK is present; these names exist so a future, disclosed, store-provided measure uses one vocabulary.
