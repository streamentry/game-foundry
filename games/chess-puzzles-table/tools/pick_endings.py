"""Choose the 40 king-and-pawn endings from the solved table (tools/kpk_table.py).

Each ending has exactly one first move that keeps the result, and more than one legal move.
Four groups of ten; inside a group they run from few to many chances to go wrong, measured by
playing the ending out against the game's own defender (the same rules as scripts/endings.gd).

Usage: python3 tools/pick_endings.py      print the GDScript rows for scripts/puzzles.gd
"""
from __future__ import annotations

import random
import sys
from pathlib import Path

sys.path.insert(0, str(Path(__file__).resolve().parent))
import kpk_table as K  # noqa: E402

T = K.solve()
N = "abcdefgh"
def name(s):
    return N[s % 8] + str(s // 8 + 1)
def dist(a, b):
    return max(abs(a % 8 - b % 8), abs(a // 8 - b // 8))


def w_children(wk, p, bk):
    """[(key, wk, pawn, value)]; value 1 = promoted safely, 0 = not a win, else plies left + 1."""
    out = []
    for a, b in K.white_moves(wk, p, bk):
        out.append(((wk if a != wk else p, a if a != wk else b), a, b, T[K.index(False, a, b, bk)]))
    if p >= 48 and p + 8 not in (wk, bk):
        ok = K.promotes(wk, p + 8, bk, False) or K.promotes(wk, p + 8, bk, True)
        out.append(((p, p + 8), wk, -1, 1 if ok else 0))
    return out


def b_children(wk, p, bk):
    return [(k, 0 if k == p else T[K.index(True, wk, p, k)]) for k in K.black_moves(wk, p, bk)]


def defend(wk, p, bk):
    """Lone king, already lost: hold out longest, then leave the fewest winning moves."""
    return min(b_children(wk, p, bk), key=lambda c: (-c[1], sum(1 for m in w_children(wk, p, c[0]) if m[3]), dist(c[0], p), c[0]))[0]


def attack(wk, p, bk, seen):
    """Pawn side in a drawn position: leave the fewest safe replies, avoid repeating."""
    best = None
    for key, a, b, _ in w_children(wk, p, bk):
        if b < 0:
            score = (3, 0, 0, key)
        else:
            kids = b_children(a, b, bk)
            safe = sum(1 for c in kids if not c[1])
            takes = any(c[0] == b for c in kids)
            score = ((2 if not kids else 1 if takes else 0) + (4 if (a, b, bk) in seen else 0), safe - (len(kids) > safe), -b // 8, key)
        if best is None or score < best[0]:
            best = (score, a, b)
    return best[1], best[2]


def play_win(wk, p, bk):
    risky = moves = 0
    while True:
        kids = w_children(wk, p, bk)
        good = [c for c in kids if c[3]]
        moves += 1
        risky += len(good) < len(kids)
        only = min(good, key=lambda c: (c[3], c[0]))
        if only[2] < 0:
            return moves, risky
        wk, p = only[1], only[2]
        bk = defend(wk, p, bk)


def play_hold(wk, p, bk, limit):
    risky = moves = 0
    seen = set()
    while moves < limit:
        kids = b_children(wk, p, bk)
        if not kids:
            return moves, risky, "stalemate"
        good = [c for c in kids if not c[1]]
        moves += 1
        risky += len(good) < len(kids)
        bk = min(good, key=lambda c: (c[0] != p, dist(c[0], p), c[0]))[0]
        if bk == p:
            return moves, risky, "taken"
        seen.add((wk, p, bk))
        if not w_children(wk, p, bk):
            return moves, risky, "stalemate"
        wk, p = attack(wk, p, bk, seen)
        if p < 0:
            return moves, risky, "taken"
        if not b_children(wk, p, bk):
            return moves, risky, "stalemate"
    return moves, risky, "held"


def opposed(a, b):
    return a % 8 == b % 8 and abs(a // 8 - b // 8) == 2


def runs_alone(p, bk):
    """The pawn wins the race whatever its own king does (Black to move after the push)."""
    to = p // 8
    steps = 7 - to
    q = 56 + p % 8
    return dist(bk, q) - 1 > steps


def candidates():
    groups = {0: [], 1: [], 2: [], 3: []}
    for p in range(8, 56):
        for wk in range(64):
            for bk in range(64):
                if K.valid(True, wk, p, bk) and T[K.index(True, wk, p, bk)] >= 5:
                    kids = w_children(wk, p, bk)
                    good = [c for c in kids if c[3]]
                    if len(good) != 1 or len(kids) < 4:
                        continue
                    (frm, to), a, b, _ = good[0]
                    moves, risky = play_win(wk, p, bk)
                    row = (risky, moves, wk, p, bk, frm, to)
                    if frm == p and runs_alone(b, bk) and dist(wk, p) >= 3 and moves >= 3:
                        groups[0].append(row)
                    elif frm == p and moves >= 4 and risky >= 2 and not opposed(wk, bk):
                        groups[0].append(row)
                    elif frm == wk and opposed(a, bk) and moves >= 5 and risky >= 2:
                        groups[2].append(row)
                    elif frm == wk and a // 8 > p // 8 and not opposed(a, bk) and moves >= 5 and risky >= 2:
                        groups[1].append(row)
                if K.valid(False, wk, p, bk) and not T[K.index(False, wk, p, bk)]:
                    kids = b_children(wk, p, bk)
                    good = [c for c in kids if not c[1]]
                    if len(good) != 1 or len(kids) < 3 or good[0][0] == p:
                        continue
                    moves, risky, end = play_hold(wk, p, bk, 8)
                    if moves >= 3 and risky >= 2:
                        groups[3].append((risky, moves, wk, p, bk, bk, good[0][0], end))
    return groups


def pick(rows, rng, used):
    """Ten endings spread over difficulty, no two alike (also not as mirror images)."""
    rng.shuffle(rows)
    rows.sort(key=lambda r: (r[0], r[1]))
    out, files = [], {}
    for slot in range(10):
        lo, hi = len(rows) * slot // 10, len(rows) * (slot + 1) // 10
        for r in rows[lo:hi] + rows:
            f = min(r[3] % 8, 7 - r[3] % 8)
            def flip(s):
                return s ^ 7
            keys = [(r[2], r[3], r[4]), (flip(r[2]), flip(r[3]), flip(r[4]))]
            near = any(sum(dist(x, y) for x, y in zip(k, u)) <= 2 for k in keys for u in used)
            if near or files.get(f, 0) >= 3 or r in out:
                continue
            out.append(r)
            used.extend(keys)
            files[f] = files.get(f, 0) + 1
            break
    out.sort(key=lambda r: (r[0], r[1]))
    return out


def fen(wk, p, bk, white_to_move, mirrored):
    cells = {wk: "K", p: "P", bk: "k"}
    if mirrored:
        cells = {s ^ 56: c.swapcase() for s, c in cells.items()}
    rows = []
    for r in range(7, -1, -1):
        row, gap = "", 0
        for f in range(8):
            c = cells.get(r * 8 + f)
            if c:
                row += (str(gap) if gap else "") + c
                gap = 0
            else:
                gap += 1
        rows.append(row + (str(gap) if gap else ""))
    return "/".join(rows) + (" w" if white_to_move != mirrored else " b") + " - - 0 1"


def main() -> int:
    rng = random.Random(20261227)
    groups, used, n = candidates(), [], 0
    for g in range(4):
        rows = pick(groups[g], rng, used)
        print(f"# group {g}: {len(groups[g])} candidates, picked {len(rows)}", file=sys.stderr)
        for i, r in enumerate(rows):
            n += 1
            mirrored = i % 3 == 2
            def sq(s):
                return name(s ^ 56 if mirrored else s)
            hold = g == 3
            extra = f', "hold": {r[1]}' if hold else ""
            print(f'\t{{"id": "kp-{n:02d}", "kind": "{"hold" if hold else "promote"}", "group": {g + 6}, "fen": "{fen(r[2], r[3], r[4], not hold, mirrored)}", '
                  f'"key": "{sq(r[5])}{sq(r[6])}", "reply": "", "finish": ""{extra}}},')
            print(f"   {n:02d} risky {r[0]} moves {r[1]} {'mirrored' if mirrored else ''} {r[7] if hold else ''}", file=sys.stderr)
    return 0


if __name__ == "__main__":
    sys.exit(main())
