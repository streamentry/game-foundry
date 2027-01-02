#!/usr/bin/env python3
"""Build data/boards.json: six drawers of 30 panels and 366 daily panels.

tools/make_boards.c makes the panels. Each one falls to named deductions alone, so it has one answer
and never asks for a guess. This script sorts them by effort, gives the first ones extra digits,
chooses a veneer for every piece so that neighbours differ, and counts the answers again with a
separate brute-force search.
Usage: python3 tools/build_boards.py
"""
import json
import random
import subprocess
import tempfile
from concurrent.futures import ThreadPoolExecutor
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
# width, height, hardest deduction, panels, seed
DRAWERS = [(5, 5, 1, 30, 11), (6, 6, 1, 30, 12), (6, 6, 2, 30, 13), (7, 7, 2, 30, 14), (7, 7, 3, 30, 15), (7, 8, 3, 30, 16)]
DAILY = [(6, 6, 2, 183, 21), (7, 7, 2, 183, 22)]
VENEERS = 6


def near(w, h):
    return [[y * w + x for y in range(max(0, i // w - 1), min(h, i // w + 2))
             for x in range(max(0, i % w - 1), min(w, i % w + 2)) if y * w + x != i] for i in range(w * h)]


def answers(w, h, regions, givens, limit=2):
    """Independent count: smallest domain first, no deductions beyond the two rules."""
    touch = near(w, h)
    cells = {}
    for i, r in enumerate(regions):
        cells.setdefault(r, []).append(i)
    peers = [set(touch[i]) | set(cells[regions[i]]) - {i} for i in range(w * h)]
    dom = [{int(givens[i])} if givens[i] != "0" else set(range(1, len(cells[regions[i]]) + 1)) for i in range(w * h)]

    def strike(dom, todo):
        while todo:
            i = todo.pop()
            (d,) = dom[i]
            for j in peers[i]:
                if d in dom[j]:
                    dom[j] = dom[j] - {d}
                    if not dom[j]:
                        return False
                    if len(dom[j]) == 1:
                        todo.append(j)
        return True

    def count(dom, left):
        open_cells = [i for i in range(w * h) if len(dom[i]) > 1]
        if not open_cells:
            return 1
        i = min(open_cells, key=lambda k: len(dom[k]))
        n = 0
        for d in dom[i]:
            trial = list(dom)
            trial[i] = {d}
            if strike(trial, [i]):
                n += count(trial, left - n)
                if n >= left:
                    break
        return n

    return count(dom, limit) if strike(dom, [i for i in range(w * h) if len(dom[i]) == 1]) else 0


def woods(w, h, regions, rng):
    """One letter per piece, no two pieces alike along an edge."""
    ids = sorted(set(regions))
    edge = {r: set() for r in ids}
    for i, r in enumerate(regions):
        for j in ([i + 1] if i % w < w - 1 else []) + ([i + w] if i + w < w * h else []):
            if regions[j] != r:
                edge[r].add(regions[j])
                edge[regions[j]].add(r)
    out = {}
    for r in sorted(ids, key=lambda k: -len(edge[k])):
        free = [v for v in range(VENEERS) if v not in {out.get(n) for n in edge[r]}]
        used = list(out.values())
        out[r] = min(free, key=lambda v: (used.count(v), rng.random()))
    return "".join(str(out[r]) for r in ids)


def panels(spec, program):
    w, h, grade, count, seed = spec
    text = subprocess.run([program, *map(str, (w, h, grade, count * 2, seed))], capture_output=True, text=True, check=True).stdout
    rows, seen = [], set()
    for line in text.splitlines():
        _, _, _, steps, _, regions, givens, solution = line.split()
        if (regions, solution) not in seen:
            seen.add((regions, solution))
            rows.append((int(steps), regions, givens, solution))
    rows.sort()
    rows = [rows[round(k * (len(rows) - 1) / (count - 1))] for k in range(count)]
    return w, h, rows


def main():
    rng = random.Random(20270103)
    with tempfile.TemporaryDirectory() as tmp:
        program = f"{tmp}/make_boards"
        subprocess.run(["cc", "-O2", "-o", program, str(GAME / "tools/make_boards.c")], check=True)
        with ThreadPoolExecutor() as pool:
            made = list(pool.map(lambda s: panels(s, program), DRAWERS + DAILY))
    out, checked = [], 0
    for which, (w, h, rows) in enumerate(made):
        shelf = []
        for k, (_, regions, givens, solution) in enumerate(rows):
            extra = {0: [6, 6, 5, 5, 4, 4, 3, 3, 2, 2], 1: [4, 4, 3, 3, 2, 2]}.get(which, [])
            g = list(givens)
            if k < len(extra):
                for i in rng.sample([i for i in range(w * h) if g[i] == "0"], extra[k]):
                    g[i] = solution[i]
            g = "".join(g)
            assert answers(w, h, regions, g) == 1, (w, h, regions, g)
            checked += 1
            shelf.append("|".join([str(w), str(h), regions, g, solution, woods(w, h, regions, rng)]))
        out.append(shelf)
    daily = [p for pair in zip(out[6], out[7]) for p in pair]
    (GAME / "data/boards.json").write_text(json.dumps({"version": 2, "drawers": out[:6], "daily": daily}, indent=0) + "\n")
    print(f"{checked} panels, each with exactly one answer")


if __name__ == "__main__":
    main()
