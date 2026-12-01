"""Synthesize each game's original sound set (stdlib only, deterministic).

Every game gets six short WAV files in games/<slug>/assets/sfx/:
  tap    soft tick when a cell or button is pressed
  place  one warm note when a mark or piece is placed
  error  two gentle falling notes for a broken rule (never harsh)
  chime  two rising notes when a row, region or word completes
  solve  a short major arpeggio with a soft tail when the board is solved
  page   a quiet airy sweep when moving to another level

Sounds are made from additive partials (no samples, so no rights questions),
kept in the mid range (about 250 Hz to 4.5 kHz, where older ears hear best),
low-passed, and peak-normalized per sound. Each game has its own key and an
instrument that fits its theme: wooden marimba (gardens, groves, camps), glass
bell (night, stars, lanterns), kalimba (water, harbors, shores), soft piano
(studios, labs, words and numbers).

Usage: python3 tools/store_catalog/sfx.py [slug ...]
"""
from __future__ import annotations

import math
import random
import struct
import sys
import wave
import zlib
from pathlib import Path

from catalog import ROOT, select

SR = 44100
MAX_PARTIAL_HZ = 4500.0

# (ratio, relative amplitude, decay time constant in seconds)
TIMBRES: dict[str, list[tuple[float, float, float]]] = {
    "marimba": [(1.0, 1.0, 0.32), (3.93, 0.30, 0.07), (9.2, 0.08, 0.025)],
    "bell": [(1.0, 1.0, 0.85), (2.76, 0.40, 0.45), (5.40, 0.20, 0.22), (8.93, 0.08, 0.10)],
    "kalimba": [(1.0, 1.0, 0.55), (2.0, 0.12, 0.20), (5.9, 0.22, 0.05)],
    "piano": [(1.0, 1.0, 0.65), (2.0, 0.45, 0.40), (3.0, 0.20, 0.25), (4.0, 0.08, 0.14)],
}

THEME: dict[str, str] = {
    # evergreen ten (2026-12-01): paper/wood for word & card tables, glass for night, kalimba for water
    "daily-fill-in": "piano", "codeword-press": "piano", "acrostic-notes": "piano",
    "farkle-table": "marimba", "cribbage-table": "marimba", "pinochle-parlor": "marimba",
    "daily-logic-mystery": "bell", "hanafuda-garden": "kalimba",
    # wood
    "hitori-grove": "marimba", "renzoku-meadow": "marimba", "shikaku-garden": "marimba",
    "pipe-garden": "marimba", "vowel-garden": "marimba", "quiet-camp": "marimba",
    "cage-hearth": "marimba", "odd-bloom": "marimba", "hidato-walk": "marimba", "one-path": "marimba",
    # glass
    "akari-evening": "bell", "star-atlas": "bell", "loop-lantern": "bell", "kuromasu-windows": "bell",
    "thermometer-studio": "bell", "good-eye": "bell", "quiet-shot": "bell",
    # water
    "battleship-harbor": "kalimba", "bridge-isles": "kalimba", "nurikabe-bay": "kalimba",
    "ripple-rooms": "kalimba", "word-search-shores": "kalimba", "futoshiki-terrace": "kalimba",
    "numberlink-paths": "kalimba",
    # studio
    "kakuro-compass": "piano", "takuzu-lab": "piano", "word-square-studio": "piano",
    "word-ladder-lane": "piano", "nonogram-canvas": "piano", "number-pyramid": "piano",
    "kropki-pairs": "piano", "skyline-steps": "piano", "sliding-tiles": "piano",
}

# Peak level per sound in dBFS: the solve is the loudest moment, the tick the quietest.
PEAK_DB = {"tap": -20.0, "place": -11.0, "error": -13.0, "chime": -9.0, "solve": -6.0, "page": -22.0}


def midi_hz(m: float) -> float:
    return 440.0 * 2 ** ((m - 69) / 12)


def root_for(slug: str) -> int:
    """A stable key per game between C4 and A4 so sibling games do not sound identical."""
    return 60 + zlib.crc32(slug.encode()) % 10


def silence(seconds: float) -> list[float]:
    return [0.0] * int(SR * seconds)


def mix_into(buf: list[float], src: list[float], at: float, gain: float = 1.0) -> None:
    start = int(SR * at)
    need = start + len(src)
    if need > len(buf):
        buf.extend([0.0] * (need - len(buf)))
    for i, v in enumerate(src):
        buf[start + i] += v * gain


def note(freq: float, seconds: float, timbre: str, decay_scale: float = 1.0) -> list[float]:
    n = int(SR * seconds)
    out = [0.0] * n
    attack = int(SR * 0.004)
    for ratio, amp, tau in TIMBRES[timbre]:
        f = freq * ratio
        if f > MAX_PARTIAL_HZ:
            continue
        tau *= decay_scale
        w = 2 * math.pi * f / SR
        for i in range(n):
            env = math.exp(-i / (SR * tau))
            if i < attack:
                env *= i / attack
            out[i] += amp * env * math.sin(w * i)
    return out


