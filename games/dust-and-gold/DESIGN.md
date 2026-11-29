# Dust & Gold: design

## Positioning

A quiet garden-building puzzle where the garden ages while you play. The concept is impermanence (anicca): nothing placed stays fresh. The game shows ageing through play and makes no claim about benefit to the player's wellbeing, mood or cognition.

## Three adjectives

- **Patient**: nothing is timed; the garden changes only when you act.
- **Candid**: dust and locks are visible, not hidden behind a penalty screen.
- **Unhurried**: a single two-tap sweep, and no streaks, rewards or counters ticking down.

## Palette

Sand is the default. Each palette is an original set; hex values are in `scripts/palettes.gd`.

| Role | Sand | Intent |
| --- | --- | --- |
| Paper (UI backdrop) | `#F6F1E4` | Quiet ground for all text |
| Ink (text, outlines) | `#2B2620` | About 14:1 against paper |
| Plot (garden square) | `#E6DAC0` | Soft, so tiles stand out |
| Stone | `#6E6257` | Filled circle; dark enough for non-text contrast |
| Reed | `#4A7040` | Triangle; darker green for contrast on plot |
| Pool | `#2F5F78` | Ring; cool contrast to the warm plot |
| Dust | `#8A8478` | Fade target only; dust squares show ink dots |

Other palettes (Moss, Koi, Moon) keep the same roles and shapes. Tiles never rely on colour alone.

## Type

- Title 34 px, body and buttons 22 px, all labels at least 22 px.
- Buttons at least 56 px tall (minimum 48 px). Board squares about 57 px.
- Wrapped text on a 16 px gutter; the layout scrolls rather than clipping on small phones.

## Signature interaction

The Sweep. It requires a second tap, and its label says what it will do. The garden clears in one step, with the banked points shown in plain words. The board itself never animates a countdown.

## Shape cues

- Stone: filled circle. Reed: triangle. Pool: ring.
- Ageing: a thin ink halo around a tile once it passes its prime.
- Dust: a small cluster of ink dots on an empty-looking square.

## Accessibility notes

- No timers, no fast gestures; placement is a single tap.
- Pace (Slow or Normal) only changes how fast the fading looks.
- Every control is text-labelled; selected tile type is marked `[x]`.
- Not yet covered: screen-reader labels for squares, keyboard or switch control, reduced-motion options beyond Pace.
