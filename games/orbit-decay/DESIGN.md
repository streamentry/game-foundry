# DESIGN: Orbit Decay (GF-107)

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

## 1. Positioning and emotional promise

A calm, precise orbital puzzle for adults aged 40 and older who like planning a few moves ahead (audience hypothesis; age fit not validated). The planet stays still; the rings are the toy. Nothing is timed and nothing hurries the player.

- **Positioning:** familiar swipe-to-merge, with one new idea: the board is a planet with rings that turn at different speeds, and fast collisions leave debris.
- **Three adjectives:** orderly · deliberate · luminous.
- **Signature interaction:** the low ring visibly turns when you press Orbit (a 160 ms ease-out sweep); the drawn board always matches the rules.
- **Claim discipline:** no health, memory or cognition claims.

## 2. Colour tokens

| Token | Hex | Use |
| --- | --- | --- |
| `bg` | `#0B1020` | Page background and the planet's night side |
| `surface` | `#16213A` | Panels, overlay shade base, status text |
| `surface_alt` | `#22305A` | Secondary buttons |
| `ring_low` / `ring_mid` / `ring_high` | `#1B2A4D` / `#22345E` / `#2A3F70` | Ring cell fills |
| `planet` / `planet_edge` | `#2E6F95` / `#7FD8E8` | Planet and its rim |
| `ink` | `#EEF3FF` | Headings, body, labels |
| `ink_muted` | `#B9C6E3` | Secondary stats |
| `accent` | `#7FD8E8` | Kicker, primary button, planet rim |
| `accent_ink` | `#0B1020` | Text on accent |
| `edge` | `#3E5285` | Button hairline |
| `focus` | `#FFD166` | Keyboard focus ring |
| `alert` | `#FF9E8A` | Reserved for warnings |
| Tier fills 1–8 | `#A8C8F0`, `#B6E8DC`, `#F2E2A0`, `#F7B9A2`, `#F4B0D0`, `#C9B0F2`, `#A6DDF7`, `#FFFFFF` | Tile backgrounds; tier shape and number carry the meaning |
| `debris` | `#3A3F55` | Debris cells, drawn with a light X |
| `broom` | `#F6D365` | Laser broom cell, drawn with a bar and dot |

**Contrast (computed WCAG ratios):** ink on bg 17.04:1; ink on surface 14.40:1; muted on surface 9.33:1; accent ink on accent 11.62:1; accent on surface 9.82:1; focus on surface 11.09:1; alert on surface 8.01:1; ink on tier 1 10.99:1; ink on tier 8 18.93:1; ink on broom 13.00:1; light X on debris 9.35:1. All text clears 4.5:1.

## 3. Typography

Godot's built-in font only, with no system-font fallback (no `SystemFont`). Every character the game shows is in that font: `tests/test_glyphs.gd` checks each displayed string with `ThemeDB.fallback_font.has_char`. Arrows are words ("Orbit left", "Thrust out"), and tier shapes are drawn with `_draw()`.

| Role | Size | Weight |
| --- | --- | --- |
| Heading (How to play, Orbit locked) | 24–28 px | Regular, accent or ink |
| Kicker | 16 px | Caps, accent |
| Body, status, labels | 16 px | Regular |
| Button label | 16 px | Regular |
| Tile number on the board | 16 px | Regular |

Nothing is below 16 px (enforced by `test_scene.gd`).

## 4. Spacing and layout

- 414 x 896 portrait. Page gutter 16 px left and right; top 16 px; bottom 16 px.
- Column rhythm 6 px (tightened from 8 px when Suggest and High contrast were added, so the 100% portrait screen still fits without scrolling). Board 360 x 360 px, centred (drawn in a 376-point design space and scaled, so it fits beside a scrollbar at 150% text). Ring bands 48 px thick with 2 px gaps. Low-ring cell centre radius 61 px gives a 48 px tangential arc.
- Buttons at least 52 px tall; the reduce-motion switch row 48 px. Button rows are grids: one row of equal cells at 100% text, fewer columns at 125% and 150%.
- Text size (100%, 125%, 150%) is a button on the main screen and is saved with the other settings. Every font size is the base size times the text size; base sizes are 16 px or larger.
- A `ScrollContainer` wraps the column so short phones (SE class) scroll instead of clipping. No horizontal scroll.
- Safe area: `scripts/safe_area.gd` is vendored unchanged and insets the scroll root on notched devices.

## 5. Components

