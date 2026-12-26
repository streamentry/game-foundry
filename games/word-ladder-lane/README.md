# Word Ladder Lane

A calm word-ladder game (GF-031, IR-093, Godot 4.7.2). Change one letter of the word you stand on, make another word, climb. **Demand and age fit are not validated.**

**How it plays.** Tap a letter tile, turn the letter wheel, press Climb. Any of 2,459 words is accepted; every route that fits the rungs counts; each ladder has two rungs more than its shortest route. 200 ladders in 20 chapters, a lane map, one shared ladder a day, hints from any position, 37 languages. The word cards of 1.0 are gone (App Store rejection 4.3(a), 2026-12-16; the owner chose "Change the play").

**Start here:** [DESIGN.md](DESIGN.md) for rules, look and screens; [docs/store/en-US.json](docs/store/en-US.json) for the listing; [publishing_status.json](publishing_status.json) for the stores.

```bash
tools/run_game_tests.sh games/word-ladder-lane            # every headless test
python3 games/word-ladder-lane/tools/build_content.py     # word list and ladders from tools/words_*.txt
python3 games/word-ladder-lane/tools/i18n_extract.py      # strings in the scripts against i18n/ui/en.json
python3 games/word-ladder-lane/tools/i18n_build.py        # checks 36 translations, builds i18n/strings.csv
```

After a change to Chinese text run `tools/make_cjk_fonts.py`. Pictures of any screen: `tools/shots.gd`.

**Not verified:** real devices, VoiceOver and TalkBack, players of any age, native review of the translations. What would prove the wheel wrong is in DESIGN.md section 0.
