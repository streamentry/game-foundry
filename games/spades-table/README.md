# Spades Table

Offline Godot 4.7.2 / GDScript partnership spades: you and a computer partner against two computer opponents. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

## House rules
- Four players in two teams (you and Partner against West and East). 52 cards, 13 each. The deal rotates.
- Bid 1–13 tricks or Nil (win none). No blind Nil.
- Follow suit if you can; spades are always trump. You cannot lead spades until one has been played (unless you hold only spades).
- Team contract = the sum of non-Nil bids. Made: +10 per contract trick and +1 per extra trick (a bag). Set: −10 per contract trick.
- Nil: +100 if the bidder wins no tricks, −100 if they win any; a Nil bidder's tricks count as bags for the team.
- Every 10 bags: −100.
- First team to 500 (or 300 in a short game) wins; a tie plays on.

## Code
- `scripts/rules.gd` pure rules and scoring; `scripts/ai.gd` pure computer bidding and play, with a one-line reason for each choice.
- `scripts/main.gd` state, save/resume, undo, hints and coach; `scripts/hud.gd` header, team plaques, seat chips, bid pad and action row; `scripts/table.gd` card layout and trick animations; `scripts/sheets.gd` the "?" help, menu, hand and win sheets; `scripts/pips.gd` bid/trick rings.
- `scripts/last_trick.gd` the last-trick record; `scripts/qa_hooks.gd` QA modes; `scripts/hand_check.gd` save validation; `scripts/i18n.gd` + `scripts/language.gd` languages (`i18n/ui/*.json` → `tools/i18n_build.py` → `i18n/strings.csv`).
- `scripts/kit/` is the vendored Parlor kit. Fonts: Alegreya + Manrope (OFL).

## Run
```bash
godot --headless --path games/spades-table --editor --import --quit
bash tools/run_game_tests.sh games/spades-table
godot --path games/spades-table
```

## Validation limits
The tests check the rules, the last-trick peek, 1,500+ random actions with undo and save/relaunch, 200 hands of hint legality, 74 languages at two phone sizes, 400 seeded AI hands (all plays legal and explained), a full short game through the real scene, save/resume, undo, the help sheet, the text budget, contrast, 16 px text, safe area and a 3,000-tap sweep. Real-device QA, age fit with adults 40+, search demand and retention are unverified.
