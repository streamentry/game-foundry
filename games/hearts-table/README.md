# Hearts Table

Offline Godot 4.7.2 / GDScript Hearts: you against three computer players. No account, ads, payments or gambling; first-party usage telemetry only (app opens, sessions, active days; switch in Settings).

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

## Languages
- Every player-visible string is in `i18n/ui/en.json` (the English master, keyed by its English text; no context keys are needed yet). `scripts/i18n.gd` looks strings up with `I18n.t()`.
- `python3 tools/i18n_build.py --scan` checks that every `I18n.t("...")` literal has a key; `python3 tools/i18n_build.py` validates each `i18n/ui/<locale>.json` and rebuilds `i18n/strings.csv` and the `locale/translations` list in `project.godot`. Then run `--import` in Godot.
- Menu → Language lists "Device language" and each shipped language in its own name (only languages with a shipped table are offered). Picking one rebuilds the screen in place and keeps the hand.
- Chinese uses bundled Noto Sans SC/TC subsets (`tools/make_cjk_fonts.py`, SIL OFL, `fonts/OFL-NotoSansCJK.txt`).
- Only English ships at present. Translations are machine drafts marked native review pending until signed off.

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
- a 3,000-tap sweep;
- undo stress (1,534 random actions, 348 undos, 181 save/reloads) and a hint audit (27,757 positions, every hint legal, every "Why?" 16 words or fewer);
- the moon watch rule and a 400-hand simulation of how often it shows;
- every language on six screens at 375×667 and 414×896 (`tests/test_locales.gd`).

Real-device QA, age fit with adults 40+, search demand and retention are unverified.
