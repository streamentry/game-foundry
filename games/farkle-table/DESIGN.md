# Farkle Table — design system

> **Telemetry:** Configured native releases send minimal first-party usage statistics (such as app opens, sessions and active days) to count monthly active devices (a proxy for MAU). Collection is on by default with a Settings off switch; builds without telemetry configuration, Web exports and forks send nothing. No user content is sent. See [Game Foundry telemetry policy](../../docs/TELEMETRY.md).

> **Emotional promise:** the warm, slightly reckless *one more roll?* of dice night at a friend's kitchen table — honest odds, generous explanations, no casino.

## Why this game exists
Farkle players 40+ already know the game from family tables; store versions skew toward slot-machine chrome, ads between turns, coins and loss-aversion pop-ups. Our concrete improvement: **readable dice, rules that explain every score, an opponent whose temperament is visible, and zero money language**. Hypothesis, not validated demand (see `docs/research/ten-niche-games-10k-mau-2026-12-01.md`).

## Fantasy & context
A bottle-green felt mat on a walnut table under a warm lamp. Ivory dice clatter, you slide the keepers into a wooden tray, and you decide: push or bank. Sessions: 4–12 minutes (quick match to 3,000; full to 10,000). One hand, portrait, thumb-reachable decisions.

## First 30 seconds
1. Launch lands on the table, dice already on the felt, one huge brass **Roll** key at thumb height. Coach: *"Roll the six dice."*
2. After the roll, scoring dice glow softly and show their points. Coach: *"Tap scoring dice to set them aside — ones are 100, fives are 50."*
3. Coach: *"Roll the rest to push your luck, or Bank to keep this turn's points."* First bank lands with a satisfying count-up.

## Core loop & pacing
Roll → choose keepers (live "this selection = 350" readout) → Roll again or **Bank** → opponent turn. The opponent's turn is a short visual sequence, ~0.5 s per step and at most 3 s in total: each roll tumbles, its kept dice lift into the tray, then "Steady Sam banked 500." A **Finish their turn** button skips to the end. Reduce motion makes the whole turn instant. Rules and state apply exactly as they would without the playback; input is never held by it. Hot dice (all six scoring) earns a celebratory "Hot dice — roll all six again". A Farkle is a soft, fair moment: dice dim, and the line names the exact odds so it reads as luck, not a mistake: *"Farkle — 2 dice had a 44.4% chance of no score. This turn's 400 is lost."* (`rules.farkle_text`).

**Ask the table (optional help):** during a live roll an "Ask the table" key shows one line: the highest-scoring dice and whether a steady player would bank or roll, with the exact no-score risk (`rules.advise`, the Steady threshold). It never selects or plays dice, and it resets on every roll.

## Retention (ethical)
Match history ("Last 5 matches"), personal bests (highest single turn, quickest win in turns), solo wins against each opponent in the Menu, a quiet milestone line on the win card at 1, 5, 10, 25 and 50 wins (`rules.milestone`), three opponent temperaments (Careful, Steady, Bold) described in plain words. No streak pressure, no daily bonus, no currency.

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `FELT` | `#1F4A3A` | table surface (full-bleed) + `Look.grain(#000, .07)` | IVORY on FELT 9.6:1 |
| `FELT_DEEP` | `#163829` | panels inset in the felt, opponent area | |
| `WALNUT` | `#5B3B26` | tray/rim frames, 6 px border with 2 px darker inner line | |
| `IVORY` | `#FFF8EA` | dice faces, primary text on felt | |
| `PIP` | `#1E2B26` | pips, text on ivory/brass | 14:1 on ivory |
| `BRASS` | `#D8B26A` | primary key (Roll/Bank), held ring, score accents | PIP on BRASS 8.4:1 |
| `CHALK` | `#E9DFC8` | secondary text on felt | 7.8:1 on FELT |
| `EMBER` | `#E0866A` | Farkle state text/outline on felt (with the word "Farkle", never color alone) | 4.6:1 on FELT |

**Type:** Alegreya (`games/gateless-gate/fonts/Alegreya-Variable.ttf`) weight 700 for scores and the title, 500 for turn narration; Figtree (`games/slowstep/fonts/Figtree-Variable.ttf`) weight 600 for buttons/labels, 500 body. Scores use tabular feel via large Alegreya 44–56 pt.

**Layout (portrait, top→bottom):** title row "Farkle Table" + Menu; **scoreboard** — two brass-edged plaques side by side (You / opponent name + temperament), score 44 pt, a thin progress bar to target, active player plaque raised with a brass edge and "Your turn" text; **keep tray** — walnut-framed strip showing dice set aside this turn + "Turn total 650"; **felt** — 6 `die_face.gd` dice in a 3×2 loose scatter (deterministic small rotations/offsets per slot so it feels thrown, not gridded), each ≥76 px; **selection readout** "Selected: three 4s + a 5 = 450"; **action keys** — Roll (brass, primary) and Bank (ivory), 60 px tall, full width split; narration line. Opponent turns show the same felt (one board, roles swap).

**Iconography:** dice are the only icon system; drawn pips. App icon: two ivory dice (5 and 1) on green felt, one tilted, brass rim light.

## Motion language
| Event | Motion | Sound/haptic |
|---|---|---|
| Roll | each die `tumble()` with 40 ms stagger, small felt "settle" pop | place ×, tap |
| Select keeper | die lifts (held) + slides into tray (tween position) | tap |
| Scoring dice after roll | soft brass `scoring` tint, `pulse` | — |
| Bank | turn total counts up into plaque over 0.6 s, plaque `pop` | chime |
| Farkle | dice desaturate (modulate), `shake` 4 px once, ember text | error |
| Hot dice | all six `sweep` brass | chime |
| Computer turn | each roll `tumble()`s, kept dice fade up toward the tray, the tray total grows; banner line, then the turn passes | tap per roll |
| Win | ceremony: plaque grows, brass + ivory `celebrate`, "Match won · 10,250 to 8,900 · 14 turns" card with **Play again** primary | solve |
Reduced motion: values update instantly, no tumble.

## Audio direction
Dice-table set (CC0 clips from Kenney's sound library (kenney.nl), filtered and levelled by `tools/store_catalog/sfx.py`; exact clips in `assets/sfx/sources.json`): soft, woody, never slot-machine bells. No looping music. Silent switch respected.

## Accessibility
Pips + text names on every die; held state = raised + brass ring + "set aside" in its accessibility name. Score combos explained in words. 60 px primary keys. Bank/Roll never adjacent to a destructive action; New match asks to confirm.

## Copy voice
Friendly table-mate, dry and brief. "Bank 650?" not "BANK NOW!!!". Fix "You's turn" → "Your turn". Opponent: "Steady Sam banked 500."

## QA modes
`mid` (after a roll with dice selected), `cpu` (the computer's turn mid-playback), `win` (a staged finished quick match: 3,050 to 2,000 over 13 turns), `menu`, `farkle` (a farkled roll shown).

## Not doing
No coins, chips, betting, wagers, jackpots, loot, timers, ads, or win-streak pressure. Rules are documented house rules (see README) — keep them.

## Key events (E2, definitions only — no game-specific event-funnel analytics in the build)

First launch (no save) · match start (`restart`) · roll · keep · bank · farkle · hot dice · Ask the table opened · match won/lost. These names define candidate game-specific events that are not sent by the build.

## Open validation
Age fit not validated. Need 10–15 adults 40+ comparing against two leading Farkle apps on readability, pace and opponent fairness perception.
