#!/usr/bin/env python3
"""Builds scripts/full_puzzles.gd from tools/passages.txt and tools/clues.tsv.

A full acrostic: every letter of the passage belongs to exactly one answer, and the
first letters of the answers, read in clue order, spell the passage's title.
Deterministic (fixed seed). Run: python3 tools/build_puzzles.py
"""
from __future__ import annotations

import collections
import json
import random
import re
import subprocess
import sys
import tempfile
from pathlib import Path


ROOT = Path(__file__).resolve().parents[1]
OUT = ROOT / "scripts" / "full_puzzles.gd"
MIN_ANSWER, MAX_ANSWER, MAX_WORD = 4, 9, 11
MAX_REUSE = 4
SEED = 20270102
LETTERS = "ABCDEFGHIJKLMNOPQRSTUVWXYZ"


def counts(text: str) -> list[int]:
    c = [0] * 26
    for ch in text.upper():
        if ch in LETTERS:
            c[ord(ch) - 65] += 1
    return c


def load_clues() -> dict[str, str]:
    bank: dict[str, str] = {}
    for line in (ROOT / "tools" / "clues.tsv").read_text(encoding="utf-8").splitlines():
        word, _, clue = line.partition("\t")
        if word and clue:
            if not re.fullmatch(r"[A-Z]{%d,%d}" % (MIN_ANSWER, MAX_ANSWER), word):
                raise SystemExit(f"bad word {word!r}")
            bank[word] = clue[0].upper() + clue[1:]
    return bank


def fill_binary() -> str:
    """Compiles tools/fill.cpp once into the temporary folder."""
    path = Path(tempfile.gettempdir()) / "acrostic_fill"
    subprocess.run(["clang++", "-O3", "-std=c++17", str(ROOT / "tools" / "fill.cpp"), "-o", str(path)], check=True)
    return str(path)


def solve(passage: str, title: str, by_initial: dict, used: collections.Counter,
          rng: random.Random, binary: str) -> list[str] | None:
    need = counts(passage)
    initials = [c for c in title.upper() if c in LETTERS]
    n, total = len(initials), sum(need)
    if not (MIN_ANSWER * n <= total <= MAX_ANSWER * n) or any(a < b for a, b in zip(need, counts(title))):
        return None
    inside = set(re.findall(r"[A-Z]+", passage.upper()))
    lines = [" ".join(map(str, need)), f"{rng.randrange(2**31)} {n}"]
    for ch in initials:
        words = [w for w in by_initial.get(ch, []) if w not in inside and used[w] < MAX_REUSE
                 and all(a <= b for a, b in zip(counts(w), need))]
        if len(words) < initials.count(ch):
            return None
        lines.append(f"{len(words)} " + " ".join(f"{w} {used[w] * 0.3:.1f}" for w in words))
    found = subprocess.run([binary], input="\n".join(lines), capture_output=True, text=True, check=True).stdout.split()
    return found or None


def layout(passage: str, words: list[str], rng: random.Random) -> list[list[int]]:
    free: dict[str, list[int]] = collections.defaultdict(list)
    for pos, ch in enumerate(passage.upper()):
        if ch in LETTERS:
            free[ch].append(pos)
    for ch in free:
        rng.shuffle(free[ch])
    return [[free[ch].pop() for ch in word] for word in words]


def main() -> int:
    bank = load_clues()
    by_initial: dict[str, list[str]] = collections.defaultdict(list)
    for w in sorted(bank):
        by_initial[w[0]].append(w)
    rng = random.Random(SEED)
    used: collections.Counter = collections.Counter()
    out, failed = [], []
    binary = fill_binary()
    lines = (ROOT / "tools" / "passages.txt").read_text(encoding="utf-8").splitlines()
    done: set[str] = set()
    # A second pass gives the passages that found no fill another draw.
    for line in lines + lines:
        if not line.strip():
            continue
        title, passage = line.split("|", 1)
        passage = passage.strip().upper()
        if passage in done:
            continue
        if not re.fullmatch(r"[A-Z ,.;'-]+", passage) or max(map(len, re.split(r"[ -]", passage))) > MAX_WORD:
            failed.append((title, "unsupported character or word too long"))
            continue
        # The written title comes first; the others only change its first word.
        core = re.sub(r"^(THE|A|AN) ", "", title)
        words = None
        for candidate in dict.fromkeys([title, core, "THE " + core, "OUR " + core, "MY " + core, "ON " + core]):
            if not 8 <= sum(c in LETTERS for c in candidate) <= 16:
                continue
            words = solve(passage, candidate, by_initial, used, rng, binary)
            if words is not None:
                title = candidate
                break
        if words is None:
            failed.append((title, "no fill (%d letters, %d clues)" % (
                sum(counts(passage)), sum(c in LETTERS for c in title))))
            continue
        used.update(words)
        done.add(passage)
        items = [{"answer": w, "clue": bank[w], "positions": p}
                 for w, p in zip(words, layout(passage, words, rng))]
        out.append({"title": title, "phrase": passage, "items": items})
    body = ",\n".join(json.dumps(p, separators=(",", ":")) for p in out)
    OUT.write_text(
        "extends RefCounted\n"
        "## Full acrostics: original passages and clues written for this game.\n"
        "## Built by tools/build_puzzles.py. Do not edit by hand.\n"
        "const LIST = [\n" + body + "\n]\n", encoding="utf-8")
    print(f"built {len(out)} of {len(set(lines))} passages, distinct answers {len(used)}")
    return 0


if __name__ == "__main__":
    sys.exit(main())