- **Board cell:** an annular sector. Tier cells show a glyph (circle, triangle, square, diamond, pentagon, hexagon, ring, star) and the tier number. Debris is an X; a broom is a bar with a dot. Tapping any cell shows its name, tier and worth in the status line.
- **Buttons:** Orbit left, Orbit right, Thrust out, Thrust in (two rows), then Undo, Suggest, Restart; then How to play and Text size; then the Reduce motion and High contrast switches. Filled `surface_alt`, 2 px edge, 3 px `focus` ring when focused.
- **Overlays:** How to play (scrollable, full screen, one close button); Orbit locked (final score, best, Start new orbit, Undo).
- **Restart:** a confirmation dialog states the loss.

## 6. States

- **Idle:** the board at rest.
- **Turning:** the ring sweep (see motion).
- **Move refused:** a direction that changes nothing shows a status line; nothing spawns, nothing is saved.
- **Kessler / broom:** the status line names the event in words.
- **Locked:** the board is full, no thrust changes it, and no turn within the remaining fuel opens a merge. The overlay opens; move keys and swipes are ignored.
- **Suggest:** the Suggest button names, in words, the allowed move with the largest merge gain right now (ties in the order Orbit left, Orbit right, Thrust out, Thrust in), or says no move merges. It uses the rules preview only: it never moves, never draws a launch, never saves and never changes undo.
- **First of a tier:** when a move lifts the board's highest tier to a new tier of 3 or more, the status line adds "First <name> this orbit." and that cell gets an accent outline (see motion). Undo, a new orbit or the next move clears it.
- **Save recovered:** if a save file exists but cannot be used, a new orbit starts and the status line says "Your saved orbit could not be read, so a new one has begun." A bad best score or setting alone is repaired quietly.
- **High contrast:** a saved switch. Empty cells turn page-dark, every cell and the planet rim get a light outline, and the Debris and Fuel stats use full ink.
- **Fuel:** "Fuel F/2" sits beside Debris. A turn on a full board costs 1 fuel; a move with a merge gives 1 back, up to 2. With the board full and no fuel, the rotation buttons are disabled and their names say "out of fuel".

## 7. Motion

| Name | Trigger | Duration | Easing | Property |
| --- | --- | --- | --- | --- |
| orbit sweep | Orbit left or right | 160 ms | cubic out | per-ring angle offset, low ring 2 sectors, middle 1, high 0 |
| first-of-tier mark | a new highest tier of 3+ | 600 ms | cubic out | accent outline alpha 1 to 0 (one fade, no flashing); with reduce motion it stays fully drawn until the next move |

No animation for thrust moves or undo; the board redraws at once. Reduce motion sets every animation to instant.

## 8. Reduced motion

The switch is saved with the game (`reduce_motion`). When on, the orbit sweep is skipped entirely.

## 9. Sound, haptics, accessibility, icon, screenshots

- **Sound:** none. **Haptics:** none.
- **Accessibility:** every control is a button with an accessibility name; text is 16 px minimum; colour is never the only signal (tier shape and number; debris X; broom bar); unlimited undo; restart asks first; no timer; four buttons plus swipe plus keyboard arrows and WASD.
- **Icon brief:** deep-space gradient, teal planet with a bright rim, three orbit rings, one circle, triangle and diamond on the rings. Drawn by `tools/make_icon.py` with original geometry; no stock or generated art.
- **Screenshots (to capture on device):** opening board; mid-orbit sweep; a Kessler collision with debris; the locked-orbit overlay.

## 10. Events (local only)

The game sends no game-specific event funnel. These are the player-visible events a future, consented measurement plan would name; today they exist only as status lines and save writes: `orbit_started`, `move_made` (dir, gain, kessler, broom), `move_refused`, `undo`, `suggest_shown` (dir or none), `first_tier` (tier), `orbit_locked` (score), `save_recovered`, `setting_changed` (reduce motion, high contrast, text size).

## 11. QA checklist

1. Every direction moves or is refused with a clear status line.
2. Undo restores the board and the launch sequence exactly.
3. Reduce motion on: no sweep; setting survives relaunch.
4. Tier glyphs and numbers readable on every tier fill; debris and broom distinguishable without colour.
5. Layout holds at 414 x 896 and on a short phone with scrolling.
6. Headless tests pass: `test_rules`, `test_progress`, `test_scene`, `test_touch`, `test_access`, `test_glyphs`, `test_qa_hooks`, `test_safe_area`, `test_sim`, `test_greedy_sim`, `test_suggest`, `test_peak`, `test_recovered`, `test_undo_stress` (1,000 seeded move/undo steps, exact state after each undo; a move during the spin applies at once; the spin ends at rest).
7. Text at 150% scrolls instead of clipping; `qa_capture.gd` reports `issues=0`.
