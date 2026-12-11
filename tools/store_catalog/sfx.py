"""Build each game's sound set from Kenney's CC0 sound library (deterministic).

Every game with a feedback layer gets six short WAV files in games/<slug>/assets/sfx/:
  tap    soft tick when a cell or button is pressed
  place  a mark, piece, card or die is set down
  error  a gentle low cue for a broken rule (never harsh)
  chime  a row, region, word or meld completes
  solve  the board or hand is won: a confirmation with a soft second layer
  page   moving to another level, hand or round

Source: three packs by Kenney (kenney.nl), all Creative Commons Zero (public
domain, no attribution required; we credit anyway). The zips are pinned by
SHA-256 below and cached outside git; only the processed WAVs are committed.
See docs/qa/sound-library.md for the full record.

Each clip is filtered to the mid range (high-pass 150 Hz, low-pass 6 kHz, where
older ears hear best and nothing is shrill), given a short fade-out, mixed to
mono 44.1 kHz 16-bit and peak-normalized per event: the solve is the loudest
moment, the tap and page the quietest. Games keep a family that fits their
theme (wood, glass, water, studio, cards, dice), and the clip within each
family is picked by a stable hash of the slug so sibling games differ.

Needs ffmpeg on PATH.

Usage:
  python3 tools/store_catalog/sfx.py --fetch          download/verify the packs
  python3 tools/store_catalog/sfx.py [slug ...]       rebuild sounds (default:
                                                       every game that already
                                                       has assets/sfx/)
Cache: $GF_SOUND_CACHE, default ~/.cache/game-foundry/kenney-audio.
"""
from __future__ import annotations

import array
import hashlib
import json
import os
import shutil
import subprocess
import sys
import urllib.request
import wave
import zipfile
import zlib
from pathlib import Path

from catalog import ROOT, select

SR = 44100
CACHE = Path(os.environ.get("GF_SOUND_CACHE", Path.home() / ".cache/game-foundry/kenney-audio"))
UA = {"User-Agent": "Mozilla/5.0 (game-foundry sound fetch)"}

# pack -> (kenney.nl page slug, pinned SHA-256 of the downloaded zip)
PACKS: dict[str, tuple[str, str]] = {
    "interface": ("interface-sounds", "f2193d072726d6758a5f7871b2dcc54dcce0d5c35c6f0a62f92549b327c81232"),
    "casino": ("casino-audio", "f36250766ac5bc378c13708ddf12a23a8e54a3251f8d482c7536e51b5dbafa18"),
    "ui": ("ui-audio", "946fc23a63d535d693eb31b2eabb80c8c28d6351e2186b344ceb71b2cb1d5eb6"),
}

# Peak level per sound in dBFS: the solve is the loudest moment, the tick the quietest.
PEAK_DB = {"tap": -20.0, "place": -11.0, "error": -13.0, "chime": -9.0, "solve": -6.0, "page": -22.0}
KINDS = list(PEAK_DB)

