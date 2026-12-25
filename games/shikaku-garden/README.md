# Shikaku Garden — an original rectangle-logic playtest

**Status:** a standalone Godot **4.7.2 stable** prototype, not a launched game. Based on generic Shikaku mathematical rules; one hundred original numbered gardens (4×4 to 7×7) were built and verified to have a single full solution. The store listing promises these 100 and the endless Big gardens below; `tools/tests/test_shikaku_listing.py` holds every language of it to that.

## Play

1. Open `games/shikaku-garden/project.godot` in the standard Godot editor and press **F5**.
2. Drag from one corner of the rectangle to the **opposite corner**; the badge counts its squares. Two taps on the corners do the same. A tap on a finished rectangle lifts it.
3. A rectangle is accepted only if it is inside the board, overlaps no earlier region, contains **exactly one numbered clue**, and its total number of squares equals that number.
4. Fill the entire board. Use **Undo** and **Restart** freely, with no timer. The next garden unlocks when the rules are satisfied.
5. Partial progress and unlocked levels are saved in versioned local `user://` JSON, with invalid saved rectangles discarded safely.

Hosted Web exports support `?level=3` for a reproducible specific garden; the **Copy this challenge** button prepares the level link if running over HTTP(S). A downloaded build or localhost URL is not a public share link.

## Big gardens

An endless second mode (button **Big gardens**): 8 × 8, 8 × 10 and 9 × 12 gardens at three levels.

- **Made on the device** from size, level and number (`scripts/big_factory.gd`), so garden 12 is the same on every phone.
- **Never a guess:** `scripts/big_solver.gd` uses three rules. *Gentle* needs only "one rectangle left"; *Steady* also needs "only this number can reach that square"; *Deep* also needs "every way to lay this number covers these squares". A garden is used only when deduction finishes it and its level's rule is needed, so it has one answer.
- **Play:** drag from corner to corner, tap two corners, or use arrow keys and Enter. A new rectangle replaces those it overlaps; a tap lifts one.
- **Saves:** each size and level keeps its own open garden in `user://big_gardens.json`, apart from the journey.
- Changing the generator changes every garden: raise `RECIPE`, which drops saved rectangles but keeps the numbers.

## Languages

47 in game (46 machine drafts, native review pending). Edit `i18n/ui/<locale>.json`, never `strings.csv`; then:

```bash
python3 tools/i18n_pipeline.py --build shikaku-garden
python3 games/shikaku-garden/tools/make_cjk_fonts.py --sc "NotoSansSC[wght].ttf" --tc "NotoSansTC[wght].ttf"   # after a change in Chinese
godot --headless --path games/shikaku-garden --script res://tests/test_languages.gd
```

A new language also needs a line in `scripts/i18n.gd`. The test takes a share (`-- 0 5` to `-- 4 5`) to run in parallel.

## Verification

```bash
godot --headless --path games/shikaku-garden --editor --import --quit
godot --headless --path games/shikaku-garden --script res://tests/test_rules.gd
godot --headless --path games/shikaku-garden --script res://tests/test_progress.gd
godot --headless --path games/shikaku-garden --script res://tests/test_scene.gd
```

The tests verify **one hundred exact-cover unique solutions**, with no board repeated under rotation or reflection, playable reference rectangles, invalid moves, save/resume and the actual screen. [Shikaku Garden Web Playtest](../../.github/workflows/shikaku-garden-preview.yml) exports the single-threaded WebGL2 build as a downloadable GitHub Actions artifact; it does not publish a website. Extract and serve the artifact using `python3 -m http.server 8000`, then open `http://localhost:8000`.



**New artifacts contain `serve.py`:** Extract the entire ZIP, open a terminal in the same directory as `index.html`, run `python3 serve.py`, and visit `http://127.0.0.1:8000/`. Do not open the HTML file directly with `file://`. If loading fails, run `python3 serve.py --smoke` and follow [the browser NetworkError guide](../../docs/web-networkerror.md). Actions artifacts are downloads, not live websites.

## Limits and evidence

This is a prototype from the GF-018 research backlog, not measured ASO demand or a production selection. Differences from established Shikaku titles remain hypotheses. Phone ergonomics, target-age comprehension, store acquisition, return, willingness to pay and native iOS/Android signing **are unverified**. Compare user behavior against a direct incumbent before building content automation.

See [original design system](DESIGN.md) and [global research gate](../../docs/research/global-45plus-top-three-games-2026-11-21.md).
