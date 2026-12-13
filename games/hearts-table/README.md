# Hearts Table

Offline Godot 4.7.2 / GDScript Hearts: you against three computer players. No network, account, ads, payments or gambling.

## House rules
- Four players, each for themselves. 52 cards, 13 each.
- Before each hand, pass three cards: left, right, across, then a hand with no passing, in turn.
- The two of clubs leads the first trick. No heart or queen of spades on the first trick, unless a hand holds nothing else.
- Follow suit if you can; the highest card of the suit led wins. There are no trumps.
- Hearts can't be led until a heart has been played, unless a hand holds only hearts.
- Each heart is 1 point and the queen of spades is 13. Taking all 26 shoots the moon: everyone else takes 26 instead.
- When a hand ends with someone at 100 or more (50 in a short game), the lowest score wins. A tie for lowest plays on.

## Code
- `scripts/rules.gd` holds the pure rules and scoring. `scripts/ai.gd` holds the pure computer passing and play, with a one-line reason for each choice.
- `scripts/main.gd`: state, save and resume, undo, hints and the coach.
- `scripts/hud.gd`: header, score plaques, seat chips, pass arrow, hearts badge and action row.
- `scripts/table.gd`: card layout and trick animations.
- `scripts/sheets.gd`: the "?" help, menu, hand and win sheets.
- `scripts/pips.gd`: the drawn haul of hearts and the queen.
- `scripts/kit/` is the vendored Parlor kit. Fonts: Fraunces + Figtree (OFL).

## Run
```bash
godot --headless --path games/hearts-table --editor --import --quit
bash tools/run_game_tests.sh games/hearts-table
godot --path games/hearts-table
```

## Validation limits
The tests cover:
- the rules;
- 400 seeded computer hands: every pass and play is legal and explained, and the computer takes fewer points than random play;
- a full 50-point game through the real scene;
- passing, save and resume, and undo;
- the help sheet and the text budget;
- contrast, 16 px text and safe area;
- a 3,000-tap sweep.

Real-device QA, age fit with adults 40+, search demand and retention are unverified.