# A clip is "pack/file"; a solve is (main clip, second layer, layer delay in seconds).
# Candidates were screened by length, peak and spectral centroid (warm, mid-range
# clips only; nothing under 30 ms, nothing glitchy or bright).
FAMILIES: dict[str, dict[str, list]] = {
    "wood": {
        "tap": ["interface/back_002", "interface/back_004", "ui/rollover5"],
        "place": ["interface/drop_002", "interface/drop_003", "interface/drop_004"],
        "error": ["interface/error_006", "interface/error_008"],
        "chime": ["interface/maximize_009", "interface/confirmation_001"],
        "solve": [("interface/confirmation_004", "interface/drop_004", 0.16)],
        "page": ["interface/scroll_002", "interface/switch_007"],
    },
    "glass": {
        "tap": ["interface/tick_004", "interface/select_001"],
        "place": ["interface/glass_002", "interface/glass_003", "interface/glass_005", "interface/glass_006"],
        "error": ["interface/error_005", "interface/error_008"],
        "chime": ["interface/glass_001", "interface/maximize_007"],
        "solve": [("interface/confirmation_002", "interface/glass_001", 0.18)],
        "page": ["interface/scroll_005", "interface/scroll_003"],
    },
    "water": {
        "tap": ["ui/rollover4", "ui/rollover5"],
        "place": ["interface/pluck_001", "interface/pluck_002"],
        "error": ["interface/error_005", "interface/error_006"],
        "chime": ["interface/question_001", "interface/question_003"],
        "solve": [("interface/confirmation_004", "interface/pluck_002", 0.18)],
        "page": ["interface/scroll_003", "interface/switch_006"],
    },
    "studio": {
        "tap": ["interface/select_002", "interface/click_001", "ui/click2"],
        "place": ["interface/select_004", "interface/select_005", "interface/toggle_001"],
        "error": ["interface/error_008", "interface/error_006"],
        "chime": ["interface/maximize_002", "interface/confirmation_003"],
        "solve": [("interface/confirmation_002", "interface/glass_005", 0.16)],
        "page": ["interface/switch_005", "interface/scroll_002"],
    },
    "cards": {
        "tap": ["ui/click2", "interface/select_002"],
        "place": ["casino/card-place-1", "casino/card-slide-1", "casino/card-slide-3"],
        "error": ["interface/error_006"],
        "chime": ["interface/confirmation_001", "casino/chip-lay-3"],
        "solve": [("interface/confirmation_004", "casino/chip-lay-3", 0.14)],
        "page": ["casino/card-fan-1", "casino/card-slide-8"],
    },
    "dice": {
        "tap": ["interface/select_002"],
        "place": ["casino/die-throw-1", "casino/die-throw-2", "casino/die-throw-4"],
        "error": ["interface/error_006"],
        "chime": ["casino/chip-lay-3"],
        "solve": [("interface/confirmation_004", "casino/dice-throw-3", 0.12)],
        "page": ["casino/dice-shake-2"],
    },
}

THEME: dict[str, str] = {
    # evergreen ten (2026-12-01)
    "daily-fill-in": "studio", "codeword-press": "studio", "acrostic-notes": "studio",
    "farkle-table": "dice", "cribbage-table": "cards", "pinochle-parlor": "cards",
    "hanafuda-garden": "cards", "daily-logic-mystery": "glass",
    "hitori-grove": "wood", "renzoku-meadow": "wood", "shikaku-garden": "wood",
    "pipe-garden": "wood", "vowel-garden": "wood", "quiet-camp": "wood",
    "cage-hearth": "wood", "odd-bloom": "wood", "hidato-walk": "wood", "one-path": "wood",
    "twin-frames": "glass",
    "akari-evening": "glass", "star-atlas": "glass", "loop-lantern": "glass", "kuromasu-windows": "glass",
    "thermometer-studio": "glass", "good-eye": "glass", "quiet-shot": "glass",
    "battleship-harbor": "water", "bridge-isles": "water", "nurikabe-bay": "water",
    "ripple-rooms": "water", "word-search-shores": "water", "futoshiki-terrace": "water",
    "numberlink-paths": "water",
    "kakuro-compass": "studio", "takuzu-lab": "studio", "word-square-studio": "studio",
    "word-ladder-lane": "studio", "nonogram-canvas": "studio", "number-pyramid": "studio",
    "kropki-pairs": "studio", "skyline-steps": "studio", "sliding-tiles": "studio",
    # five U.S. desk-screen titles (2026-12-03)
    "checkers-porch": "wood", "tangram-atelier": "wood", "mancala-shore": "water",
    "yatzy-veranda": "dice", "ledger-math": "studio",
    # mindful-mechanics titles
    "stillness-detective": "glass",
}

CREDITS = """Sounds in this folder are built by tools/store_catalog/sfx.py from Kenney's
sound packs (Interface Sounds, Casino Audio, UI Audio) by Kenney Vleugels,
https://kenney.nl, licensed Creative Commons Zero (CC0 1.0, public domain):
https://creativecommons.org/publicdomain/zero/1.0/
Attribution is not required; it is given as thanks. Clips used: see sources.json.
"""


