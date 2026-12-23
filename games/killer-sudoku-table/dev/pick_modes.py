"""Order the pools made by dev/bake_modes.gd, prove every picked board with a solver that shares no
code with the game, and write data/dots.json and data/operators.json.

  python3 dev/pick_modes.py <pool folder>     pools are p-<dots|ops>-<0|1|2>.json
  python3 dev/pick_modes.py --verify          only re-prove the shipped files
"""
import json
import sys
from math import prod
from pathlib import Path

GAME = Path(__file__).resolve().parents[1]
FILES = {"dots": GAME / "data/dots.json", "ops": GAME / "data/operators.json"}
SIZES = [18, 18, 24]  # Easy, Medium, Hard


def hardness(mode, b):
    t = b["prof"]
    clues = len(b["given"]) if mode == "dots" else b["single"] * 2
    return t[1] + 3 * t[2] - clues


def touching(i):
    return ([i + 1] if i % 9 < 8 else []) + ([i + 9] if i < 72 else [])


def relation(a, b):
    """What a border shows: both kinds of dot are allowed for 1 beside 2, so those pairs are 'either'."""
    if {a, b} == {1, 2}:
        return "either"
    return "white" if abs(a - b) == 1 else "black" if a == 2 * b or b == 2 * a else "none"


def shown(a, b, i, j, seed):
    r = relation(a, b)
    return r if r != "either" else ("black" if (i + j + seed) % 3 else "white")


def agrees(sign, a, b):
    white, black = abs(a - b) == 1, a == 2 * b or b == 2 * a
    return {"white": white, "black": black, "none": not white and not black}[sign]


def cage_ok(op, target, digits, size):
    """Can these digits still grow to a full cage? Exact once it is full."""
    if len(set(digits)) < len(digits):
        return False
    if len(digits) < size:
        if op == "+":
            return sum(digits) < target
        if op == "x":
            return target % prod(digits) == 0
        return True
    if op == "":
        return digits[0] == target
    if op == "+":
        return sum(digits) == target
    if op == "x":
        return prod(digits) == target
    hi, lo = max(digits), min(digits)
    return hi - lo == target if op == "-" else hi == lo * target


def answers(mode, b, limit=2):
    """Plain backtracking on the most limited square, checking the written rules only."""
    sol = [int(c) for c in b["sol"]]
    grid = [0] * 81
    borders = {i: [] for i in range(81)}
    cages = {}
    if mode == "dots":
        for i in range(81):
            for j in touching(i):
                s = shown(sol[i], sol[j], i, j, b["seed"])
                borders[i].append((j, s))
                borders[j].append((i, s))
        for g in b["given"]:
            grid[g] = sol[g]
    else:
        for i, k in enumerate(b["cage"]):
            cages.setdefault(k, []).append(i)
    peers = [[j for j in range(81) if j != i and (j // 9 == i // 9 or j % 9 == i % 9 or (j // 27, j % 9 // 3) == (i // 27, i % 9 // 3))] for i in range(81)]
    found = []

    def can(i):
        taken = {grid[j] for j in peers[i]}
        out = []
        for d in range(1, 10):
            if d in taken:
                continue
            if mode == "dots":
                if all(agrees(s, d, grid[j]) if grid[j] else any(agrees(s, d, e) for e in range(1, 10)) for j, s in borders[i]):
                    out.append(d)
            else:
                k = b["cage"][i]
                have = [grid[j] for j in cages[k] if grid[j]] + [d]
                if cage_ok(b["ops"][k], b["sums"][k], have, len(cages[k])):
                    if len(have) + 1 == len(cages[k]):
                        # One square left: some digit must finish the cage.
                        if not any(cage_ok(b["ops"][k], b["sums"][k], have + [e], len(cages[k])) for e in range(1, 10)):
                            continue
                    out.append(d)
        return out

    steps = 0

    def go():
        nonlocal steps
        steps += 1
        if steps > 400000:
            raise RuntimeError("too many steps")
        best = None
        for i in range(81):
            if not grid[i]:
                c = can(i)
                if best is None or len(c) < len(best[1]):
                    best = (i, c)
                    if len(c) < 2:
                        break
        if best is None:
            found.append(grid[:])
            return
        i, c = best
        for d in c:
            grid[i] = d
            go()
            grid[i] = 0
            if len(found) >= limit:
                return

    go()
    return found, sol


def prove(job):
    mode, n, b = job
    found, sol = answers(mode, b)
    return mode, n, len(found) == 1 and found[0] == sol


def main():
    if sys.argv[1] != "--verify":
        for mode, path in FILES.items():
            out = []
            for d, size in enumerate(SIZES):
                pool = json.loads((Path(sys.argv[1]) / f"p-{mode}-{d}.json").read_text())
                pool.sort(key=lambda b: hardness(mode, b))
                for j in range(size):
                    b = pool[round(j * (len(pool) - 1) / (size - 1))]
                    keep = ["d", "seed", "sol"] + (["given"] if mode == "dots" else ["cage", "sums", "ops"])
                    out.append({k: b[k] for k in keep})
            path.write_text(json.dumps(out, separators=(",", ":")))
    from multiprocessing import Pool
    jobs = [(m, n + 1, b) for m, f in FILES.items() for n, b in enumerate(json.loads(f.read_text()))]
    with Pool(4) as workers:
        results = workers.map(prove, jobs, chunksize=4)
    bad = [(m, n) for m, n, ok in results if not ok]
    print(f"{len(results)} boards, one answer each: {len(results) - len(bad)}; bad: {bad}")
    print(f"different grids: {len({b['sol'] for _, _, b in jobs})}")
    return 1 if bad else 0


if __name__ == "__main__":
    sys.exit(main())
