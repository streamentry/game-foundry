# Yatzy Veranda — design system

Build with [the new-title brief](../../docs/briefs/new-title-build-brief.md). Store name **Yatzy Veranda**; bundle `com.streamentry.yatzyveranda`.

## Why this game exists
Desk screen 2026-12-03: "yatzy dice game" leaders hold 201,411 and 61,000 ratings, with 23–29% of recent reviews complaining about ads; three entrants since 2025. Hypothesis: a calm, ad-free, readable dice score-card game with both classic rule sets, solo and against a fair neighbour. Contested field; the gap is execution.

## Fantasy & context
Late-afternoon game on a veranda: linen score card, terracotta tiles, sage leaves, wooden dice cup. Warm light theme (distinct from the dark felt of Farkle Table).

## Rules (implement exactly; two scoring styles, chosen at new game, default **Classic**)
Five dice; up to three rolls per turn; between rolls tap dice to hold/release; after any roll the player must score exactly one empty box (a zero is allowed). Game ends when every box is filled.
**Classic scoring (13 boxes):** Ones–Sixes (sum of that face); upper bonus +35 if the upper total ≥ 63; Three of a kind (sum of all dice, needs ≥3 alike); Four of a kind (sum of all dice); Full house 25 (three of one + two of another; five alike also counts); Small straight 30 (any four in a row); Large straight 40 (five in a row); Yatzy 50 (five alike); Chance (sum). **Extra Yatzy:** if the Yatzy box already holds 50, each further five-alike adds +100, and must be scored in the matching upper box if empty; otherwise it may be scored in any lower box at full value (Full house 25, straights 30/40) — the "joker".
**Nordic scoring (15 boxes):** Ones–Sixes; bonus +50 if upper ≥ 63; One pair (sum of the highest pair); Two pairs (sum of two different pairs); Three of a kind (sum of the three); Four of a kind (sum of the four); Small straight 1-2-3-4-5 = 15; Large straight 2-3-4-5-6 = 20; Full house (sum of all five, needs 3+2 of different faces); Chance; Yatzy 50. No extra-Yatzy bonus.
`rules.gd` API (minimum): `boxes(style) -> Array`, `score(style, box, dice, card) -> int` (card needed for the joker), `upper_bonus(style, card)`, `total(style, card)`, `game_over(style, card)`.

## Modes
**Solo** (beat your best), **Against Maren** (a neighbour; alternate turns), **Pass and play** (2 players, names editable). Records: best Solo score per style, games played, wins/losses against Maren.

## Maren (`ai.gd`)
For each of the 32 hold subsets, estimate value by 80 seeded Monte Carlo completions of the remaining rolls, scoring the best open box with a small weight for keeping the upper bonus on track and a penalty for zeroing Yatzy/Large straight early. Chooses the box to score by the same value. Budget ≤ 150 ms per decision; deterministic with a seed.

## First 30 seconds
Opens on a Solo Classic game. Coach: (1) "Tap Roll." (2) "Tap dice to keep them, then roll the rest — up to three rolls." (3) "Tap a box on the card to score this roll." Each box shows the points you would get right now in a pencil-grey preview.

## Core loop & pacing
Roll (cup shake → dice `tumble`) → hold (die lifts with a terracotta ring and "Kept" in its name) → roll again → score a box (preview numbers on every open box; best one gently underlined, never auto-chosen). Undo last scoring (once, before the next roll). Maren's turn plays back at a readable pace with narration ("Maren keeps the three fours.").

## Visual system
| Token | Hex | Use | Contrast |
|---|---|---|---|
| `LINEN` | `#FAF4E8` | page background | INK 13.8:1 |
| `CARD` | `#F3E1C4` | score card rows | INK 11.8:1 |
| `CARD_ALT` | `#E9DCC6` | alternate rows, panels | INK 11.2:1 |
| `INK` | `#2A2522` | text, pips | |
| `TERRACOTTA` | `#B4532A` | accents, held ring, headings on LINEN | 4.6:1 (≥24 px or bold 18.7+) |
| `TERRA_DEEP` | `#A34A24` | primary key fill (white text 5.9:1) | |
| `SAGE` | `#4E6B4A` | scored values, "bonus on track" text | 5.4:1 on LINEN |
| `PENCIL` | `#6B625B` | preview scores, secondary text | 5.4:1 |
Dice: `die_face.gd` ivory with INK pips; held = raised + terracotta ring + "Kept". Previews in PENCIL italic; scored values in INK bold (style difference, not colour only).

**Type:** Fraunces (display: title, totals, "YATZY"; `Look.font` 600–700, opsz high) + Nunito (UI and card rows, 600/500).

**Layout (portrait):** header "Yatzy Veranda" + mode + Menu; players' totals strip; dice tray (5 dice ≥64 px, in a gentle arc on a wooden tray panel); Roll key (shows "Roll 2 of 3"); the score card as two columns (upper / lower) of rows ≥48 px with name, preview, score; upper-bonus progress text "Upper 41 of 63". At 414×896 the dice, Roll key and full card fit without scrolling.

## Motion language
Roll: dice `tumble` with stagger; hold: lift; score: number writes in (`pop`), row `sweep`; upper bonus reached: sage sweep + chime; **signature moment** — Yatzy: the five dice slide into a straight line and a painted sun banner "YATZY · 50" rises (`celebrate` + solve). Game end: card totals count up, summary card ("232 · your best Classic score") with **New game** primary. Reduced motion: instant.

## Accessibility
Dice and boxes are Buttons with full names ("Die 3, five, kept"; "Full house, scores 25 now"). No timers. Scoring a zero asks to confirm with the box name and 0.

## Copy voice
Easy-going: "Maren kept the fives." "Three of a kind for 23?" Not "JACKPOT".

## QA modes
`mid` (second roll, two dice held, previews visible), `win` (finished game summary), `menu`, `yatzy` (signature moment), `nordic` (Nordic card mid-game).

## Icon
Terracotta tile background, three ivory dice in a loose fan (five, five, five) with a sage leaf shadow.

## Not doing
Never use "Yahtzee" (Hasbro trademark) or other app names anywhere; the game is Yatzy. No coins, ads, timers, streaks, wagering language.

## Open validation
Demand present but contested; age fit not validated.