def lowpass(buf: list[float], cutoff: float) -> list[float]:
    a = 1 - math.exp(-2 * math.pi * cutoff / SR)
    y = 0.0
    out = []
    for v in buf:
        y += a * (v - y)
        out.append(y)
    return out


def reverb(buf: list[float], wet: float = 0.22, tail: float = 0.6) -> list[float]:
    """Small, soft room: four feedback combs in parallel, then a low-pass."""
    out = buf + silence(tail)
    wet_sum = [0.0] * len(out)
    for delay_ms, fb in ((29.7, 0.72), (37.1, 0.70), (41.1, 0.68), (43.7, 0.66)):
        d = int(SR * delay_ms / 1000)
        line = [0.0] * len(out)
        for i in range(len(out)):
            x = out[i] if i < len(buf) else 0.0
            line[i] = x + (line[i - d] * fb if i >= d else 0.0)
            wet_sum[i] += line[i] * 0.25
    wet_sum = lowpass(wet_sum, 2500)
    return [(out[i] if i < len(buf) else 0.0) + wet * wet_sum[i] for i in range(len(out))]


def fade_out(buf: list[float], seconds: float = 0.03) -> list[float]:
    n = min(len(buf), int(SR * seconds))
    for i in range(n):
        buf[-1 - i] *= i / n
    return buf


def normalize(buf: list[float], peak_db: float) -> list[float]:
    peak = max(1e-9, max(abs(v) for v in buf))
    gain = 10 ** (peak_db / 20) / peak
    return [v * gain for v in buf]


def make_set(slug: str) -> dict[str, list[float]]:
    timbre = THEME.get(slug, "piano")
    r = root_for(slug)
    rng = random.Random(zlib.crc32(slug.encode()))
    sounds: dict[str, list[float]] = {}

    tick = note(midi_hz(r + 24), 0.05, timbre, decay_scale=0.05)
    sounds["tap"] = lowpass(tick, 4200)

    sounds["place"] = lowpass(note(midi_hz(r + 12), 0.32, timbre, decay_scale=0.6), 4500)

    err = silence(0.0)
    mix_into(err, note(midi_hz(r + 3), 0.16, timbre, decay_scale=0.25), 0.0)
    mix_into(err, note(midi_hz(r), 0.22, timbre, decay_scale=0.3), 0.11)
    sounds["error"] = lowpass(err, 2400)

    chime = silence(0.0)
    mix_into(chime, note(midi_hz(r + 12), 0.5, timbre, 0.7), 0.0)
    mix_into(chime, note(midi_hz(r + 19), 0.6, timbre, 0.8), 0.075)
    sounds["chime"] = reverb(lowpass(chime, 4500), wet=0.18, tail=0.4)

    solve = silence(0.0)
    for k, step in enumerate((12, 16, 19, 24)):
        mix_into(solve, note(midi_hz(r + step), 0.9, timbre, 1.0), k * 0.085)
    for step in (12, 16, 19):  # soft chord bed under the last note
        mix_into(solve, note(midi_hz(r + step), 1.1, timbre, 1.3), 0.34, gain=0.35)
    sounds["solve"] = reverb(lowpass(solve, 4500), wet=0.28, tail=0.8)

    n = int(SR * 0.24)
    noise = [rng.uniform(-1, 1) for _ in range(n)]
    swept, y1, y2, y3 = [], 0.0, 0.0, 0.0
    for i, v in enumerate(noise):
        p = i / n
        cutoff = 250 + 1100 * math.sin(math.pi * p)
        a = 1 - math.exp(-2 * math.pi * cutoff / SR)
        y1 += a * (v - y1)  # three cascaded poles: an airy whoosh, not hiss
        y2 += a * (y1 - y2)
        y3 += a * (y2 - y3)
        swept.append(y3 * math.sin(math.pi * p))
    sounds["page"] = swept

    return {k: normalize(fade_out(v), PEAK_DB[k]) for k, v in sounds.items()}


def write_wav(path: Path, buf: list[float]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    frames = b"".join(struct.pack("<h", max(-32767, min(32767, int(v * 32767)))) for v in buf)
    with wave.open(str(path), "wb") as w:
        w.setnchannels(1)
        w.setsampwidth(2)
        w.setframerate(SR)
        w.writeframes(frames)


def main(argv: list[str]) -> int:
    for game in select(argv):
        out = ROOT / "games" / game.slug / "assets" / "sfx"
        sounds = make_set(game.slug)
        for name, buf in sounds.items():
            write_wav(out / f"{name}.wav", buf)
        lengths = " ".join(f"{k}={len(v) / SR:.2f}s" for k, v in sounds.items())
        print(f"{game.slug} {THEME.get(game.slug, 'piano')} root={root_for(game.slug)} {lengths}", flush=True)
    return 0


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
