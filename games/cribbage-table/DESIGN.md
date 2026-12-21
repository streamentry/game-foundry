# Cribbage Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active installs (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

> **Emotional promise:** the cosy rhythm of a cribbage evening — *"fifteen two, fifteen four, and a pair is six"* — with a patient partner who always counts out loud.

## Why this game exists
Cribbage is beloved by older players but notoriously hard to learn and to count. Our improvement: **every point is counted aloud on screen, pegging totals are huge, the board pegs itself visibly, and the computer never rushes you**. Hypothesis only.

## Fantasy & context
A honey-maple cribbage board on a cabin table, two pegs (cobalt and cranberry) racing round 121 holes, cream cards with clear corners. Sessions 10–20 minutes per game; deals are natural stopping points (saved after each).

## First 30 seconds
1. Opens on a dealt hand of six. Coach: *"Choose two cards for the crib — it belongs to the dealer this hand."*
2. Pegging begins with a giant running count "Count 15". Coach: *"Play cards without going past 31. Fifteen or 31 scores two."*
3. At the show, scoring lines appear one by one, each highlighting its cards. Coach: *"Every point is counted for you — watch your peg move."*

## Core loop & pacing
Discard 2 → starter cut (flip) → pegging (you/computer alternate, computer plays after 0.6 s, "Go" explained) → show (non-dealer hand, dealer hand, crib) with stepwise counting (tap "Next count" or auto-advance 1.2 s/line; instant with reduced motion) → pegs advance → next deal. Race to 121.

## Retention (ethical)
- **Table record** (menu): "Your table: 5 matches · 3 won · best hand 16". Matches and wins only: no losses count, percentages or streaks. A match is recorded once, when it ends in play; QA states never record. The win sheet adds "Match N at this table."
- **New best hand:** when your counted hand scores at least 8 and beats your best ever, the line closing your hand adds "New best hand: N." and your score box pulses gold (text only with Reduce motion). Skunk note stays informational.
- **Practice hints** switch (off by default): during the deal the narration names the two cards the computer would discard; on your pegging turn it suggests one card with a plain reason ("Practice: 5 of hearts makes fifteen for 2." / "keeps the count off 5 and 21"). `scripts/advice.gd` is pure and tested: the card is always legal and, when anything scores, scores the most.
- **Resume:** the hand in progress (discard or pegging) is saved after every action, including the fresh deal, and restored on relaunch after strict validation (52 distinct cards, kept/hand/played consistency, count = sum of played run). Any doubt deals fresh. Relaunching cannot redeal. A relaunch during the show starts the next deal (points were already awarded).

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `TABLE` | `#3B2A20` | full-bleed dark wood + grain | |
| `MAPLE` | `#E5BE86` | the peg board strip (rounded, 2-row hole track drawn as dots) | |
| `MAPLE_DEEP` | `#B98B52` | holes, board edge | |
| `CREAM` | `#FFFBF2` | cards, panels | |
| `INK` | `#2A1E17` | text on cream/maple | 15:1 on CREAM, 9.1:1 on MAPLE |
| `COBALT` | `#2D5DA8` | your peg + your labels (+ the word "You") | 6.3:1 on CREAM |
| `CRANBERRY` | `#A12F3F` | computer peg + labels (+ name) | 6.9:1 on CREAM |
| `GOLD` | `#E8B04A` | selection lift ring, counting highlight | |
| `ON_TABLE` | `#F3E6D3` | text directly on TABLE | 11:1 |

**Type:** Lora (`games/note-and-dissolve/fonts/Lora-Variable.ttf`) 700 for scores/title/count; Nunito (`games/pneuma/fonts/Nunito-Variable.ttf`) 600/700 UI.

**Layout:** title row + Menu; **peg board** — a horizontal maple strip with two tracks of holes (render 121 as 4 visible segments of 30 + home, drawn in `_draw`), pegs as colored circles with white outline, current scores 40 pt beside each track; **opponent hand** (face-down `card_face`, fanned, small); **play area** — running count "Count 21" in a large maple disc, played cards overlapping left→right; crib pile and starter card; **your hand** — 4–6 `card_face` cards, 70×100 min, fanned with slight rotation; selected = lifted; **action key** (Discard to crib / Play / Go / Next count) brass-gold, 58 px; narration line.

**Cards:** `card_face.gd` with `four_color` from the settings sheet ("Four-colour suits" switch, default off), CREAM paper, INK, red `#B3261E`.

**Iconography:** pegs, board holes, cards. App icon: maple board corner with cobalt + cranberry pegs and a fanned 5♥.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Select card | lift (10 px) + gold ring | tap |
| Play card | card flies from hand to play area (position tween 220 ms) then `pop` | place |
| Points scored | peg hops hole-to-hole along the track (50 ms/hole, max 1 s) + "+2 fifteen" chip | chime |
| Go / 31 reset | count disc flips back to 0 (scale y) | page |
| Show counting | each scoring combo highlights its cards (gold ring) as its line types in | tap per line |
| Win | winning peg reaches 121 → board `sweep`, `celebrate` cobalt/gold/cream, summary "You won 121–97 · best hand 16", **New game** | solve |

## Audio direction
Marimba-on-wood (generated). Gentle peg "tok".

## Accessibility
Rank + suit as text and shape; peg colors always paired with names; count disc 40 pt; scores spoken in accessibility names ("Fifteen two, fifteen four, pair for six"). No time limit on your plays.

## Copy voice
Patient club regular. "Fifteen for two." "Go — the computer can't play under 31, you get one." Never "Oops".

## Events (E2)
`deal` · `discard` (2 cards to crib, starter cut, his heels) · `peg_play` (you/computer, points, Go, 31, last card) · `count_line` (stage, owner, label, points) · `new_best_hand` · `match_end` (recorded once) · `resume` · `practice_hint_shown`. Names for the design record only; the build sends no game-specific event funnel.

## QA modes
`mid` (pegging in progress), `show` (counting a hand), `win`, `menu`.

## Not doing
No wagering, ads, timers or online play. Rules unchanged (see README).

## Open validation
Counting comprehension and pace with adults 40+ untested; computer discard quality reviewed by experienced players pending.