def fetch() -> None:
    """Download each pack once (Kenney serves a short-lived signed link), verify, unzip."""
    CACHE.mkdir(parents=True, exist_ok=True)
    for pack, (page, sha) in PACKS.items():
        zpath = CACHE / f"{page}.zip"
        if not zpath.exists() or hashlib.sha256(zpath.read_bytes()).hexdigest() != sha:
            ident = f"assets/{page}".encode().hex()
            req = urllib.request.Request(f"https://kenney.nl/download-link/{ident}", headers=UA)
            with urllib.request.urlopen(req, timeout=30) as r:
                url = json.load(r).get("url")
            if not url:
                raise SystemExit(f"kenney.nl gave no download link for {page}")
            with urllib.request.urlopen(urllib.request.Request(url, headers=UA), timeout=120) as r:
                zpath.write_bytes(r.read())
        got = hashlib.sha256(zpath.read_bytes()).hexdigest()
        if got != sha:
            raise SystemExit(f"{page}.zip hash {got} does not match the pinned {sha}; review the new pack before re-pinning")
        out = CACHE / pack
        if not out.exists():
            with zipfile.ZipFile(zpath) as z:
                z.extractall(out)
        print(f"{pack}: {page}.zip verified", flush=True)


def clip_path(clip: str) -> Path:
    pack, name = clip.split("/")
    hits = sorted((CACHE / pack).rglob(f"{name}.ogg"))
    if not hits:
        raise SystemExit(f"{clip} not in cache {CACHE}; run with --fetch first")
    return hits[0]


def decode(clip: str) -> array.array:
    """Mid-range filtered mono 16-bit samples with a 30 ms fade-out."""
    path = clip_path(clip)
    probe = subprocess.run(["ffprobe", "-v", "error", "-show_entries", "format=duration", "-of", "csv=p=0", str(path)],
                           capture_output=True, text=True, check=True)
    dur = float(probe.stdout.strip())
    filt = f"highpass=f=150,lowpass=f=6000,afade=t=out:st={max(0.0, dur - 0.03):.3f}:d=0.03"
    raw = subprocess.run(["ffmpeg", "-v", "error", "-i", str(path), "-af", filt, "-ac", "1", "-ar", str(SR),
                          "-f", "s16le", "-"], capture_output=True, check=True).stdout
    return array.array("h", raw)


def layer(main: array.array, extra: array.array, delay: float, gain: float = 0.6) -> list[float]:
    at = int(delay * SR)
    buf = [float(s) for s in main] + [0.0] * max(0, at + len(extra) - len(main))
    for i, s in enumerate(extra):
        buf[at + i] += s * gain
    return buf


def normalize(buf, peak_db: float) -> array.array:
    peak = max((abs(s) for s in buf), default=0.0) or 1.0
    scale = 32767 * 10 ** (peak_db / 20) / peak
    return array.array("h", (int(max(-32768, min(32767, round(s * scale)))) for s in buf))


def pick(options: list, slug: str, kind: str):
    return options[zlib.crc32(f"{slug}:{kind}".encode()) % len(options)]


def build(slug: str) -> dict[str, object]:
    family = FAMILIES[THEME.get(slug, "studio")]
    sounds: dict[str, array.array] = {}
    used: dict[str, object] = {}
    for kind in KINDS:
        choice = pick(family[kind], slug, kind)
        if isinstance(choice, tuple):
            main, extra, delay = choice
            buf = layer(decode(main), decode(extra), delay)
            used[kind] = [main, extra]
        else:
            buf = decode(choice)
            used[kind] = choice
        sounds[kind] = normalize(buf, PEAK_DB[kind])
    return {"sounds": sounds, "used": used}


def write_wav(path: Path, samples: array.array) -> None:
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(samples.tobytes())


def main(argv: list[str]) -> int:
    if shutil.which("ffmpeg") is None or shutil.which("ffprobe") is None:
        print("ffmpeg and ffprobe are required", file=sys.stderr)
        return 2
    if argv[:1] == ["--fetch"]:
        fetch()
        return 0
    targets = select(argv) if argv else [g for g in select([]) if (ROOT / "games" / g.slug / "assets/sfx").is_dir()]
    for game in targets:
        out = ROOT / "games" / game.slug / "assets/sfx"
        out.mkdir(parents=True, exist_ok=True)
        result = build(game.slug)
        for kind, samples in result["sounds"].items():
            write_wav(out / f"{kind}.wav", samples)
        (out / "CREDITS.txt").write_text(CREDITS)
        (out / "sources.json").write_text(json.dumps(
            {"license": "CC0-1.0", "author": "Kenney (kenney.nl)", "family": THEME.get(game.slug, "studio"),
             "clips": result["used"]}, indent=2) + "\n")
        lengths = {k: round(len(v) / SR, 2) for k, v in result["sounds"].items()}
        print(f"{game.slug} {THEME.get(game.slug, 'studio')} {lengths}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
