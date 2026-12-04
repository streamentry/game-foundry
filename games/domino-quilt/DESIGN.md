# Domino Quilt — design system

Promise: a pocket-sized deduction ritual, not a competitive domino table. Tactile, orderly, warm. Indigo ink #203b48, cream paper #f6e6c5, ivory cells #fff8e9, amber selection #f0c37c, teal placed #a6cbbb, rust heading #8c4a24. Approximate contrast ink on cream > 9:1; native checks pending. Prototype uses Godot default font; production direction: editorial serif heading with clear sans numerals (OFL family selection and licensing pending). Type 16/18/21/24/30; 48px minimum cell width, 64px cell height; scroll rather than shrink. Match tags carry pairing meaning without color; placement and lifting are explicit. A completed quilt is the signature visual moment. No compulsory motion, audio or haptics; future 120ms soft tile-settle, optional quiet click and reduced motion. Icon: stitched domino panels, original SVG placeholder. Screenshot sequence: discover numbers, pair neighbors, remaining pair checklist, completed quilt, send a challenge. Actual native captures only. Test 375x667, 414x896, safe areas, larger text, keyboard focus and color-blind visibility before release.

## v0.2 behaviour (2026-12-04 improve run)

- **Hints explain one deduction.** Hint first lifts a placed pair that is not in the solution ("That 0-2 pair does not belong there. Lifted it; Undo puts it back."). Otherwise it applies the first forced move from `rules.gd`: *lonely cell* (a free cell with one legal neighbour) or *only place* (an unused pair with one legal placement), and names the reason. Only then does it fall back to the solution-backed pair. These two rules alone solve 17 of the 24 boards (`test_hints.gd`).
- **Joined tiles.** A placed pair draws as one domino: partner-facing corners square, that border removed, 2 px expand margin across the 4 px gap. The "n / x-y" tag stays on each half, so pairing is never colour-only.
- **Patchwork finish.** On solve, tiles alternate teal #a6cbbb and clay #e9b9a0 (ink 6.7:1 on both), a "QUILT COMPLETE · Board NN" banner appears in rust, and "Quilts finished: n of 24" counts practice boards (saved under `finished`, old saves load with 0).
- **Shared stack.** Vendored `display.gd`, `safe_area.gd`, `feedback.gd`, `motion.gd` and CC0 sfx. Settings row: Reduce motion, Sound, Vibration, Larger text, High contrast. The old in-game Larger text switch is migrated once into the shared one.

### Event list (E2)

| Event | Motion (reduce motion = instant) | Sound/haptic |
| --- | --- | --- |
| Board opens | stagger_in cells, 16 ms step / 220 ms | none |
| Cell selected or pair lifted | press 90 ms | tap |
| Pair placed | pop both halves 180 ms | place |
| Illegal second cell | shake 260 ms, text cue kept | error |
| Board solved (transition only) | sweep amber + celebrate ≤ 1100 ms | solve |
| Next board | slide_swap 280 ms | page |
