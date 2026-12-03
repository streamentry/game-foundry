# Tangram Atelier — design system

Build with [the new-title brief](../../docs/briefs/new-title-build-brief.md). Store name **Tangram Atelier**; bundle `com.streamentry.tangramatelier`.

## Why this game exists
Desk screen 2026-12-03: U.S. "tangram" results are led by an app last updated December 2023 (44,899 ratings); no entrant since 2025 in the top results. Hypothesis: a calm, large-piece, forgiving tangram with a hand-made paper look. Small field; demand unproven.

## Fantasy & context
A paper-cutting atelier at night: indigo desk, cream silhouette cards, seven washi-paper pieces. Quiet, crafted, adult.

## Rules and geometry (implement exactly)
- Units: the seven pieces together form a 4×4 square (area 16). Canonical vertices (x right, y down):
  `LT` large triangle ×2: (0,0) (4,0) (2,2) · `MT` medium triangle: (0,0) (2,0) (0,2) · `ST` small triangle ×2: (0,0) (2,0) (1,1) · `SQ` square: (1,0) (2,1) (1,2) (0,1) · `PG` parallelogram: (0,0) (2,0) (3,1) (1,1).
- A **placement** is `{type, rot: 0..7 (×45° clockwise about the piece centroid), flip: bool (PG only matters; mirror in x before rotating), x, y}` (translation of the centroid). `rules.gd` provides `vertices(placement) -> PackedVector2Array`.
- A **figure** is `{id, name, chapter, pieces: [7 placements]}` — the hidden intended arrangement. Its silhouette is the union of those pieces.
- **Validity of a figure** (tested for every authored figure): exactly the seven pieces (2 LT, 1 MT, 2 ST, 1 SQ, 1 PG); no two pieces overlap (sample a 0.05-unit grid at cell centres: no sample inside two pieces); covered sample area = 16 ± 0.2; the union is one connected shape (4-neighbour flood fill on the samples, treating pieces that share an edge or a stretch of edge as connected — sample at 0.05 with a 0.03 dilation).
- **Snapping:** when the player drops a piece, find an unfilled slot of the same type (both LT slots and both ST slots are interchangeable) whose vertex set matches the piece's vertex set as an unordered set within 0.45 units after considering the piece's rotational symmetry (SQ repeats every 90°, PG every 180° and needs the right flip, triangles never). On a match the piece snaps exactly into the slot and locks. Win when all seven slots are filled.
- `rules.gd` API (minimum): `PIECES`, `vertices(p)`, `same_shape(a, b, tol) -> bool`, `snap_slot(figure, filled:Array, piece) -> int` (−1 none), `validate(figure) -> Array` (list of problems, empty if valid), `figures() -> Array`.

## Figures (content you author in `scripts/figures.gd`)
**36** figures in three chapters of 12: **Shapes** (square, rectangle, big triangle, arrow, diamond, trapezoid, parallelogram, tee, hexagon, right triangle, chevron, long parallelogram), **Things** (house, sailboat, rocket, teapot, hat, steamship, lamp, boot, teacup, bridge, key, bell), **Creatures** (fish, cat, bird, rabbit, turtle, duck, butterfly, whale, fox, cat face, angelfish, lounging cat). Each figure is a hand-drawn silhouette in `art/figures_src.py`; `art/figure_tool.py` finds the seven-piece arrangement by exact cover, draws a contact sheet, and writes `scripts/figures.gd` (never hand-edit it). Every figure passes `validate`. A figure that does not read as its name in the `gallery` capture, or that duplicates another silhouette, is replaced.

## First 30 seconds
Opens on figure 1 (the square). Coach: (1) "Drag a piece onto the shape." (2) "Tap a piece to turn it." (3) "When a piece fits, it settles in place." Pieces start in a tray below the silhouette, all un-rotated.

## Core loop & pacing
Drag a piece from the tray onto the silhouette (pieces displayed at the figure's scale; minimum drawn short side 32 px; a touch area of ≥48 px around small pieces); tap a piece to rotate 45°; **Flip** key appears when the parallelogram is selected. A dropped piece that does not snap stays where dropped (above the silhouette) and can be moved again; it never blocks. **Hint** outlines one empty slot with a dashed line (the figure records "with help"); **Reset pieces**. Next/previous figure; chapter list with completion ticks.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `INDIGO` | `#23264A` | page background + `Look.grain(#000, .07)` | CREAM 12.5:1 |
| `INDIGO_LIFT` | `#3A3E6E` | panels, tray | CREAM 8.7:1 |
| `CREAM` | `#F3EEE2` | silhouette card, primary text | |
| `NIGHT` | `#11132B` | silhouette ink on cream card | 15.7:1 |
| `HAZE` | `#C8CBE6` | secondary text | 9.1:1 |
| `GOLD` | `#E9B949` | primary keys (INDIGO text 7.9:1), selection outline | 7.9:1 |
Pieces: seven muted washi tones (e.g. persimmon, moss, teal, plum, ochre, slate, rose) with a fine paper-fibre texture (drawn noise) and a 1.5 px darker edge; each piece also differs by its shape, so colour never carries meaning. Selected piece: gold outline + slight lift.

**Type:** Source Serif 4 (display: figure names, chapter titles; `Look.font` 600, opsz high) + Manrope (UI 600/500).

**Layout (portrait):** header "Tangram Atelier" + chapter / figure "Sailboat · 14 of 36" + Menu; the cream silhouette card (≈ 60% of width-height); the tray (pieces scattered at fixed spots, never overlapping); action row: Hint · Flip (only when PG selected) · Reset; prev/next figure keys.

## Motion language
Drag: piece lifts with shadow; rotate: 45° turn tween (100 ms); snap: piece eases into place + `pop` + soft paper sound; illegal does not exist (no errors). **Signature moment** — when all seven settle, the internal seams fade out and the figure becomes one solid ink silhouette, then the figure's name is written beneath in Source Serif (`celebrate` + solve), summary card "Sailboat · made without help" with **Next figure** primary. Reduced motion: instant.

## Accessibility
Snap tolerance is generous (0.45 units) and no precision drag is ever required to *rotate* (tap). Pieces have names ("Large triangle, turned 90°"). No timer. Hint never solves the whole figure.

## Copy voice
Calm studio voice: "The sailboat is finished." "Try turning the square."

## QA modes
`mid` (figure 14 with four pieces snapped), `win` (finished figure, seams faded, summary card), `menu`, `gallery` (a scrollable grid of every figure's silhouette with its name, for review), `chapter` (chapter list).

## Icon
Indigo field, a cream card with an ink cat-like silhouette made of the seven pieces, one washi-coloured small triangle lifting off.

## Not doing
No timers, scoring by speed, ads, coins, streaks. Do not copy any app's figure set, names or art; author your own arrangements.

## Open validation
Demand unproven (small, stale field). Age fit not validated. Figure recognizability needs the lead's review of the gallery capture.
