#!/usr/bin/env python3
"""Generate Daily Fill-In daily editions: six-word 5x5 lattices with one solution.

Lattice: across words in rows 0/2/4, down words in columns 0/2/4 (cells 0..24), two given
letters at cells 1 (row 0, col 1) and 13 (row 2, col 3) — the same shape as the classic
EDITIONS in games/daily-fill-in/scripts/rules.gd. A puzzle is accepted only when exactly one
assignment of its six words to the six slots satisfies every crossing and given letter.

Words: 5-letter entries of the curated, inoffensive accept list in
games/vowel-garden/scripts/accept_words.gd, minus simple inflections (…S, …ED) so the bank
reads like real crossword entries. Deterministic (seeded); spreads words across the year.
Usage: python3 tools/levelgen/daily-fill-in.py [count] > /tmp/daily.gd
"""
from __future__ import annotations

import itertools
import json
import random
import re
import sys
from collections import Counter, defaultdict
from pathlib import Path

ROOT = Path(__file__).resolve().parents[2]
SLOTS = [[0, 1, 2, 3, 4], [10, 11, 12, 13, 14], [20, 21, 22, 23, 24],
         [0, 5, 10, 15, 20], [2, 7, 12, 17, 22], [4, 9, 14, 19, 24]]
GIVEN_CELLS = (1, 13)
BLOCK = {"SHALL", "WOULD", "COULD", "THEIR", "THERE", "WHERE", "WHICH", "THESE", "THOSE", "ABOUT", "OTHER"}


def words() -> list[str]:
    src = (ROOT / "games/vowel-garden/scripts/accept_words.gd").read_text()
    body = src.split('"""')[1]
    out = set()
    for w in body.split():
        if len(w) == 5 and w.isalpha() and w not in BLOCK:
            if w.endswith("S") and not w.endswith("SS"):
                continue
            if w.endswith("ED"):
                continue
            out.add(w)
    return sorted(out)


def board(assign: list[str], givens: dict[int, str]) -> bool:
    cells = dict(givens)
    for slot, w in zip(SLOTS, assign):
        for p, ch in zip(slot, w):
            if cells.get(p, ch) != ch:
                return False
            cells[p] = ch
    return True


def solutions(bank: list[str], givens: dict[int, str]) -> int:
    n = 0
    for perm in itertools.permutations(bank):
        if board(list(perm), givens):
            n += 1
            if n > 1:
                return n
    return n


def candidates(ws: list[str]) -> list[list[str]]:
    """Every (a1, a2, a3, d1, d2, d3) lattice, enumerated systematically."""
    by_pat = defaultdict(list)
    pat02 = set()
    for w in ws:
        by_pat[(w[0], w[2], w[4])].append(w)
        pat02.add((w[0], w[2]))
    out = []
    for a1 in ws:
        for a2 in ws:
            if a2 == a1 or any((a1[j], a2[j]) not in pat02 for j in (0, 2, 4)):
                continue
            for a3 in ws:
                if a3 in (a1, a2):
                    continue
                lists = [by_pat.get((a1[j], a2[j], a3[j]), []) for j in (0, 2, 4)]
                if not all(lists):
                    continue
                for d in itertools.product(*lists):
                    ans = [a1, a2, a3, *d]
                    if len(set(ans)) == 6:
                        out.append(ans)
    return out


def generate(count: int, existing: set[frozenset]) -> list[dict]:
    ws = words()
    pool = candidates(ws)
    rng = random.Random(20261201)
    rng.shuffle(pool)
    print(f"# {len(pool)} raw lattices", file=sys.stderr)
    use = Counter()
    seen = set(existing)
    out = []
    for cap in (3, 5, 8, 12):
        for answer in pool:
            if len(out) >= count:
                break
            key = frozenset(answer)
            if key in seen or max(use[w] for w in answer) >= cap:
                continue
            a1, a2 = answer[0], answer[1]
            givens = {1: a1[1], 13: a2[3]}
            bank = sorted(answer)
            if solutions(bank, givens) != 1:
                continue
            seen.add(key)
            for w in answer:
                use[w] += 1
            out.append({"words": bank, "givens": [[1, a1[1]], [13, a2[3]]], "slots": SLOTS, "answer": answer})
    return out


def existing_sets() -> set[frozenset]:
    src = (ROOT / "games/daily-fill-in/scripts/rules.gd").read_text()
    sets = set()
    for m in re.finditer(r'"answer":\[([^\]]*)\]', src):
        sets.add(frozenset(re.findall(r'"([A-Z]+)"', m.group(1))))
    return sets


def main(argv: list[str]) -> int:
    count = int(argv[0]) if argv else 320
    eds = generate(count, existing_sets())
    print(f"# generated {len(eds)} editions from {len(words())} words", file=sys.stderr)
    print("const DAILY = " + json.dumps(eds, separators=(",", ":")))
    return 0 if len(eds) == count else 1


if __name__ == "__main__":
    sys.exit(main(sys.argv[1:]))
