#!/usr/bin/env python3
"""Make the 48 mill problems in scripts/problems.gd (four chapters of 12).

Standard library only. Deterministic: fixed seed, one random.Random per task.
Rules are those of scripts/rules.gd: 24 points (ring * 8 + spot), flying on, pale (side 0)
moves first. Step codes: place p is p; move a to b is 100 + a * 24 + b.

Run from the game folder:
    python3 tools/make_problems.py            # print a summary
    python3 tools/make_problems.py --write    # replace the block in scripts/problems.gd
"""
import argparse
import multiprocessing as mp
import random
import re
import time
from pathlib import Path

N = 24
FULL = (1 << N) - 1
SEED = 20261226
PER_CHAPTER = 12
CHAPTERS = ["Placing", "Moving", "Flying", "Three turns"]
TASKS_PER_CHAPTER = 8
TRIALS_PER_TASK = {0: 1500, 1: 1500, 2: 1500, 3: 1200}
MARK_BEGIN = "# BEGIN GENERATED PROBLEMS (tools/make_problems.py)"
MARK_END = "# END GENERATED PROBLEMS"

# ── board ──────────────────────────────────────────────────────────────────


def _lines():
    out = []
    for ring in range(3):
        for side in range(4):
            out.append([ring * 8 + side * 2, ring * 8 + side * 2 + 1, ring * 8 + (side * 2 + 2) % 8])
    for spot in (1, 3, 5, 7):
        out.append([spot, 8 + spot, 16 + spot])
    return out


LINES = _lines()
LINE_MASKS = [sum(1 << q for q in line) for line in LINES]
LINE_MASKS_AT = [[m for line, m in zip(LINES, LINE_MASKS) if p in line] for p in range(N)]
ADJ = []
for _p in range(N):
    _ring, _spot = divmod(_p, 8)
    _near = [_ring * 8 + (_spot + 1) % 8, _ring * 8 + (_spot + 7) % 8]
    if _spot % 2 == 1:
        if _ring > 0:
            _near.append(_p - 8)
        if _ring < 2:
            _near.append(_p + 8)
    ADJ.append(sorted(_near))


def _symmetries():
    out = []
    for flip in (0, 1):
        for rot in range(4):
            for swap in (0, 1):
                perm = []
                for p in range(N):
                    ring, spot = divmod(p, 8)
                    s = (2 - spot) % 8 if flip else spot
                    s = (s + 2 * rot) % 8
                    r = 2 - ring if swap else ring
                    perm.append(r * 8 + s)
                out.append(perm)
    return out


SYMS = _symmetries()


def bits(m):
    while m:
        low = m & -m
        yield low.bit_length() - 1
        m ^= low


def pop(m):
    return bin(m).count("1")


def mills_on(mask):
    return any((L & ~mask) == 0 for L in LINE_MASKS)


def in_mill(mask, p):
    return any((L & ~mask) == 0 for L in LINE_MASKS_AT[p])


# ── solver (bitmasks; the same semantics as rules.gd and problems.gd) ──────


def steps(own, occ, hand):
    if hand > 0:
        return [p for p in range(N) if not (occ >> p) & 1]
    empty = FULL & ~occ
    fly = pop(own) == 3
    out = []
    for a in bits(own):
        targets = bits(empty) if fly else ADJ[a]
        for b in targets:
            if (empty >> b) & 1:
                out.append(100 + a * N + b)
    return out


def closes(own, code):
    if code < 100:
        to, src_mask = code, 0
    else:
        src, to = divmod(code - 100, N)
        src_mask = 1 << src
    own2 = own & ~src_mask
    for L in LINE_MASKS_AT[to]:
        if ((L & ~(1 << to)) & ~own2) == 0:
            return True
    return False


def apply(own, code):
    if code < 100:
        return own | (1 << code)
    src, to = divmod(code - 100, N)
    return (own & ~(1 << src)) | (1 << to)


def takeable(pale):
    free = [p for p in bits(pale) if not in_mill(pale, p)]
    return free if free else list(bits(pale))


MEMO = {}


def can_force(P, D, hp, hd, n):
    key = (P, D, hp, hd, n)
    r = MEMO.get(key)
    if r is None:
        if len(MEMO) > 3000000:
            MEMO.clear()
        r = _can_force(P, D, hp, hd, n)
        MEMO[key] = r
    return r


