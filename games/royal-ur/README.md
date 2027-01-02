# Royal Game of Ur: Open Dice

An offline Godot 4.7.2 game: one person against the computer (easy, steady, sharp) or two people on one phone. App dice that can be checked afterwards, or your own four coins. Bundle and package `com.streamentry.royalur`. Design: [DESIGN.md](DESIGN.md). Agreement between engine and screens: [docs/CONTRACT.md](docs/CONTRACT.md).

## Run

```bash
godot --path games/royal-ur                                   # play (375 x 600 base, portrait)
bash tools/run_game_tests.sh games/royal-ur                    # from the repository root; set GODOT
```

On the Windows PC use `.ssd/launch-tools/wintests.sh games/royal-ur`: Godot there keeps `user://` under `APPDATA`.

Captures (windowed, with a throw-away `APPDATA` or `HOME`):

```bash
godot --path games/royal-ur --script res://tools/qa_shot.gd -- out.png mid 667 375
```

States: `launch`, `coach`, `coach2`, `mid`, `capture`, `moment`, `home`, `settings`, `language`, `help`, `record`, `about`, `own`, `trail` (after the computer's move), `end`, `over` (a finished board, its summary closed). Environment: `QLANG=<locale>`, `QLARGE=1`, `QCONTRAST=1`, `QSCROLL=<px>` (scrolls a sheet).

## Check the app dice

When a game starts the app draws one number, `seed`, below 2^53, from the system's random generator, and saves it with its code before the first throw. Nothing else feeds it.

- The code on screen is the first 8 hex characters (lowercase) of SHA-256 of the ASCII text `ur-seed:<seed>`.
- Throw number `i`, counting from 0 over every throw of the game by either side, is the number of 1 bits among the four lowest bits of the first byte of SHA-256 of `ur:<seed>:<i>`.

At the end of a game the number and every throw are listed; the copy button puts the code, the number, the recipe and every throw with its side on the clipboard. "About the dice" keeps the code and number of the previous game, finished or abandoned. In Python:

```python
import hashlib
seed = 1234567890123456                      # the "Dice number" on the end screen
print(hashlib.sha256(f"ur-seed:{seed}".encode()).hexdigest()[:8])   # the code
for i in range(40):                          # as many throws as the list has
    print(i, bin(hashlib.sha256(f"ur:{seed}:{i}".encode()).digest()[0] & 15).count("1"))
```

Throws made with your own coins take a place in the count but do not come from the number; the list marks them with a star. A game where both sides use coins has no number to show.

The computer player is handed only the board and the current throw, never the number or a later throw.

## What is kept

`user://ur.json`: settings, the game in progress, the code and number of the game before, throw counts per side, results per computer player, finished games and the days played (for the store's review request). Nothing leaves the phone except the factory's anonymous usage statistics in release builds, with their own switch in Settings.

## Code

| File | Job |
| --- | --- |
| `scripts/rules.gd`, `dice.gd`, `ai.gd`, `odds.gd`, `hint.gd`, `ledger.gd` | the engine (pure) |
| `scripts/main.gd` | start, settings, language, sheets, back button, review, statistics events |
| `scripts/flow.gd` | the turn: throws, the chosen piece, the computer |
| `scripts/play_screen.gd`, `board.gd`, `dice_view.gd`, `art.gd` | the table and everything drawn |
| `scripts/*_sheet.gd`, `sheet.gd` | Home, Settings, Language, Help, Dice record, About the dice, end of game |
| `scripts/coach.gd`, `words.gd`, `ui.gd`, `palette.gd`, `nudges.gd`, `qa_states.gd` | coach, sentences, control styles, colours, unsent return notes, capture states |

Strings: English is the master, a key is its text; 35 more languages are in `i18n/ui/<locale>.json` (no Vietnamese). After changing strings: `python tools/i18n_extract.py --write`, translate the new keys, `python ../../tools/sync_foundry_telemetry.py royal-ur`, then `python tools/i18n_build.py` (set `PYTHONUTF8=1` on Windows). When Chinese text changes, rebuild the bundled fonts with `python tools/make_cjk_fonts.py --sc <NotoSansSC[wght].ttf> --tc <NotoSansTC[wght].ttf>`.

Arabic, Hebrew, Hindi, Japanese, Korean and Thai are drawn with the device's own fonts. Where a device has none, the game shows English and keeps the saved choice; `tests/test_locales.gd` stands in for such a device and visits every screen in every language it can draw.
