# Hanafuda Garden — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

> **Emotional promise:** a calm walk through the twelve months — matching cherry blossom to cherry blossom, and the small thrill of deciding to stop, or say *koi-koi* and go on.

## Why this game exists
Koi-koi is a classic Japanese flower-card game; Western players 40+ find it beautiful but opaque, and existing apps assume you know the months and yaku. Our improvement: **original, readable month cards with the month written on every card, a garden table that shows which months match, and plain-English yaku explanations**. Hypothesis only; practice rules documented in README.

## Fantasy & context
A low lacquered table on a veranda, washi paper, the seasons turning. Original card art — **never copy traditional deck imagery**: each card is a procedurally drawn month emblem (simple shapes) on washi with a month band. Sessions 8–15 minutes (six rounds).

## First 30 seconds
1. Opens with a dealt hand. Matching table cards are subtly marked. Coach: *"Play a card that shares a month with a card on the table to capture it."*
2. After the draw: *"Then a card is drawn from the deck — it captures the same way."*
3. When a yaku forms: *"You made a set! Stop to score it, or say Koi-koi to try for more — but if your opponent scores first, you get nothing."*

## Card art system (original, procedural `_draw`)
Card: washi `#FBF5E9`, 10 px radius, a **month band** (top 26%) in the month color with the month number + name ("4 · Wisteria") in 16 px; emblem area drawn with primitives:
| Month | Band color | Emblem (drawn) |
|---|---|---|
| 1 Pine | `#2F5D3A` | three stacked green triangles + trunk |
| 2 Plum | `#8E3B5B` | five-petal circle cluster |
| 3 Cherry | `#D98AA0` | five-petal flower with notched petals |
| 4 Wisteria | `#6C5B9E` | hanging chain of small ovals |
| 5 Iris | `#3D4FA0` | three upright pointed leaves + blue petal |
| 6 Peony | `#B8344F` | large layered circles |
| 7 Clover | `#9C6B3C` | trefoil ellipses |
| 8 Moon/Grass | `#6E7F4A` | crescent over grass strokes |
| 9 Chrysanthemum | `#C98A1E` | radial petals ring |
| 10 Maple | `#B5452A` | 5-point star leaf |
| 11 Willow | `#3F6E6A` | drooping curved lines |
| 12 Paulownia | `#5C4A7A` | three tall leaf ellipses |
Card category (bright / animal / ribbon / plain) shown as a small pill at the bottom ("Bright", "Ribbon", …) + a shape mark (★ bright, ● animal, ▬ ribbon) — never color alone. Hand cards ≥ 64×92.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `VERANDA` | `#2B2622` | full-bleed dark lacquer wood | |
| `MAT` | `#3E5B4A` | table mat (play area), subtle grain | |
| `WASHI` | `#FBF5E9` | cards, panels | |
| `SUMI` | `#211E1B` | text on washi | 16:1 |
| `GOLD_LEAF` | `#D2AE5C` | selection, primary key, yaku highlight | SUMI on GOLD 8.2:1 |
| `PAPER_TEXT` | `#F2EADB` | text on VERANDA/MAT | 12:1 / 7.4:1 |

**Type:** Fraunces (`games/empty-boat/fonts/Fraunces-Variable.ttf`) at SOFT 100, wght 500–650 — brush-soft serif for title, month names, scores; Manrope (`games/second-arrow/fonts/Manrope-Variable.ttf`) UI.

**Layout:** title + round "Round 2 of 6" + Menu; scores row (You · Garden Keeper) with yaku chips earned; opponent hand (face-down washi backs with a gold circle); **mat** with table cards in a wrapping grid (matching cards for the selected hand card get a gold ring + "matches"); captured piles summary ("Brights 1 · Animals 2 · Ribbons 3 · Plains 5") as compact chips per player; **your hand** row; action key (Play / Capture which? / Stop / Koi-koi); narration.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Select hand card | lift + matching table cards `pulse` gold | tap |
| Capture | both cards glide to your pile (tween) and `pop` the pile chip | place |
| Draw | deck card flips (scale x 1→0→1) then resolves | page |
| Yaku formed | the yaku's cards `sweep` gold; banner "Ribbons · 1 point" | chime |
| Koi-koi | gentle gold ripple across the mat | tap |
| Match end | `celebrate` with petals (pink/gold/washi), summary card, **Play again** | solve |

## Audio
Kalimba set (generated) — airy, water-garden.

## Accessibility
Month number + name on every card; category pill + shape; card names "Cherry, month 3, bright". Large decisions (Stop / Koi-koi) explained in one line each.

## Copy voice
Gracious host. "Koi-koi — the round continues." "You stop with 5 points." No gambling vocabulary; no money; the historical association with betting is not referenced in play.

## Learning aids (2026-12-02)
- **Nearest set** — under your score, one 16 px line names the set you are closest to ("Nearest set: Red poetry, 2 of 3"); hidden until you hold a card that counts. Pure logic in `scripts/guide.gd` (`progress`, `nearest_text`).
- **Sets list** — the Menu lists all seven sets in plain English with points and your live count ("… You have 2 of 3."), "Done." when scored. Words, never colour alone.
- **Suggest** — a quiet key on the hand row (always shown, enabled only on your move) lifts the card a careful player would choose and explains why ("Cherry captures the Cherry bright."). It never plays; a second tap on the card plays it. Uses the same heuristic as the computer (`R.choose_card`).

## Save and records (2026-12-02)
- Save version 1 gains optional keys: `live` (hands, table, deck, both captured piles, previous yaku points, phase `play` or `decision`) and `matches`, `wins`, `best_total`, `best_round`. Old saves load unchanged.
- `live` is written at stable points (fresh deal, start of your move, Stop / Koi-koi choice) and cleared at round end. A mid-turn save (choosing between two matches) keeps the last stable snapshot. On load it must contain every card exactly once with consistent hand sizes, or the game deals fresh.
- Records are counted once, when the sixth round ends. The match summary and Menu show "Gardens won N of M · Best total · Best round"; a single calm line marks the 1st, 5th, 10th, 25th and 50th garden won. No streaks; nothing is lost by a missed day or a loss.

## Event list (E2 — definitions only; no game-specific event-funnel analytics in the build)

`first_launch`, `round_start` (round 1–6), `first_capture`, `decision_shown` (points), `stop` / `koikoi`, `suggest_used`, `round_end` (who scored, points), `match_end` (won/lost/tie, totals), `menu_sets_opened`, `round_resumed`. Any future measurement needs the studio privacy review first.

## QA modes
`mid`, `koikoi` (decision visible), `win`, `menu`.

## Not doing
Copied traditional artwork, stakes, ads, timers.

## Open validation
Learnability for Western 40+ players; whether original emblem art reads as "hanafuda" to Japanese players (localization candidate).
