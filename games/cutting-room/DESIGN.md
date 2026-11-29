# DESIGN.md: Cutting Room

## Positioning

A quiet, tactile puzzle about cutting story beats into a film. Players merge beats only when a recipe makes a scene. The end-of-run "wrap" turns the leftover board into a poster.

## Three adjectives

Deliberate. Projected. Tidy.

## Type scale

| Role | Size | Weight |
| --- | --- | --- |
| Kicker (caps) | 16 px | default |
| Title | 28 px | default |
| Poster title / stars | 28 px / 24 px | default |
| Stats, section headings | 18-20 px | default |
| Body, labels, tiles | 16 px (minimum) | default |
| Buttons | 17 px | default |

No text is smaller than 16 px (checked in `tests/test_scene.gd`).

## Colors (hex)

| Token | Hex | Use |
| --- | --- | --- |
| Booth | #1B1A1F | page background, dark ink |
| Surface | #2A2830 | board tray, panels |
| Surface raised | #3A3742 | buttons, cell edges |
| Surface low | #24222A | empty cells |
| Ink | #F3EBDD | primary text (film-stock cream) |
| Muted | #C9BFAE | secondary text |
| Amber | #F2B233 | accent, primary button, Tier 5 |
| Focus | #FFD35C | keyboard focus ring |
| Tier 1 | #E9DFC9 | base beats |
| Montage | #B9C7D3 | Montage (tier 1 value, steel fill and a broken-bar glyph) |
| Tier 2 | #D9C27A | Plot Twist and friends |
| Tier 3 | #E08A4B | Mind-Bender and friends |
| Tier 4 | #7FB7C9 | Cult Classic, Blockbuster |
| Tier 5 | #F2B233 | Masterpiece |

## Contrast (WCAG ratio)

| Pair | Ratio | Needs |
| --- | --- | --- |
| Ink on surface | 12.3 | 4.5 |
| Ink on raised button | 9.8 | 4.5 |
| Booth on amber | 9.2 | 4.5 |
| Muted on surface | 8.0 | 4.5 |
| Muted on empty cell | 8.6 | 4.5 |
| Amber on booth | 9.2 | 4.5 |
| Booth on Tier 1 / 2 / 3 / 4 / 5 | 13.1 / 9.8 / 6.5 / 7.8 / 9.2 | 4.5 |
| Booth on Montage | 10.0 | 4.5 |

## Spacing

Page gutter 12 px, page top 16 px, section gap 12 px. Board cells 96 px minimum height, 4 px gaps. Arrow buttons 96 x 56 px. Button minimum height 56 px (48 px required).

## Motion

A changed cell fades in from 35% opacity over 0.18 s. Reduce motion turns this off. No timers, no idle animation.

## Sound and haptics

None.

## Puzzle feedback

Every swipe that moves something gets a status line: "Cut! +N points" for a recipe merge, "Montage! Two identical beats cut together. +N points" for a Montage, "Cut to black! Two Montages leave the board. +N points" for a cut, "Beats slid and bumped. No recipe matched." for a plain slide, "Nothing moves" for a no-op. A cut takes precedence over a Montage, and both over a recipe merge, when one swipe does several. Tiles show name, a shape glyph and the tier, so no meaning depends on colour alone.

## Icon brief

A charcoal booth background with a vertical film strip, sprocket holes and four stacked frames in film-stock tones, cut by an amber splice line. No text, no characters, no real film or studio marks. Drawn by `tools/make_icon.py`.

## Screenshots

Not captured. Visual QA on real phones is still required (portrait 414 x 896 baseline).

## Accessibility

- Text at least 16 px; contrast at least 4.5:1 for all text.
- Name + glyph + tier on every tile; no colour-only cues.
- Swipe, arrow buttons and keyboard all work; Undo is unlimited.
- Restart asks for confirmation.
- Reduce-motion toggle.
- No timers, accounts, ads or network.
- Long names wrap; mid-word wrap at 16 px is a known layout risk.
