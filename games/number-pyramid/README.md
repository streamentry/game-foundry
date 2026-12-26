# Number Pyramid

A calm puzzle about sums, for adults 40+ (Godot 4.7.2). Every stone is the sum of the two directly below it; a few numbers are carved, and you find the rest.

- **Journey:** 200 pyramids with four stones along the bottom, in 20 chapters. You fill the bottom row and the stones above add up as you go.
- **Big pyramids:** 60 pyramids, five or six stones wide, where you write on every stone. Three sure steps finish each of them.
- **Quarry map:** each chapter is a pyramid built from the puzzles you have solved.
- **Today's board**, hints with a reason, undo, 37 languages, Larger text, High contrast, Reduce motion.
- Plays offline. No ads, purchases or account. First-party anonymous usage statistics with a switch in the Menu.

Demand, age fit and the translations are **not validated**. See [DESIGN.md](DESIGN.md) and [docs/store/STORE.md](docs/store/STORE.md).

## Test

```bash
tools/run_game_tests.sh games/number-pyramid
```

## Levels and languages

```bash
python3 tools/levelgen/number-pyramid.py                # the 200 journey boards: verify and report
python3 tools/levelgen/number-pyramid-big.py            # the 60 big pyramids: verify and report (about 20 s)
python3 games/number-pyramid/tools/i18n_extract.py      # strings in code against i18n/ui/en.json
python3 games/number-pyramid/tools/i18n_build.py        # check all languages and build i18n/strings.csv
```

After a change to the Chinese text, rebuild its two fonts with `tools/make_cjk_fonts.py`.
