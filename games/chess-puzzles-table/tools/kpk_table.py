"""Solve every king-and-pawn against king position and write assets/endings/kpk.bin.

White has the pawn; the game mirrors the board when Black has it. A white win means the pawn
becomes a queen (or rook) that cannot be taken at once and does not stalemate.

One byte per position (see index()), 393,216 in all, packed with zlib:
  0        not a win (a draw, or an impossible position)
  1..254   a win: number of plies until the pawn has safely promoted, with best play by both
The table is worked out backwards from the promotions, so a win always has a shorter win
behind it. tests/test_endings.gd checks each entry against its own moves in Godot.

Usage: python3 tools/kpk_table.py          write the table and print the totals
"""
from __future__ import annotations

import sys
import zlib
from pathlib import Path

OUT = Path(__file__).resolve().parents[1] / "assets" / "endings" / "kpk.bin"
SIZE = 2 * 48 * 64 * 64

KING = [[(r + dr) * 8 + f + df for dr in (-1, 0, 1) for df in (-1, 0, 1)
         if (dr or df) and 0 <= r + dr < 8 and 0 <= f + df < 8]
        for r in range(8) for f in range(8)]
KSET = [set(k) for k in KING]
PAWN_HITS = [{s + d for d, ok in ((7, s % 8 > 0), (9, s % 8 < 7)) if ok and s + d < 64} for s in range(64)]


def index(white_to_move: bool, wk: int, pawn: int, bk: int) -> int:
    return ((0 if white_to_move else 1) * 48 + pawn - 8) * 4096 + wk * 64 + bk


def valid(wtm: bool, wk: int, p: int, bk: int) -> bool:
    if wk == bk or wk == p or bk == p or bk in KSET[wk]:
        return False
    return not (wtm and bk in PAWN_HITS[p])


def slider_hits(sq: int, target: int, blockers: set[int], rook_only: bool) -> bool:
    f, r, tf, tr = sq % 8, sq // 8, target % 8, target // 8
    df, dr = tf - f, tr - r
    if not (df == 0 or dr == 0 or (not rook_only and abs(df) == abs(dr))) or sq == target:
        return False
    step = (dr > 0) - (dr < 0), (df > 0) - (df < 0)
    r, f = r + step[0], f + step[1]
    while (r, f) != (tr, tf):
        if r * 8 + f in blockers:
            return False
        r, f = r + step[0], f + step[1]
    return True


def promotes(wk: int, to: int, bk: int, rook: bool) -> bool:
    """The new piece on `to` cannot be taken and Black is not stalemated."""
    if to in KSET[bk] and to not in KSET[wk]:
        return False
    check = slider_hits(to, bk, {wk}, rook)
    free = any(k not in KSET[wk] and k != to and not slider_hits(to, k, {wk}, rook) for k in KING[bk])
    return check or free


def white_moves(wk: int, p: int, bk: int):
    for k in KING[wk]:
        if k != p and k not in KSET[bk] and k != bk:
            yield k, p
    if p < 48 and p + 8 not in (wk, bk):
        yield wk, p + 8
        if p < 16 and p + 16 not in (wk, bk):
            yield wk, p + 16


def black_moves(wk: int, p: int, bk: int):
    """Squares the black king may go to; the pawn's square is included when it may be taken."""
    for k in KING[bk]:
        if k in KSET[wk] or k == wk or k in PAWN_HITS[p]:
            continue
        yield k


def solve(rook_too: bool = True) -> bytearray:
    table = bytearray(SIZE)
    todo_w, todo_b = [], []
    for p in range(8, 56):
        for wk in range(64):
            for bk in range(64):
                if valid(True, wk, p, bk):
                    if p >= 48 and p + 8 not in (wk, bk) and (
                            promotes(wk, p + 8, bk, False) or (rook_too and promotes(wk, p + 8, bk, True))):
                        table[index(True, wk, p, bk)] = 1
                    else:
                        todo_w.append((index(True, wk, p, bk), [index(False, a, b, bk) for a, b in white_moves(wk, p, bk)]))
                if valid(False, wk, p, bk):
                    ks = list(black_moves(wk, p, bk))
                    if ks and p not in ks:
                        todo_b.append((index(False, wk, p, bk), [index(True, wk, p, k) for k in ks]))
    ply = 1
    while True:
        ply += 1
        todo, wins, left = (todo_b if ply % 2 == 0 else todo_w), [], []
        for item in todo:
            i, kids = item
            hit = all(table[k] for k in kids) if ply % 2 == 0 else any(table[k] for k in kids)
            (wins if hit else left).append(item)
        for i, _ in wins:
            table[i] = ply
        if ply % 2 == 0:
            todo_b = left
        else:
            todo_w = left
        if not wins and ply > 4:
            if getattr(solve, "quiet", False):
                break
            solve.quiet = True
        else:
            solve.quiet = False
    return table


def main() -> int:
    table = solve()
    queen_only = solve(False)
    differ = sum(1 for a, b in zip(table, queen_only) if bool(a) != bool(b))
    half = [i for i in range(SIZE) if table[i] and ((i // 4096) % 48) % 8 < 4]
    print("wins, all files:", sum(1 for b in table if b), "| files a-d:", len(half), "| longest:", max(table))
    print("positions that need a rook:", differ, "| slower without it:", sum(1 for a, b in zip(table, queen_only) if a != b))
    OUT.parent.mkdir(parents=True, exist_ok=True)
    OUT.write_bytes(zlib.compress(bytes(table), 9))
    print("wrote", OUT, OUT.stat().st_size, "bytes for", len(table), "positions")
    return 0


if __name__ == "__main__":
    sys.exit(main())
