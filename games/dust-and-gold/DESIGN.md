# Dust & Gold: design

## Positioning

**The player gets** a quiet garden-building puzzle with a clear target for each of sixty gardens. **It is for** adults 40+; the age bands (40–49, 50–64, 65+) are not yet tested, so fit is `not validated`.

The garden ages while you play. The concept is impermanence (anicca): nothing placed stays fresh. The game shows ageing through play and makes no claim about benefit to the player's wellbeing, mood or cognition.

## Three adjectives

- **Patient**: nothing is timed; the garden changes only when you act.
- **Candid**: ageing, dust, the target and the value of a sweep are shown on screen, not behind a penalty screen.
- **Unhurried**: a two-tap Sweep, and no streaks, rewards or counters ticking down.

## Loop

Choose a tile → tap an empty square (one turn; every tile ages one turn) → read the board and the stats → place again, or Sweep (two taps, banks points, clears the garden) → when banked points in this garden reach the target, the garden passes and the next opens; when placements run out, the garden is taken as it stands and banked. Points unlock palettes.

## Palette

Sand is the default. Each garden palette is an original set; hex values are in `scripts/palettes.gd`. UI colours and the contrast pairs checked by `tests/test_contrast.gd` are in `scripts/palette.gd`.

| Role | Sand | Intent |
| --- | --- | --- |
| Paper (UI backdrop) | `#F6F1E4` | Quiet ground for all text |
| Ink (text, outlines) | `#2B2620` | About 14:1 against paper |
| Plot (garden square) | `#E6DAC0` | Soft, so tiles stand out |
| Stone | `#6E6257` | Filled circle |
| Reed | `#4A7040` | Triangle |
| Pool | `#2F5F78` | Ring |
| Dust | `#8A8478` | Fade target only; dust squares also show ink dots and the word "dust" |

Other palettes (Moss, Koi, Moon) keep the same roles and shapes. Tiles never rely on colour alone.

## Type

- Title 34 px, body and buttons 22 px, small notes 18 px at 100% text. Text scales to 125% and 150% through one Theme.
- Buttons at least 56 px tall. Board squares are 48 px or more at 320 px wide.
- Labels and buttons wrap onto lines; single-word buttons never break inside a word.
- One-line header (title and Menu). The board and the controls needed to play fit on the first screen at 100% text on every phone and tablet size; in landscape the board and controls sit side by side. The page scrolls vertically; nothing scrolls sideways.
- A first-run How to play overlay (centred, 90% of the screen, Close button) opens on the first launch; the full text is in the Menu. While it is open, the controls behind it are hidden.
- Status chips above the board: garden, beauty, peak, banked against target, placements left, dust against lock. Each has a small shape glyph and text.

## Signature interaction

Sweep is a plain button of the same weight as the tile picker: no accent colour. It needs a second tap, and its label says what it will do. The status line shows what a sweep would bank right now. Restart lives in the Menu and takes two taps, so a mis-tap does not cost the run. The board never animates a countdown.

## Shape and word cues

- Stone: filled circle. Reed: triangle. Pool: ring.
- New tile (not yet past half its dust age): shape and the word **new** under it.
- Aging tile (past half its dust age): a thin ink halo around the shape, a faded tint, and the word **aging**.
- Dust: a cluster of ink dots on the square and the word **dust**. Dust blocks the square.
- The word under a tile is fitted to the square, so it stays readable at 320 px and 150% text.

## Gardens

Sixty gardens in six stages of ten (`scripts/gardens.gd`):

| Stage | Gardens | Board | Tiles | Dust age (turns) | Placements (share of squares) | Target (share of sweep result) |
| --- | --- | --- | --- | --- | --- | --- |
| 1 | 1–10 | 4 × 4 | 2 | 7 | 2.2 → 2.0 | 0.30 |
| 2 | 11–20 | 4 × 4 | 3 (sometimes 2) | 6–7 | 2.0 → 1.9 | 0.33 |
| 3 | 21–30 | 5 × 5 | 3 (sometimes 2) | 6 | 1.9 → 1.7 | 0.37 |
| 4 | 31–40 | 5 × 5 with 3 holes | 3 (sometimes 2) | 5–6 | 1.7 → 1.6 | 0.38 |
| 5 | 41–50 | 6 × 6 | 3 (sometimes 2) | 5–6 | 1.6 → 1.5 | 0.40 |
| 6 | 51–60 | 6 × 6 with 4 holes | 3 (sometimes 2) | 4–6 | 1.5 → 1.4 | 0.42 |

Each garden's lock is half its playable squares. Targets are fixed in `TARGETS` and were calibrated with scripted players (`tests/sim_policies.gd`); `tests/test_levels.gd` re-checks every garden. These are design numbers from a scripted player, not from people.

## Accessibility notes

- Every action is a single tap, except the Sweep's confirmation. Drags never scroll the page while started on the board.
- Pace (Slow or Normal) only changes how fast the fading looks. It never changes the rules.
- Reduce motion turns off all decorative animation: the fading jumps straight to its state. The board's motion flag follows the setting, and a seeded outcome is identical with it on or off (test_scene).
- Every control is text-labelled; the selected tile is marked `[x]`. The board announces its counts as its accessible name.
- Not yet covered: sound, haptics, a 7:1 high-contrast option, and screen-reader testing with VoiceOver or TalkBack.