def _can_force(P, D, hp, hd, n):
    if pop(P) + hp < 3 or pop(D) + hd < 3:
        return False
    moves = steps(P, P | D, hp)
    if not moves:
        return False
    if any(closes(P, c) for c in moves):
        return True
    if n <= 1:
        return False
    return any(keeps_quiet(P, D, hp, hd, c, n) for c in moves)


def keeps_quiet(P, D, hp, hd, c, n):
    P2 = apply(P, c)
    hp2 = hp - (1 if c < N else 0)
    dark_moves = steps(D, P2 | D, hd)
    if not dark_moves:
        return False
    for dc in dark_moves:
        D2 = apply(D, dc)
        hd2 = hd - (1 if dc < N else 0)
        if closes(D, dc):
            takes = takeable(P2)
            if takes:
                for t in takes:
                    if not can_force(P2 & ~(1 << t), D2, hp2, hd2, n - 1):
                        return False
                continue
        if not can_force(P2, D2, hp2, hd2, n - 1):
            return False
    return True


def analyze(P, D, hp, hd, n):
    """Return the problem record, or None when the position does not qualify."""
    if mills_on(P) or mills_on(D):
        return None
    st = steps(P, P | D, hp)
    if not st or any(closes(P, c) for c in st):
        return None
    if can_force(P, D, hp, hd, n - 1) or not can_force(P, D, hp, hd, n):
        return None
    sols = [c for c in st if keeps_quiet(P, D, hp, hd, c, n)]
    if len(sols) != 1:
        return None
    sol = sols[0]
    tempting = 0
    for c in st:
        if c == sol:
            continue
        P2 = apply(P, c)
        hp2 = hp - (1 if c < N else 0)
        occ2 = P2 | D
        if not steps(D, occ2, hd):
            continue
        if any(closes(P2, c2) for c2 in steps(P2, occ2, hp2)):
            tempting += 1
    return {"P": P, "D": D, "hp": hp, "hd": hd, "n": n, "s": sol,
            "tempt": tempting, "legal": len(st)}


def to_board(P, D):
    return [2 if (D >> p) & 1 else (1 if (P >> p) & 1 else 0) for p in range(N)]


def canon(board, hp, hd, n):
    best = None
    for perm in SYMS:
        nb = [0] * N
        for p in range(N):
            nb[perm[p]] = board[p]
        key = (tuple(nb), hp, hd, n)
        if best is None or key < best:
            best = key
    return best


# ── sampling ──────────────────────────────────────────────────────────────


def sample(chapter, rng):
    """One random candidate: (P, D, hp, hd, n, kind)."""
    if chapter == 0 or (chapter == 3 and rng.random() < 0.5):
        h = rng.randint(2, 6)
        pc = dc = 9 - h
        hp = hd = h
        n = 2 if chapter == 0 else 3
        kind = "placing"
    elif chapter == 1:
        pc, dc, hp, hd, n, kind = rng.randint(4, 7), rng.randint(4, 7), 0, 0, 2, "moving"
    elif chapter == 2:
        pc, dc, hp, hd, n, kind = 3, rng.randint(4, 7), 0, 0, 2, "flying"
    else:
        pc, dc, hp, hd, n, kind = rng.randint(3, 7), rng.randint(4, 7), 0, 0, 3, "moving"
    pts = rng.sample(range(N), pc + dc)
    P = sum(1 << p for p in pts[:pc])
    D = sum(1 << p for p in pts[pc:])
    return P, D, hp, hd, n, kind


def work(task):
    chapter, index = task
    rng = random.Random(SEED * 131 + chapter * 1009 + index)
    found = []
    for _ in range(TRIALS_PER_TASK[chapter]):
        P, D, hp, hd, n, kind = sample(chapter, rng)
        rec = analyze(P, D, hp, hd, n)
        if rec is not None:
            rec["kind"] = kind
            rec["chapter"] = chapter
            rec["board"] = to_board(P, D)
            rec["canon"] = canon(rec["board"], hp, hd, n)
            found.append(rec)
    MEMO.clear()
    return found


# ── selection ─────────────────────────────────────────────────────────────


