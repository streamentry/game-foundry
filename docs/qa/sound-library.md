# Sound library (2026-12-03)

All Godot games with a feedback layer (46 titles) now play sounds built from **Kenney's CC0 sound packs** instead of the earlier sine-partial synthesis. The six event files per game (`tap`, `place`, `error`, `chime`, `solve`, `page` in `games/<slug>/assets/sfx/*.wav`) keep their names, format (mono 44.1 kHz 16-bit WAV) and loudness targets, so no game code changed.

## Source and rights

| Pack | Version | Page | Zip SHA-256 (pinned in `sfx.py`) |
|---|---|---|---|
| Interface Sounds | 1.0 | https://kenney.nl/assets/interface-sounds | `f2193d07…c81232` |
| Casino Audio | 1.1 | https://kenney.nl/assets/casino-audio | `f3625076…afa18` |
| UI Audio (UI SFX Set) | — | https://kenney.nl/assets/ui-audio | `946fc23a…1eb6` |

- **Licence:** Creative Commons Zero 1.0 (public domain). Commercial use, modification and redistribution are allowed with no attribution requirement. Each pack's `License.txt` says so; we credit Kenney anyway.
- **In each game:** `assets/sfx/CREDITS.txt` (licence and credit) and `assets/sfx/sources.json` (family and the exact clips behind each event). These travel with the game if it is transferred.
- **Not in git:** the downloaded zips. They are cached in `$GF_SOUND_CACHE` (default `~/.cache/game-foundry/kenney-audio`) and verified against the pinned hashes. A changed upstream zip stops the build until someone reviews and re-pins it.

## How the sounds are made

```bash
python3 tools/store_catalog/sfx.py --fetch   # download and verify the three packs (needs network)
python3 tools/store_catalog/sfx.py           # rebuild every game that has assets/sfx/
python3 tools/store_catalog/sfx.py <slug>    # one game, or opt a new game in
```

Needs `ffmpeg`/`ffprobe`. Each clip is high-passed at 150 Hz and low-passed at 6 kHz (no rumble, nothing shrill for older ears), faded out over 30 ms, mixed to mono and peak-normalized per event: solve −6 dBFS, chime −9, place −11, error −13, tap −20 and page −22. The solve layers a second clip (for example a glass ting or a chip on felt) about 150 ms after the confirmation. Candidate clips were screened by measured length, peak and spectral centroid: no clip under 30 ms, no glitch or scratch sounds, and only warm clips for errors.

| Family | Games | Character |
|---|---|---|
| wood | gardens, groves, camps, walks, Checkers Porch, Tangram Atelier | soft wooden taps and drops |
| glass | night, stars, lanterns, Logic Mystery | glass ticks and tings |
| water | harbors, bays, shores, paths, Mancala Shore | plucks and rollovers |
| studio | word, number and lab titles, Ledger: Math Crossword | clicks, select tones, glass-topped solve |
| cards | Cribbage, Pinochle, Hanafuda | real card place/slide/fan and chips |
| dice | Farkle, Yatzy Veranda | dice landing and shaken in the cup |

Within a family, each game's clip is chosen by a stable hash of its slug, so sibling games do not all sound the same.

## Not covered

- **24 Godot games have no sound layer** (no `feedback.gd`/`assets/sfx/`), such as the mindful-mechanics and narrative prototypes, plus `unfollow` with its own soundscape. They were left unchanged. Adding sound to them means wiring events into each game, not swapping files.
- **Mosselora (Evergrove, Unity)** has its own audio pipeline and is untouched.
- **Not verified:** listening tests on real devices, or with adults 40+. The clip choices come from measurements; nobody has listened to them yet. Hearing them on a phone speaker is the next check.
