#!/usr/bin/env python3
"""Make the 60 small Go positions in scripts/problems.gd (six chapters of ten).

Standard library only. Seeded: the same seed gives the same list (one random.Random per
candidate seed, results merged in seed order). Board rules are those of DESIGN.md
"Rules as built": 9x9, p = row*9 + col, black first, suicide illegal, positional superko.

Chapters (black moves first in every position):
  0 take in 1 move, 1 take in 2 (not in 1), 3 take in 3 (not in 2): the marked white group.
  2 save: the marked black group cannot be taken by white within 2 white moves after
    exactly one black first move.
  4 two eyes / 5 one eye: play only inside a region of at most 7 empty points; walls have
    outside breaths and are never capturable.

Proof: exhaustive minimax over the whole board (chapters 0-3, 2 and 3 with pruning that is
sound: a black node with K moves left fails if the marked group has more than K breaths; a
single white move cannot take a group with 2 or more breaths). Each position is solved
under positional superko and under no repetition rule; only positions whose winners agree
are kept.

Run from the game folder:
    python3 tools/make_problems.py            # print a summary
    python3 tools/make_problems.py --write    # replace the block in scripts/problems.gd
"""
import argparse
import multiprocessing as mp
import random
import re
import sys
import time
from pathlib import Path

EMPTY, BLACK, WHITE = 0, 1, 2
PASS = 81
SEED = 20261226
PER_CHAPTER = 10
CHAPTERS = ["First steps", "Two moves", "Save", "Three moves", "Two eyes", "One eye"]
WORKERS = 6
NODE_LIMIT = 300000
MARK_BEGIN = "# BEGIN GENERATED PROBLEMS (tools/make_problems.py)"
MARK_END = "# END GENERATED PROBLEMS"


class Budget(Exception):
    pass


NB = []
for _p in range(81):
    _r, _c = divmod(_p, 9)
    NB.append([rr * 9 + cc for rr, cc in ((_r - 1, _c), (_r + 1, _c), (_r, _c - 1), (_r, _c + 1))
               if 0 <= rr < 9 and 0 <= cc < 9])


def _syms():
    out = []
    for flip in (0, 1):
        for rot in range(4):
            perm = []
            for p in range(81):
                r, c = divmod(p, 9)
                if flip:
                    c = 8 - c
                for _ in range(rot):
                    r, c = c, 8 - r
                perm.append(r * 9 + c)
            out.append(perm)
    return out


SYMS = _syms()


def group(b, p):
    col = b[p]
    stones = [p]
    seen = {p}
    breaths = set()
    stack = [p]
    while stack:
        q = stack.pop()
        for n in NB[q]:
            v = b[n]
            if v == EMPTY:
                breaths.add(n)
            elif v == col and n not in seen:
                seen.add(n)
                stones.append(n)
                stack.append(n)
    return stones, breaths


def play(b, color, p, hist, ko):
    """Board after the move, or None if illegal. Passes are never illegal or repeats."""
    if p == PASS:
        return b
    if b[p] != EMPTY:
        return None
    nb = list(b)
    nb[p] = color
    opp = 3 - color
    for n in NB[p]:
        if nb[n] == opp:
            st, br = group(nb, n)
            if not br:
                for s in st:
                    nb[s] = EMPTY
    _, br = group(nb, p)
    if not br:
        return None
    t = tuple(nb)
    if ko == "superko" and t in hist:
        return None
    return t


def add_hist(hist, t, ko):
    return hist | {t} if ko == "superko" else hist


