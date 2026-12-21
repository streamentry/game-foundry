# Stickwright — the square workshop

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

Positioning: one tactile, thoughtful geometry move, not another arithmetic app. Adults 40+ are the test audience, not a proven segment. Emotional promise: precision, warmth, discovery. Signature moment: one selected wooden stick becomes an exact solution and the board changes tone with an explicit success sentence.

Palette: paper #F5F0E1, ink #233F40, wood #985125, highlight #C58A48, empty guide #77776F. Calculated contrast on paper: ink 9.93:1; wood 5.21:1; darkened empty guide above 3:1. Real device review still required. Empty guides are supplemented with dotted patterns, and selection is outlined; color is never the sole state signal. Type: engine default font for prototype; target OFL humanist sans + restrained slab-serif heading after real layout review. Sizes 16/18/20/29 logical px; larger text 22/24/34. 48px logical edge buttons, 50px other controls, 14px margins, 10px spacing. Board 350px square in a scrolling portrait layout. No drag required, no timer, no forced streak, free hint, reset and unrestricted practice. No audio/haptic/motion beyond board feedback in this slice; future subtle wood click, 150ms move, optional haptics and reduced motion. Icon: original geometric SVG placeholder, not production art.

Screenshot story (real build only): target prompt; tap source and dotted destination; exact square-count success; daily/practice; share unsolved challenge. Physical-device safe-area, screen-reader accessibility, actual touch precision and compact/large-text layout remain unverified. Do not use marketing claims of cognitive benefit. 

## Run 20261209-2031 additions (see docs/improvements/ideas-20261209-2031.md)

States (shape first, colour second): lifted stick = thick ink underlay + ink knob; empty edge = dashed guide + dot; tried-and-wrong destination for the lifted stick = ink × (two 3 px strokes); hint destination = solid ink ring r20 + dashed ring r27; complete square = inset ink outline (alpha 0.55, 3 px, inset 8 + 7×side px so nested sizes never touch); shelf tile solved = filled ink with paper numerals (9.9:1), unsolved = paper fill with 1 px ink outline, current = 4 px wood outline.

Help: hint is two separate presses — 1 lifts the stick to move, 2 rings where it goes ("Show where it goes", then "Show the hint again"). Never scored or punished. "Show squares" (session only) outlines every complete square while playing; a solve always lights them.

Motion (vendored Parlor `motion.gd`, timings unchanged): wrong move → `shake(board)` 260 ms; solve → `celebrate` ≤1100 ms + squares light one by one, 90 ms each; Reduce motion → all instant, no confetti. Sound/haptics from vendored `feedback.gd` (CC0 Kenney clips in `assets/sfx/`): tap, error, solve, place (hint), page (next/daily/shelf).

Settings ("Workshop settings", below the shelf): Reduce motion (saved in `stickwright_v1.cfg`, key `reduced_motion`), Sound, Vibration, Larger text, High contrast (shared kit, `user://feedback.json` / `user://display.json`). Old saves load unchanged; an old `large = true` is carried into the shared Larger text once. Content sits inside the device safe area (`SafeArea.attach(scroll)`).

Journey: "Workshop shelf: N of 24 squared" + today's daily state, and 24 numbered 48 px tiles that open any practice board.

Key events (E2, defined only — no game-specific event-funnel analytics is collected): first launch (no save file), level start (`load_round`), level solve (`completed[key]` set), level quit (next/shelf/daily before solve), hint (step 1 / step 2), daily play (`toggle_daily` on).