def ring_of(rec):
    return rec["s"] // 8 if rec["s"] < N else (rec["s"] - 100) % N // 8


def landing_of(rec):
    return rec["s"] if rec["s"] < N else (rec["s"] - 100) % N


def ok_pick(chosen, rec, zeros_left):
    if rec["tempt"] == 0 and zeros_left <= 0:
        return False
    return sum(1 for r in chosen if landing_of(r) == landing_of(rec)) < 4


def ok_final(chosen):
    rings = {ring_of(r) for r in chosen}
    degrees = {len(ADJ[landing_of(r)]) for r in chosen}
    return len(rings) >= 2 and len(degrees) >= 2


def select(pool, rng, chapter):
    """Pick PER_CHAPTER records with the quality constraints, then sort them."""
    placing = [r for r in pool if r["kind"] == "placing"]
    moving = [r for r in pool if r["kind"] != "placing"]
    for _ in range(4000):
        if chapter == 3:
            groups = [(placing, 6), (moving, 6)]
        else:
            groups = [(pool, PER_CHAPTER)]
        chosen = []
        for items, want in groups:
            shuffled = items[:]
            rng.shuffle(shuffled)
            got = []
            zeros = 3
            for rec in shuffled:
                if len(got) == want:
                    break
                if ok_pick(got, rec, zeros):
                    got.append(rec)
                    if rec["tempt"] == 0:
                        zeros -= 1
            if len(got) < want:
                break
            chosen.extend(got)
        if len(chosen) == PER_CHAPTER and ok_final(chosen):
            return sorted(chosen, key=lambda r: (r["tempt"], r["legal"], r["board"]))
    return None


def board_text(rec):
    return "".join(str(v) for v in rec["board"])


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true", help="replace the block in scripts/problems.gd")
    args = ap.parse_args()
    started = time.time()
    tasks = [(c, i) for c in range(4) for i in range(TASKS_PER_CHAPTER)]
    pools = {c: [] for c in range(4)}
    with mp.Pool(4) as pool:
        for found in pool.imap_unordered(work, tasks):
            for rec in found:
                pools[rec["chapter"]].append(rec)
    print("sampled %d tasks in %.1fs" % (len(tasks), time.time() - started))
    seen = set()
    result = []
    for c in range(4):
        cands = sorted({r["canon"]: r for r in pools[c] if r["canon"] not in seen}.values(),
                       key=lambda r: r["canon"])
        print("chapter %d %s: %d candidates, tempting>0: %d" % (
            c, CHAPTERS[c], len(cands), sum(1 for r in cands if r["tempt"] > 0)))
        rng = random.Random(SEED + 7 * c)
        chosen = select(cands, rng, c)
        if chosen is None:
            raise SystemExit("chapter %d: constraints not met; sample more" % c)
        for r in chosen:
            seen.add(r["canon"])
        result.extend(chosen)
    lines = [MARK_BEGIN, "const LIST := ["]
    for i, r in enumerate(result):
        hands = [r["hp"], r["hd"]]
        lines.append('\t{"b": "%s", "h": [%d, %d], "n": %d, "s": %d},  # %02d %s'
                     % (board_text(r), hands[0], hands[1], r["n"], r["s"], i, CHAPTERS[r["chapter"]]))
    lines.append("]")
    lines.append(MARK_END)
    block = "\n".join(lines)
    for i, r in enumerate(result):
        print("%02d %-11s tempt=%d legal=%2d n=%d s=%3d board=%s hand=%d,%d" % (
            i, CHAPTERS[r["chapter"]], r["tempt"], r["legal"], r["n"], r["s"],
            board_text(r), r["hp"], r["hd"]))
    print("total %d in %.1fs" % (len(result), time.time() - started))
    if args.write:
        path = Path(__file__).resolve().parent.parent / "scripts" / "problems.gd"
        text = path.read_text()
        pattern = re.compile(re.escape(MARK_BEGIN) + r".*?" + re.escape(MARK_END), re.S)
        if not pattern.search(text):
            raise SystemExit("markers not found in %s" % path)
        path.write_text(pattern.sub(lambda _m: block, text))
        print("wrote", path)
    else:
        print(block)


if __name__ == "__main__":
    main()