class Game:
    """One position: marked group, the points play may use, and the ko rule."""

    def __init__(self, board, mark, pts, ko):
        self.mark = mark
        self.tgt = board[mark]
        self.pts = sorted(pts, key=lambda q: (min(abs(q // 9 - mark // 9) + abs(q % 9 - mark % 9), 99), q))
        self.ko = ko
        self.nodes = 0

    def moves(self, b, color, hist):
        out = []
        for p in self.pts:
            if b[p] == EMPTY:
                t = play(b, color, p, hist, self.ko)
                if t is not None:
                    out.append((p, t))
        out.append((PASS, b))
        return out

    def tick(self):
        self.nodes += 1
        if self.nodes > NODE_LIMIT:
            raise Budget()

    # Black has K moves (its own), white moves in between. True if black takes the mark group.
    def take(self, b, turn, K, hist):
        self.tick()
        if b[self.mark] != self.tgt:
            return True
        if K <= 0:
            return False
        if turn == BLACK:
            _, br = group(b, self.mark)
            if len(br) > K:
                return False
            if K == 1:
                for p in sorted(br):
                    t = play(b, BLACK, p, hist, self.ko)
                    if t is not None and t[self.mark] != self.tgt:
                        return True
                return False
            for p, t in self.moves(b, BLACK, hist):
                if self.take(t, WHITE, K - 1, add_hist(hist, t, self.ko)):
                    return True
            return False
        # white to move
        for p, t in self.moves(b, WHITE, hist):
            if not self.take(t, BLACK, K, add_hist(hist, t, self.ko)):
                return False
        return True

    # Black's marked group (black to be taken) with white to move and W white moves left.
    def save_take(self, b, turn, W, hist):
        self.tick()
        if b[self.mark] != self.tgt:
            return True
        if W <= 0:
            return False
        if turn == WHITE:
            if W == 1:
                _, br = group(b, self.mark)
                if len(br) != 1:
                    return False
                p = next(iter(br))
                t = play(b, WHITE, p, hist, self.ko)
                return t is not None and t[self.mark] != self.tgt
            for p, t in self.moves(b, WHITE, hist):
                if self.save_take(t, BLACK, W - 1, add_hist(hist, t, self.ko)):
                    return True
            return False
        for p, t in self.moves(b, BLACK, hist):
            if not self.save_take(t, WHITE, W, add_hist(hist, t, self.ko)):
                return False
        return True

    # Region game. attacker moves first in the sense of the caller; passes end the game after
    # two in a row. Returns True (mark taken), False (alive at the end), None (unknown).
    def outcome(self, b, attacker, turn, passes, depth, hist):
        self.tick()
        if b[self.mark] != self.tgt:
            return True
        if passes >= 2:
            return False
        if depth == 0:
            return None
        unknown = False
        for p, t in self.moves(b, turn, hist):
            np_ = passes + 1 if p == PASS else 0
            r = self.outcome(t, attacker, 3 - turn, np_, depth - 1, add_hist(hist, t, self.ko))
            if turn == attacker:
                if r is True:
                    return True
            elif r is False:
                return False
            if r is None:
                unknown = True
        if turn == attacker:
            return None if unknown else False
        return None if unknown else True


def stones_of(b, color):
    return sorted(p for p in range(81) if b[p] == color)


def board_from(black, white):
    b = [EMPTY] * 81
    for p in black:
        b[p] = BLACK
    for p in white:
        b[p] = WHITE
    return tuple(b)


def all_groups_breathe(b):
    seen = set()
    for p in range(81):
        if b[p] and p not in seen:
            st, br = group(b, p)
            seen.update(st)
            if not br:
                return False
    return True


def canon(black, white, mark, n, region):
    best = None
    for s in SYMS:
        key = (tuple(sorted(s[p] for p in black)), tuple(sorted(s[p] for p in white)), s[mark], n,
               tuple(sorted(s[p] for p in region)))
        if best is None or key < best:
            best = key
    return best


# ── per chapter checks ───────────────────────────────────────────────────────

def winners_take(black, white, mark, n, ko, stop=2):
    """Black first moves (points or PASS) that take the marked white group by black's n-th move."""
    b = board_from(black, white)
    g = Game(b, mark, range(81), ko)
    hist = frozenset([b]) if ko == "superko" else frozenset()
    win = []
    for p, t in g.moves(b, BLACK, hist):
        if g.take(t, WHITE, n - 1, add_hist(hist, t, ko)):
            win.append(p)
            if len(win) >= stop:
                break
    return win, g.nodes


def check_take(black, white, mark, n, ko):
    win, _ = winners_take(black, white, mark, n, ko)
    if len(win) != 1 or PASS in win:
        return None
    if n > 1:
        b = board_from(black, white)
        g = Game(b, mark, range(81), ko)
        hist = frozenset([b]) if ko == "superko" else frozenset()
        if g.take(b, BLACK, n - 1, hist):
            return None
    return win[0]


def winners_save(black, white, mark, ko, stop=2):
    b = board_from(black, white)
    g = Game(b, mark, range(81), ko)
    hist = frozenset([b]) if ko == "superko" else frozenset()
    win = []
    for p, t in g.moves(b, BLACK, hist):
        if not g.save_take(t, WHITE, 2, add_hist(hist, t, ko)):
            win.append(p)
            if len(win) >= stop:
                break
    return win, g.nodes


def winners_region(black, white, mark, region, ko, tgt_is_black, stop=2):
    """Black first moves that decide the marked group's fate inside the region.
    None if any line is undecided within the depth limit."""
    b = board_from(black, white)
    g = Game(b, mark, region, ko)
    hist = frozenset([b]) if ko == "superko" else frozenset()
    attacker = WHITE if tgt_is_black else BLACK
    win = []
    for p, t in g.moves(b, BLACK, hist):
        passes = 1 if p == PASS else 0
        r = g.outcome(t, attacker, WHITE, passes, 40, add_hist(hist, t, ko))
        if r is None:
            return None, g.nodes
        good = (r is False) if tgt_is_black else (r is True)
        if good:
            win.append(p)
            if len(win) >= stop:
                break
    return win, g.nodes


# ── generation ───────────────────────────────────────────────────────────────

def anchor(rng, kind):
    if kind == "corner":
        r, c = rng.randrange(0, 3), rng.randrange(0, 3)
        if rng.random() < 0.5:
            c = 8 - c
        if rng.random() < 0.5:
            r = 8 - r
    elif kind == "side":
        r, c = rng.randrange(0, 3), rng.randrange(2, 7)
        k = rng.randrange(4)
        if k == 1:
            r, c = c, r
        elif k == 2:
            r, c = 8 - r, c
        elif k == 3:
            r, c = c, 8 - r
    else:
        r, c = rng.randrange(2, 7), rng.randrange(2, 7)
    return r * 9 + c


def grow(rng, start, size, forbid):
    cells = {start}
    while len(cells) < size:
        frontier = [n for q in cells for n in NB[q] if n not in cells and n not in forbid]
        if not frontier:
            break
        cells.add(rng.choice(frontier))
    return cells


def sym_pos(c, k):
    """Apply symmetry k to a position dict (stones, mark, region)."""
    s = SYMS[k]
    out = dict(c)
    out["black"] = sorted(s[p] for p in c["black"])
    out["white"] = sorted(s[p] for p in c["white"])
    out["mark"] = s[c["mark"]]
    out["region"] = sorted(s[p] for p in c["region"])
    return out


def gen_first(rng, theme):
    """Chapter 0 templates: one marked white group; black takes at its single breath.
    Variety comes from the random placement and the random symmetry applied by the caller."""
    g = set()
    breath = None
    if theme == "centre_up":
        m = {40}
        breath = 31
    elif theme == "centre":
        m = {rng.choice([31, 39, 40, 41, 49, 30, 32, 38, 42, 48, 50])}
    elif theme == "side":
        m = {rng.randrange(1, 8)}
    elif theme == "corner":
        m = {0}
    elif theme == "pair":
        a = rng.choice([p for p in range(81) if 2 <= p // 9 <= 6 and 2 <= p % 9 <= 6])
        m = {a, a + 1}
    elif theme == "chain":
        a = rng.choice([p for p in range(81) if 2 <= p // 9 <= 6 and 2 <= p % 9 <= 6])
        m = {a, a + 1, a + 2}
    elif theme == "two":
        p1 = rng.choice([p for p in range(81) if 2 <= p // 9 <= 6 and 2 <= p % 9 <= 6])
        breath = rng.choice(NB[p1])
        others = [n for n in NB[breath] if n != p1]
        m = {p1}
        g = {rng.choice(others)}
    elif theme == "nobreath":
        # white ring around 40 with 49 open; the only breath is 40, whose other neighbours are
        # all occupied, so the taking stone has no empty point before it captures
        m = {30, 31, 32, 39, 41}
        breath = 40
    else:
        m = grow(rng, anchor(rng, rng.choice(["corner", "side", "middle"])), rng.randrange(1, 4), set())
    m = set(m)
    stones_white = m | g
    libs = sorted({n for q in stones_white for n in NB[q] if n not in stones_white})
    if breath is None:
        if not libs:
            return None
        breath = libs[rng.randrange(len(libs))]
    if theme == "centre_up":
        if breath not in {31, 39, 41, 49}:
            return None
    if breath not in libs:
        return None
    black = {q for q in libs if q != breath}
    if theme == "nobreath":
        black.add(49)
    board = board_from(sorted(black), sorted(stones_white))
    if not all_groups_breathe(board):
        return None
    return dict(black=sorted(black), white=sorted(stones_white), mark=min(m), n=1, region=[],
                chapter=0, theme=theme)


def gen_take_or_save(rng, ch):
    """Random position: a marked group (colour per chapter), surrounded to some breath count,
    plus a few extra stones near it. Black moves first."""
    tgt = BLACK if ch == 2 else WHITE
    att = 3 - tgt
    kind = rng.choice(["corner", "side", "middle", "middle"])
    a = anchor(rng, kind)
    size = rng.choice([1, 2, 2, 3, 3, 4])
    m = grow(rng, a, size, set())
    libs = sorted({n for q in m for n in NB[q] if n not in m})
    breaths = rng.choice({1: [1], 2: [2], 3: [2, 3]}[ch] if ch in (1, 2, 3) else [1])
    if ch == 2:
        breaths = rng.choice([2, 3])
    if len(libs) < breaths:
        return None
    rng.shuffle(libs)
    keep = set(libs[:breaths])
    surround = [q for q in libs if q not in keep]
    extra_n = rng.randrange(0, 6)
    stones = {q: att for q in surround}
    for q in m:
        stones[q] = tgt
    for _ in range(extra_n):
        near = [q for q in grow(rng, a, rng.randrange(3, 14), set()) if q not in stones]
        if not near:
            continue
        q = rng.choice(near)
        stones[q] = rng.choice([BLACK, WHITE])
    black = sorted(q for q, v in stones.items() if v == BLACK)
    white = sorted(q for q, v in stones.items() if v == WHITE)
    b = board_from(black, white)
    if not all_groups_breathe(b):
        return None
    if len(black) + len(white) > 16 or len(black) + len(white) < 3:
        return None
    mark = min(m)
    return dict(black=black, white=white, mark=mark, n={0: 1, 1: 2, 2: 0, 3: 3}[ch],
                region=[], chapter=ch)


def gen_region(rng, ch):
    """Enclosed group with a region of 2 to 7 empty points; walls have breaths outside."""
    tgt = BLACK if ch == 4 else WHITE
    att = 3 - tgt
    kind = rng.choice(["corner", "side"])
    a = anchor(rng, kind)
    size = rng.randrange(6, 12)
    S = grow(rng, a, size, set())
    if len(S) < 6:
        return None
    cells = sorted(S)
    rng.shuffle(cells)
    R = set(cells[:rng.randrange(2, 6)])
    M = S - R
    if not M or len(R) > 7 or len(R) < 2:
        return None
    if not all(any(n in R for n in NB[q]) for q in R):
        return None
    st, _ = group(board_from(sorted(M), []), min(M))
    if set(st) != M:
        return None
    walls = sorted({n for q in S for n in NB[q] if n not in S})
    if not walls:
        return None
    stones = {q: tgt for q in M}
    for q in walls:
        stones[q] = att
    black = sorted(q for q, v in stones.items() if v == BLACK)
    white = sorted(q for q, v in stones.items() if v == WHITE)
    b = board_from(black, white)
    if not all_groups_breathe(b):
        return None
    outside = set(range(81)) - S
    for w in walls:
        _, br = group(b, w)
        if not (br & outside):
            return None
    mark = min(M)
    return dict(black=black, white=white, mark=mark, n=0, region=sorted(R), chapter=ch)


def evaluate(c):
    """Return the position dict with its single answer, or None. Both ko rules must agree."""
    ch = c["chapter"]
    black, white, mark, region = c["black"], c["white"], c["mark"], c["region"]
    answers = []
    try:
        for ko in ("superko", "none"):
            if ch in (0, 1, 3):
                w = check_take(black, white, mark, c["n"], ko)
            elif ch == 2:
                win, _ = winners_save(black, white, mark, ko)
                w = win[0] if len(win) == 1 and PASS not in win else None
            else:
                win, _ = winners_region(black, white, mark, region, ko, ch == 4)
                w = win[0] if win is not None and len(win) == 1 and win[0] != PASS else None
            if w is None:
                return None
            answers.append(w)
    except Budget:
        return None
    if answers[0] != answers[1]:
        return None
    return dict(c, answer=answers[0])


def prune(c):
    """Remove stones whose removal leaves the single answer unchanged (walls and the marked
    group are kept)."""
    ch = c["chapter"]
    keep_black = set(c["black"])
    keep_white = set(c["white"])
    st, _ = group(board_from(c["black"], c["white"]), c["mark"])
    mark_group = set(st)
    cur = c
    for owner in ("black", "white"):
        for q in sorted(cur[owner]):
            if q in mark_group:
                continue
            if ch in (4, 5) and (owner != ("black" if ch == 4 else "white")):
                # walls of chapters 4 and 5
                continue
            trial = dict(cur)
            trial[owner] = [x for x in cur[owner] if x != q]
            if not all_groups_breathe(board_from(trial["black"], trial["white"])):
                continue
            r = evaluate(trial)
            if r is not None and r["answer"] == cur["answer"]:
                cur = r
    return cur


def candidate(seed_idx):
    ch = seed_idx % 6
    rng = random.Random(SEED * 1000 + seed_idx)
    t0 = time.time()
    if ch == 0:
        themes = ["centre", "side", "corner", "pair", "chain", "two", "nobreath", "random"]
        theme = "centre_up" if seed_idx == 0 else themes[(seed_idx // 6) % len(themes)]
        for _ in range(40):
            c = gen_first(rng, theme)
            if c is None:
                continue
            if theme != "centre_up":
                c = sym_pos(c, rng.randrange(8))
            r = evaluate(c)
            if r is not None:
                return dict(prune(r), seed=seed_idx, secs=time.time() - t0)
        return None
    tries = 400 if ch in (4, 5) else 60
    for _ in range(tries):
        c = gen_region(rng, ch) if ch in (4, 5) else gen_take_or_save(rng, ch)
        if c is None:
            continue
        r = evaluate(c)
        if r is not None:
            return dict(prune(r), seed=seed_idx, secs=time.time() - t0)
    return None


def theme_of(c):
    """Label chapter 0 positions by shape (for picking a spread)."""
    st, _ = group(board_from(c["black"], c["white"]), c["mark"])
    size = len(st)
    r, col = divmod(c["mark"], 9)
    edge = r in (0, 8) or col in (0, 8)
    corner = r in (0, 8) and col in (0, 8)
    if size == 1:
        if corner:
            return "corner"
        return "side" if edge else "centre"
    if size == 2:
        return "pair"
    return "chain"


def tempting(c):
    """Non-winning black first moves that touch the marked group (they look like threats)."""
    b = board_from(c["black"], c["white"])
    st, _ = group(b, c["mark"])
    touch = set(st)
    n = 0
    for p in range(81):
        if p in touch or b[p] != EMPTY:
            continue
        if not any(q in touch for q in NB[p]):
            continue
        if p == c["answer"]:
            continue
        if play(b, BLACK, p, frozenset([b]), "superko") is not None:
            n += 1
    return n


def similar(a, b):
    """Near-copies: same answer and either the same marked point or most stones in common."""
    if a["answer"] != b["answer"]:
        return False
    if a["mark"] == b["mark"]:
        return True
    A = set(a["black"]) | set(a["white"])
    B = set(b["black"]) | set(b["white"])
    return len(A & B) >= 0.75 * max(len(A), len(B))


def select(pool, ch):
    """Distinct positions (under the 8 symmetries and not near-copies); chapter 0 spread over
    its themes."""
    chosen, seen = [], set()
    for c in pool:
        key = canon(c["black"], c["white"], c["mark"], c["n"] if ch < 4 else 0, c["region"])
        if key in seen or any(similar(c, d) for d in chosen):
            continue
        seen.add(key)
        chosen.append(c)
    if ch == 0:
        # position 0 is the centre stone with its last breath above it (the first thing a new
        # player sees). At most three single white stones in chapter 0; the rest are pairs,
        # chains, two groups or the breathless point.
        def single(c):
            return len(c["white"]) == 1

        first = [c for c in chosen if c.get("theme") == "centre_up"][:1]
        picked = list(first)
        singles = sum(1 for c in picked if single(c))
        used = {id(c) for c in picked}
        for want in ["side", "corner", "pair", "chain", "two", "nobreath"]:
            for c in chosen:
                if c.get("theme") != want or id(c) in used:
                    continue
                if single(c) and singles >= 3:
                    continue
                picked.append(c)
                used.add(id(c))
                singles += 1 if single(c) else 0
                break
        for c in chosen:
            if len(picked) >= PER_CHAPTER:
                break
            if id(c) in used or (single(c) and singles >= 3):
                continue
            picked.append(c)
            used.add(id(c))
            singles += 1 if single(c) else 0
        for c in picked:
            c["tempt"] = tempting(c)
            c["stones"] = len(c["black"]) + len(c["white"])
        rest = sorted(picked[1:], key=lambda c: (c["tempt"], c["stones"], c["seed"]))
        return (first + rest)[:PER_CHAPTER]
    for c in chosen:
        c["tempt"] = tempting(c)
        c["stones"] = len(c["black"]) + len(c["white"])
    chosen.sort(key=lambda c: (c["tempt"], c["stones"], c["seed"]))
    return chosen[:PER_CHAPTER]


def run(per_ch_seeds):
    pools = {ch: [] for ch in range(6)}
    with mp.Pool(WORKERS) as pool:
        for ch in range(6):
            idxs = [ch + 6 * k for k in range(per_ch_seeds)]
            for r in pool.imap(candidate, idxs):
                if r is not None:
                    pools[ch].append(r)
    out = []
    for ch in range(6):
        sel = select(pools[ch], ch)
        out.append((ch, sel, len(pools[ch])))
    return out


def fmt(c):
    fields = ['"chapter": %d' % c["chapter"], '"black": %s' % c["black"], '"white": %s' % c["white"],
              '"mark": %d' % c["mark"], '"n": %d' % c["n"]]
    if c["chapter"] >= 4:
        fields.append('"region": %s' % c["region"])
    return "\t{%s}," % ", ".join(fields)


def block(results):
    lines = [MARK_BEGIN, "const LIST := ["]
    idx = 0
    for ch, sel, _ in results:
        for c in sel:
            lines.append(fmt(c) + "  # %02d %s" % (idx, CHAPTERS[ch]))
            idx += 1
    lines.append("]")
    lines.append(MARK_END)
    return "\n".join(lines)


def render(c):
    b = set(c["black"])
    w = set(c["white"])
    m = set()
    st, _ = group(board_from(c["black"], c["white"]), c["mark"])
    m = set(st)
    rows = []
    for r in range(9):
        row = []
        for col in range(9):
            p = r * 9 + col
            if p in b:
                ch = "x" if p in m else "X"
            elif p in w:
                ch = "o" if p in m else "O"
            elif p in c["region"]:
                ch = "+"
            else:
                ch = "."
            row.append(ch)
        rows.append(" ".join(row))
    return "\n".join(rows)


def root_nodes(c):
    """Search size of the full first-move solve (the costliest call in the game)."""
    b, ch = c["black"], c["chapter"]
    if ch in (0, 1, 3):
        return winners_take(b, c["white"], c["mark"], c["n"], "superko", stop=99)[1]
    if ch == 2:
        return winners_save(b, c["white"], c["mark"], "superko", stop=99)[1]
    return winners_region(b, c["white"], c["mark"], c["region"], "superko", ch == 4, stop=99)[1]


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--write", action="store_true")
    ap.add_argument("--seeds", type=int, default=600)
    ap.add_argument("--render", default="")
    args = ap.parse_args()
    t0 = time.time()
    results = run(args.seeds)
    total = 0
    for ch, sel, pooled in results:
        print("chapter %d %s: %d accepted of %d seeds, kept %d" % (ch, CHAPTERS[ch], pooled, args.seeds, len(sel)))
        total += len(sel)
    print("total %d in %.1fs" % (total, time.time() - t0))
    for ch, sel, _ in results:
        nodes = [root_nodes(c) for c in sel]
        print("chapter %d root search nodes: max %d, mean %d" %
              (ch, max(nodes) if nodes else 0, sum(nodes) // max(1, len(nodes))))
    if args.render:
        text = []
        idx = 0
        for ch, sel, _ in results:
            for c in sel:
                text.append("#%02d chapter %d n=%d mark=%d answer=%d tempt=%d\n%s\n" %
                            (idx, ch, c["n"], c["mark"], c["answer"], c["tempt"], render(c)))
                idx += 1
        Path(args.render).write_text("\n".join(text))
    if args.write:
        path = Path(__file__).resolve().parent.parent / "scripts" / "problems.gd"
        src = path.read_text()
        pat = re.compile(re.escape(MARK_BEGIN) + r".*?" + re.escape(MARK_END), re.S)
        if not pat.search(src):
            sys.exit("markers not found in %s" % path)
        path.write_text(pat.sub(lambda _m: block(results), src))
        print("wrote", path)


if __name__ == "__main__":
    main()


# ── chapters 2 and 3, shape-targeted (second pass) ───────────────────────────
#
# Chapter 2 (save): the marked black group of 2 to 5 stones, 6 to 16 stones in all.
# Chapter 3 (three moves): the marked white group of 2 to 5 stones, 6 to 16 stones in all.
# Quotas are counted from features of the solved position (see features()); the greedy pick
# in select_fight() keeps them. Chapters 0, 1, 4 and 5 are not touched by this part.

FIGHT_SEEDS = 1200


def gen_fight(rng, ch):
    """A little fight: a marked group of 2 to 5 stones, its breaths, attacking stones with
    their own shape, and a loose group of the marked colour nearby (to connect to)."""
    tgt = BLACK if ch == 2 else WHITE
    att = 3 - tgt
    kind = rng.choice(["corner", "side", "middle", "middle"])
    a = anchor(rng, kind)
    m = grow(rng, a, rng.randrange(2, 6), set())
    if len(m) < 2:
        return None
    libs = sorted({n for q in m for n in NB[q] if n not in m})
    if len(libs) < 2:
        return None
    breaths = rng.choice([2, 2, 3])
    rng.shuffle(libs)
    keep = set(libs[:breaths])
    stones = {q: tgt for q in m}
    for q in libs:
        if q not in keep:
            stones[q] = att
    # attacking shape: extend the attacking stones into a small group near the keep points
    for _ in range(rng.randrange(0, 5)):
        base = [q for q, v in stones.items() if v == att]
        if not base:
            break
        near = [n for q in base for n in NB[q] if n not in stones and n not in keep]
        if near:
            stones[rng.choice(near)] = att
    # a loose group of the marked colour next to one of the breath points
    if rng.random() < 0.6 and keep:
        k0 = rng.choice(sorted(keep))
        cand = [n for n in NB[k0] if n not in stones]
        if cand:
            extra = grow(rng, rng.choice(cand), rng.randrange(1, 4), set(stones) | keep)
            for q in extra:
                stones[q] = tgt
    # some stones of either colour further away for context
    for _ in range(rng.randrange(0, 4)):
        near = [q for q in grow(rng, a, rng.randrange(3, 10), set()) if q not in stones and q not in keep]
        if near:
            stones[rng.choice(near)] = rng.choice([BLACK, WHITE])
    black = sorted(q for q, v in stones.items() if v == BLACK)
    white = sorted(q for q, v in stones.items() if v == WHITE)
    if not (6 <= len(black) + len(white) <= 16):
        return None
    b = board_from(black, white)
    if not all_groups_breathe(b):
        return None
    mark = min(m)
    return dict(black=black, white=white, mark=mark, n={2: 0, 3: 3}[ch], region=[], chapter=ch)


def features(c):
    """Shape and kind facts for a solved position (before dedupe)."""
    b = board_from(c["black"], c["white"])
    mg, _ = group(b, c["mark"])
    touch = set(mg)
    w = c["answer"]
    ch = c["chapter"]
    f = dict(msize=len(mg), total=len(c["black"]) + len(c["white"]))
    wb = play(b, BLACK, w, frozenset([b]), "superko") if w != PASS else b
    f["touches"] = w != PASS and any(q in touch for q in NB[w])
    f["captures"] = 0
    if w != PASS and wb is not None:
        f["captures"] = sum(1 for p in range(81) if b[p] == WHITE and wb[p] == EMPTY)
    f["joins"] = w != PASS and any(
        b[q] == BLACK and q not in touch for q in NB[w])
    border = lambda q: q // 9 in (0, 8) or q % 9 in (0, 8)
    f["edge"] = any(border(q) for q in touch)
    cr, cc = divmod(c["mark"], 9)
    f["place"] = ("corner" if cr in (0, 8) and cc in (0, 8) else
                  "edge" if border(c["mark"]) else "middle")
    near = set(touch) | {n for q in touch for n in NB[q]}
    t_touch = t_near = 0
    for p in range(81):
        if b[p] != EMPTY or p == w or p not in near:
            continue
        if play(b, BLACK, p, frozenset([b]), "superko") is None:
            continue
        if any(q in touch for q in NB[p]):
            t_touch += 1
        t_near += 1
    f["tempt_touch"] = t_touch   # non-winning black moves touching the marked group
    f["tempt2"] = t_near         # non-winning black moves within one point of it
    return f


def candidate_fight(seed_idx):
    ch = seed_idx % 6
    rng = random.Random(SEED * 1000 + seed_idx)
    t0 = time.time()
    for _ in range(80):
        c = gen_fight(rng, ch)
        if c is None:
            continue
        r = evaluate(c)
        if r is None:
            continue
        r = prune(r)
        if not (2 <= features(r)["msize"] <= 5 and 6 <= len(r["black"]) + len(r["white"]) <= 16):
            continue
        return dict(r, seed=seed_idx, secs=time.time() - t0, feat=features(r))
    return None


def quota_ok(c, want):
    f = c["feat"]
    ch = c["chapter"]
    if ch == 2:
        return {"take": f["captures"] > 0,
                "connect": f["captures"] == 0 and f["joins"],
                "extend": f["captures"] == 0 and not f["joins"] and f["touches"],
                "corner": f["place"] == "corner",
                "edge": f["place"] == "edge",
                "middle": f["place"] == "middle",
                "tempt": f["tempt2"] >= 2}[want]
    return {"net": not f["touches"],
            "edge": f["touches"] and f["edge"],
            "obvious": f["tempt_touch"] >= 1,
            }[want]


QUOTAS = {2: [("tempt", 4), ("take", 3), ("connect", 2), ("extend", 2), ("corner", 1), ("edge", 1),
              ("middle", 1)],
          3: [("net", 3), ("edge", 2), ("obvious", 2)]}


def select_fight(pool, ch):
    chosen, seen_keys = [], set()
    keys = lambda c: canon(c["black"], c["white"], c["mark"], c["n"], c["region"])
    for want, need in QUOTAS[ch]:
        have = sum(1 for c in chosen if quota_ok(c, want))
        for c in pool:
            if have >= need:
                break
            if c in chosen or keys(c) in seen_keys or any(similar(c, d) for d in chosen):
                continue
            if quota_ok(c, want):
                chosen.append(c)
                seen_keys.add(keys(c))
                have += 1
    for c in sorted(pool, key=lambda c: (c["feat"]["tempt2"], len(c["black"]) + len(c["white"]), c["seed"])):
        if len(chosen) >= PER_CHAPTER:
            break
        if c in chosen or keys(c) in seen_keys or any(similar(c, d) for d in chosen):
            continue
        chosen.append(c)
        seen_keys.add(keys(c))
    for c in chosen:
        c["tempt"] = tempting(c)
        c["stones"] = len(c["black"]) + len(c["white"])
    chosen = chosen[:PER_CHAPTER]
    chosen.sort(key=lambda c: (c["feat"]["tempt2"], c["stones"], c["seed"]))
    return chosen


def tempfile_dir():
    import os
    return os.environ.get("TMPDIR", "/tmp")


def splice_fight(results):
    """Replace only the chapter 2 and 3 lines of the generated block; others stay byte for byte."""
    path = Path(__file__).resolve().parent.parent / "scripts" / "problems.gd"
    src = path.read_text()
    lines = src.split("\n")
    for ch in (2, 3):
        assert len(results[ch]) == PER_CHAPTER, (ch, len(results[ch]))
    b0 = lines.index(MARK_BEGIN)
    e0 = lines.index(MARK_END)
    body = lines[b0 + 2:e0 - 1]  # entries between "const LIST := [" and "]"
    rows = [l for l in body if l.strip().startswith("{")]
    assert len(rows) == 60, len(rows)
    new_rows = []
    for i, row in enumerate(rows):
        ch = i // 10
        if ch in (2, 3):
            c = results[ch][(i % 10)]
            new_rows.append(fmt(c) + "  # %02d %s" % (i, CHAPTERS[ch]))
        else:
            new_rows.append(row)
    out = lines[:b0 + 2] + new_rows + lines[e0 - 1:]
    path.write_text("\n".join(out))
    return path


def run_fight():
    pools = {2: [], 3: []}
    with mp.Pool(WORKERS) as pool:
        for ch in (2, 3):
            idxs = [ch + 6 * k for k in range(FIGHT_SEEDS)]
            for r in pool.imap(candidate_fight, idxs, chunksize=4):
                if r is not None:
                    pools[ch].append(r)
    return {ch: select_fight(pools[ch], ch) for ch in (2, 3)}, pools


def fight_main(reuse=False):
    t0 = time.time()
    if reuse:
        import pickle
        with open(Path(tempfile_dir()) / "fight_pools.pkl", "rb") as fh:
            pools = pickle.load(fh)
        results = {ch: select_fight(pools[ch], ch) for ch in (2, 3)}
    else:
        results, pools = run_fight()
    import pickle
    with open(Path(tempfile_dir()) / "fight_pools.pkl", "wb") as fh:
        pickle.dump(pools, fh)
    for ch in (2, 3):
        print("chapter %d: pool %d, kept %d" % (ch, len(pools[ch]), len(results[ch])))
        for c in results[ch]:
            print("  #%s answer=%d feat=%s" % (c["seed"], c["answer"], c["feat"]))
    print("time %.1fs" % (time.time() - t0))
    return results
