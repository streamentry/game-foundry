#!/usr/bin/env python3
"""Bridge Isles level generator and verifier (Python 3 stdlib only, fixed seed).

Round: 180 boards (N = 180). The 60 shipped boards are kept as a base pool (BASE);
the generator adds generated boards per island band, verifies every board (exactly one
solution, mirror of games/bridge-isles/scripts/rules.gd; no two boards equal under the
eight grid symmetries or a shift), then orders the boards with schedule() and swaps out any
board that is a shifted copy of an earlier one (replace_shift_copies()):

- Ideas (L5): each board is described by idea tags computed from its data by tags().
  Board 1 has the fewest tags (islands_5 only) and each board adds at most one tag not
  seen before. Boards at INTRO_POS introduce one new idea each; the gap between
  introductions is at most 12 and the last one is at board 169 (>= N - 12).
- Breathers (L6): boards 9, 18, ..., 171 take the easiest allowed board and score below
  the mean of the four before them and below the board after them.
- Difficulty is breather_score(): 100 * solver search nodes on the whole board, plus the
  total bridges in the reference answer as a tie-break.

Writes games/bridge-isles/scripts/level_factory.gd (FIXTURES) and prints the plan.
Run from anywhere:  python3 tools/levelgen/bridge-isles.py [--check]
"""
import json
import random
import sys
import time
from pathlib import Path

SEED = 20261129
SIZE = 5  # rules.gd only accepts grid positions 0..4
TOTAL = 180
BAND_SIZES = {5: 48, 6: 48, 7: 48, 8: 36}  # islands -> boards, ascending difficulty
BAND_STARTS = {5: 1, 6: 49, 7: 97, 8: 145}
BREATHERS = tuple(range(9, TOTAL - 8, 9))  # 9, 18, ..., 171
MAX_GAP = 12

# Boards that introduce one new idea. The scheduler picks which idea each one brings
# (the easiest board that adds exactly one unseen idea). Gaps are at most MAX_GAP and the
# last introduction is at or after TOTAL - MAX_GAP.
INTRO_POS = (2, 14, 26, 38, 49, 61, 73, 85, 97, 109, 121, 133, 145, 157, 169)
IDEA_NAMES = {
    "islands_5": "five islands (the smallest map)",
    "double": "a double bridge in the answer",
    "clue_3": "an island numbered 3",
    "junction_3": "an island that can join three neighbours",
    "empty_pair": "a visible neighbour pair left unbridged",
    "islands_6": "six islands",
    "clue_4": "an island numbered 4",
    "all_double": "an answer made only of double bridges",
    "clue_5": "an island numbered 5",
    "islands_7": "seven islands",
    "junction_4": "an island that can join four neighbours",
    "clue_6": "an island numbered 6",
    "crossing": "two visible bridges that cross, so only one can be used",
    "islands_8": "eight islands",
    "clue_7": "an island numbered 7",
    "clue_8": "an island numbered 8",
}

P_TAKE_CHOICES = (0.45, 0.6, 0.8)
P_DOUBLE_CHOICES = (0.25, 0.4, 0.6, 0.85)
POOL_PER_BAND = 2500
ATTEMPT_LIMIT = 400000

FACTORY = Path(__file__).resolve().parents[2] / "games/bridge-isles/scripts/level_factory.gd"

BASE = [
    {"name": "Gull Reach","nodes": [[0,2],[0,4],[2,3],[4,2],[4,3]],"clues": [2,1,1,2,2],"edges": [[0,1],[0,3],[2,4],[3,4]],"bridges": [1,1,1,1]},
    {"name": "Kelp Point","nodes": [[2,1],[2,3],[3,0],[3,3],[4,0]],"clues": [1,2,3,3,1],"edges": [[0,1],[1,3],[2,3],[2,4]],"bridges": [1,1,2,1]},
    {"name": "Sable Ledge","nodes": [[0,2],[2,1],[2,2],[2,3],[4,3]],"clues": [1,1,3,3,2],"edges": [[0,2],[1,2],[2,3],[3,4]],"bridges": [1,1,1,2]},
    {"name": "Evening Crossing","nodes": [[0,0],[2,0],[2,2],[3,0],[3,4]],"clues": [1,4,1,4,2],"edges": [[0,1],[1,3],[1,2],[3,4]],"bridges": [1,2,1,2]},
    {"name": "Quiet Channel","nodes": [[0,2],[2,1],[2,2],[2,4],[4,4]],"clues": [1,1,4,4,2],"edges": [[0,2],[1,2],[2,3],[3,4]],"bridges": [1,1,2,2]},
    {"name": "Copper Cove","nodes": [[2,3],[3,2],[3,3],[4,0],[4,2]],"clues": [1,3,2,2,4],"edges": [[0,2],[1,2],[1,4],[3,4]],"bridges": [1,1,2,2]},
    {"name": "Pebble Rest","nodes": [[0,1],[0,4],[2,1],[2,3],[4,4]],"clues": [4,3,3,1,1],"edges": [[0,1],[0,2],[1,4],[2,3]],"bridges": [2,2,1,1]},
    {"name": "Willow Haven","nodes": [[1,1],[2,1],[2,2],[2,3],[4,2]],"clues": [2,3,4,1,2],"edges": [[0,1],[1,2],[2,3],[2,4]],"bridges": [2,1,1,2]},
    {"name": "Reed Walk","nodes": [[0,0],[2,3],[3,0],[4,0],[4,3]],"clues": [1,1,3,3,2],"edges": [[0,2],[1,4],[2,3],[3,4]],"bridges": [1,1,2,1]},
    {"name": "Sailcloth Light","nodes": [[0,1],[1,2],[1,4],[2,1],[2,4]],"clues": [2,1,3,3,3],"edges": [[0,3],[1,2],[2,4],[3,4]],"bridges": [2,1,2,1]},
    {"name": "Brine Hollow","nodes": [[1,1],[2,1],[2,3],[3,1],[3,4]],"clues": [1,4,1,4,2],"edges": [[0,1],[1,2],[1,3],[3,4]],"bridges": [1,1,2,2]},
    {"name": "Marram Bend","nodes": [[0,4],[3,1],[3,3],[3,4],[4,4]],"clues": [2,2,4,5,1],"edges": [[0,3],[1,2],[2,3],[3,4]],"bridges": [2,2,2,1]},
    {"name": "Fennel Shallows","nodes": [[0,0],[0,1],[0,2],[1,2],[1,3]],"clues": [2,4,4,4,2],"edges": [[0,1],[1,2],[2,3],[3,4]],"bridges": [2,2,2,2]},
    {"name": "Lantern Row","nodes": [[1,1],[1,2],[1,4],[2,4],[4,1]],"clues": [3,3,3,1,2],"edges": [[0,1],[0,4],[1,2],[2,3]],"bridges": [1,2,2,1]},
    {"name": "Twin Arches","nodes": [[0,2],[0,3],[1,2],[1,4],[2,2]],"clues": [3,2,5,2,2],"edges": [[0,2],[0,1],[2,4],[2,3]],"bridges": [1,2,2,2]},
    {"name": "Driftwood Bank","nodes": [[1,0],[1,2],[3,2],[4,0],[4,1]],"clues": [3,2,1,3,1],"edges": [[0,1],[0,3],[1,2],[3,4]],"bridges": [1,2,1,1]},
    {"name": "Tern Steps","nodes": [[1,0],[1,3],[2,0],[2,3],[3,0]],"clues": [2,2,2,1,1],"edges": [[0,1],[0,2],[1,3],[2,3],[2,4]],"bridges": [1,1,1,0,1]},
    {"name": "Heron Passage","nodes": [[0,3],[0,4],[1,0],[1,1],[3,0],[3,3]],"clues": [2,1,2,1,2,2],"edges": [[0,1],[0,5],[2,3],[2,4],[4,5]],"bridges": [1,1,1,1,1]},
    {"name": "Salt Terrace","nodes": [[0,1],[1,1],[1,3],[4,1],[4,2],[4,4]],"clues": [1,4,1,3,2,1],"edges": [[0,1],[1,2],[1,3],[3,4],[4,5]],"bridges": [1,1,2,1,1]},
    {"name": "Dune Mooring","nodes": [[0,0],[0,1],[1,1],[1,2],[3,1],[3,3]],"clues": [2,3,3,1,2,1],"edges": [[0,1],[1,2],[2,3],[2,4],[4,5]],"bridges": [2,1,1,1,1]},
    {"name": "Lark Meadow","nodes": [[1,2],[3,0],[3,2],[3,4],[4,1],[4,2]],"clues": [2,2,6,1,1,2],"edges": [[0,2],[1,2],[2,3],[2,5],[4,5]],"bridges": [2,2,1,1,1]},
    {"name": "Silver Mere","nodes": [[0,3],[2,0],[2,3],[3,0],[3,1],[4,0]],"clues": [1,4,3,5,2,1],"edges": [[0,2],[1,2],[1,3],[3,4],[3,5]],"bridges": [1,2,2,2,1]},
    {"name": "Amber Shoal","nodes": [[0,4],[1,4],[3,0],[3,4],[4,3],[4,4]],"clues": [1,2,2,5,2,4],"edges": [[0,1],[1,3],[2,3],[3,5],[4,5]],"bridges": [1,1,2,2,2]},
    {"name": "Ferry Landing","nodes": [[0,1],[4,0],[4,1],[4,2],[4,3],[4,4]],"clues": [2,2,6,4,3,1],"edges": [[0,2],[1,2],[2,3],[3,4],[4,5]],"bridges": [2,2,2,2,1]},
    {"name": "Foam Reach","nodes": [[0,0],[0,1],[0,4],[1,0],[1,4],[4,4]],"clues": [3,1,1,4,5,2],"edges": [[0,1],[0,3],[1,2],[2,4],[3,4],[4,5]],"bridges": [1,2,0,1,2,2]},
    {"name": "Otter Span","nodes": [[0,0],[0,4],[2,4],[3,0],[4,2],[4,4]],"clues": [2,2,2,1,1,2],"edges": [[0,1],[0,3],[1,2],[2,5],[4,5]],"bridges": [1,1,1,1,1]},
    {"name": "Anchor Lane","nodes": [[0,4],[1,0],[2,0],[2,3],[2,4],[4,3]],"clues": [1,1,3,4,2,1],"edges": [[0,4],[1,2],[2,3],[3,4],[3,5]],"bridges": [1,1,2,1,1]},
    {"name": "Moss Stones","nodes": [[0,2],[1,2],[1,3],[1,4],[3,2],[3,3]],"clues": [1,2,2,1,3,3],"edges": [[0,1],[1,2],[1,4],[2,3],[2,5],[4,5]],"bridges": [1,0,1,1,1,2]},
    {"name": "Shell Causeway","nodes": [[2,1],[2,2],[3,2],[3,3],[4,1],[4,4]],"clues": [2,2,3,2,3,2],"edges": [[0,1],[0,4],[1,2],[2,3],[4,5]],"bridges": [1,1,1,2,2]},
    {"name": "Pale Lagoon","nodes": [[0,1],[0,3],[0,4],[3,3],[4,1],[4,3]],"clues": [2,4,2,1,3,2],"edges": [[0,1],[0,4],[1,2],[1,3],[3,5],[4,5]],"bridges": [1,1,2,1,0,2]},
    {"name": "Cormorant Quay","nodes": [[0,0],[0,2],[0,4],[1,0],[4,0],[4,2]],"clues": [1,3,1,1,2,2],"edges": [[0,1],[0,3],[1,2],[1,5],[3,4],[4,5]],"bridges": [1,0,1,1,1,1]},
    {"name": "Halyard Point","nodes": [[0,3],[0,4],[2,4],[3,1],[3,2],[4,2],[4,4]],"clues": [1,3,3,1,2,2,2],"edges": [[0,1],[1,2],[2,6],[3,4],[4,5],[5,6]],"bridges": [1,2,1,1,1,1]},
    {"name": "Tidewater Ring","nodes": [[0,1],[2,1],[2,2],[3,0],[4,0],[4,1],[4,3]],"clues": [2,4,1,2,3,3,1],"edges": [[0,1],[1,2],[1,5],[3,4],[4,5],[5,6]],"bridges": [2,1,1,2,1,1]},
    {"name": "Bluebell Isle","nodes": [[0,3],[1,0],[2,0],[2,2],[3,0],[3,3],[3,4]],"clues": [1,2,5,2,2,4,2],"edges": [[0,5],[1,2],[2,3],[2,4],[4,5],[5,6]],"bridges": [1,2,2,1,1,2]},
    {"name": "Gorse Ledge","nodes": [[0,4],[1,0],[1,2],[3,4],[4,1],[4,2],[4,4]],"clues": [2,1,3,3,1,5,3],"edges": [[0,3],[1,2],[2,5],[3,6],[4,5],[5,6]],"bridges": [2,1,2,1,1,2]},
    {"name": "Rowan Inlet","nodes": [[0,0],[2,2],[3,0],[3,2],[3,3],[4,1],[4,2]],"clues": [1,1,2,4,1,1,2],"edges": [[0,2],[1,3],[2,3],[3,4],[3,6],[5,6]],"bridges": [1,1,1,1,1,1]},
    {"name": "Thrush Hollow","nodes": [[0,4],[1,1],[1,4],[3,2],[3,3],[4,3],[4,4]],"clues": [1,2,5,2,3,2,3],"edges": [[0,2],[1,2],[2,6],[3,4],[4,5],[5,6]],"bridges": [1,2,2,2,1,1]},
    {"name": "Thistle Quay","nodes": [[0,3],[0,4],[1,0],[1,3],[2,1],[2,3],[4,1]],"clues": [4,2,2,6,3,4,1],"edges": [[0,1],[0,3],[2,3],[3,5],[4,5],[4,6]],"bridges": [2,2,2,2,2,1]},
    {"name": "Last Island","nodes": [[1,4],[2,2],[3,1],[3,2],[3,3],[4,2],[4,4]],"clues": [1,2,1,6,2,2,2],"edges": [[0,6],[1,3],[2,3],[3,5],[3,4],[5,6]],"bridges": [1,2,1,1,2,1]},
    {"name": "Sea Grass","nodes": [[0,1],[0,3],[1,1],[3,0],[3,3],[3,4],[4,3]],"clues": [3,2,2,1,5,1,2],"edges": [[0,1],[0,2],[1,4],[3,4],[4,5],[4,6]],"bridges": [1,2,1,1,1,2]},
    {"name": "Juniper Cove","nodes": [[1,1],[1,3],[1,4],[2,2],[3,1],[3,2],[4,3]],"clues": [3,4,1,2,4,4,2],"edges": [[0,1],[0,4],[1,2],[1,6],[3,5],[4,5]],"bridges": [1,2,1,2,2,2]},
    {"name": "Pier Lamp","nodes": [[0,0],[0,1],[0,3],[1,0],[2,3],[2,4],[3,1]],"clues": [4,5,3,2,3,1,2],"edges": [[0,1],[0,3],[1,2],[1,6],[2,4],[4,5]],"bridges": [2,2,1,2,2,1]},
    {"name": "Harbor Entry","nodes": [[0,0],[1,0],[1,2],[2,2],[2,3],[3,0],[4,0]],"clues": [1,4,3,3,2,3,2],"edges": [[0,1],[1,5],[1,2],[2,3],[3,4],[5,6]],"bridges": [1,1,2,1,2,2]},
    {"name": "Ember Shoal","nodes": [[0,2],[1,1],[1,2],[2,1],[2,2],[2,3],[4,3]],"clues": [1,2,3,4,6,3,1],"edges": [[0,2],[1,2],[1,3],[2,4],[3,4],[4,5],[5,6]],"bridges": [1,0,2,2,2,2,1]},
    {"name": "Still Waters","nodes": [[0,0],[1,0],[1,1],[2,1],[2,2],[2,3],[4,3]],"clues": [2,3,2,2,2,2,1],"edges": [[0,1],[1,2],[2,3],[3,4],[4,5],[5,6]],"bridges": [2,1,1,1,1,1]},
    {"name": "Dusk Landing","nodes": [[0,2],[0,3],[1,0],[1,1],[2,3],[3,1],[3,2]],"clues": [2,2,2,3,1,2,2],"edges": [[0,1],[0,6],[1,4],[2,3],[3,5],[5,6]],"bridges": [1,1,1,2,1,1]},
    {"name": "Linen Sail","nodes": [[0,1],[1,0],[1,1],[1,3],[2,0],[2,1],[4,0]],"clues": [1,1,4,1,4,4,1],"edges": [[0,2],[1,2],[1,4],[2,3],[2,5],[4,5],[4,6]],"bridges": [1,0,1,1,2,2,1]},
    {"name": "Beacon Walk","nodes": [[0,0],[0,1],[0,2],[0,3],[1,1],[2,1],[2,2]],"clues": [1,3,3,1,1,1,2],"edges": [[0,1],[1,2],[1,4],[2,3],[2,6],[4,5],[5,6]],"bridges": [1,1,1,1,1,0,1]},
    {"name": "Harrow Point","nodes": [[0,2],[0,4],[1,0],[2,0],[2,2],[3,2],[4,0],[4,2]],"clues": [3,1,1,2,3,2,3,3],"edges": [[0,1],[0,4],[2,3],[3,4],[3,6],[4,5],[5,7],[6,7]],"bridges": [1,2,1,0,1,1,1,2]},
    {"name": "Cobble Walk","nodes": [[0,4],[1,4],[2,1],[2,2],[2,3],[3,0],[3,1],[3,4]],"clues": [1,3,2,3,2,2,4,3],"edges": [[0,1],[1,7],[2,3],[2,6],[3,4],[5,6],[6,7]],"bridges": [1,2,1,1,2,2,1]},
    {"name": "Paper Kite","nodes": [[1,4],[2,1],[2,4],[3,0],[3,2],[3,4],[4,0],[4,4]],"clues": [1,2,5,3,3,6,3,3],"edges": [[0,2],[1,2],[2,5],[3,4],[3,6],[4,5],[5,7],[6,7]],"bridges": [1,2,2,1,2,2,2,1]},
    {"name": "Glass Shallows","nodes": [[0,0],[0,1],[2,2],[2,3],[2,4],[3,1],[4,0],[4,3]],"clues": [2,2,1,4,2,1,2,2],"edges": [[0,1],[0,6],[1,5],[2,3],[3,4],[3,7],[6,7]],"bridges": [1,1,1,1,2,1,1]},
    {"name": "Sparrow Bend","nodes": [[0,2],[0,4],[1,0],[2,4],[3,0],[3,1],[3,2],[4,4]],"clues": [3,2,1,2,3,3,3,1],"edges": [[0,1],[0,6],[1,3],[2,4],[3,7],[4,5],[5,6]],"bridges": [1,2,1,1,1,2,1]},
    {"name": "Ivy Steps","nodes": [[0,0],[1,1],[2,0],[3,0],[3,1],[4,0],[4,3],[4,4]],"clues": [1,1,3,4,2,2,2,1],"edges": [[0,2],[1,4],[2,3],[3,4],[3,5],[5,6],[6,7]],"bridges": [1,1,2,1,1,1,1]},
    {"name": "Driftweed Rest","nodes": [[0,0],[0,1],[1,0],[1,1],[1,3],[1,4],[2,3],[3,4]],"clues": [1,1,3,5,4,2,1,1],"edges": [[0,1],[0,2],[1,3],[2,3],[3,4],[4,5],[4,6],[5,7]],"bridges": [0,1,1,2,2,1,1,1]},
    {"name": "Heath Passage","nodes": [[0,0],[0,3],[0,4],[1,0],[1,4],[3,0],[3,3],[4,3]],"clues": [1,2,4,4,3,3,2,1],"edges": [[0,1],[0,3],[1,2],[1,6],[2,4],[3,4],[3,5],[5,6],[6,7]],"bridges": [0,1,2,0,2,1,2,1,1]},
    {"name": "Nightjar Reach","nodes": [[1,2],[1,3],[2,0],[2,1],[2,2],[2,3],[3,2],[4,3]],"clues": [2,1,1,3,5,2,1,1],"edges": [[0,1],[0,4],[1,5],[2,3],[3,4],[4,5],[4,6],[5,7]],"bridges": [1,1,0,1,2,1,1,1]},
    {"name": "Breeze Row","nodes": [[1,0],[1,4],[2,0],[2,1],[2,2],[2,4],[3,1],[3,4]],"clues": [3,2,2,2,3,4,1,1],"edges": [[0,1],[0,2],[1,5],[2,3],[3,4],[3,6],[4,5],[5,7],[6,7]],"bridges": [1,2,1,0,1,1,2,1,0]},
    {"name": "Hushed Water","nodes": [[0,0],[0,2],[0,4],[2,0],[2,1],[2,4],[4,0],[4,2]],"clues": [2,5,4,3,2,2,2,2],"edges": [[0,1],[0,3],[1,2],[1,7],[2,5],[3,4],[3,6],[4,5],[6,7]],"bridges": [2,0,2,1,2,2,1,0,1]},
    {"name": "Mill Race","nodes": [[0,2],[0,3],[0,4],[1,3],[2,3],[3,0],[3,2],[3,4]],"clues": [1,2,2,2,1,1,3,2],"edges": [[0,1],[0,6],[1,2],[1,3],[2,7],[3,4],[5,6],[6,7]],"bridges": [0,1,1,1,1,1,1,1]},
]

NAME_PREFIXES = ["Alder", "Brook", "Cedar", "Dove", "Elm", "Fern", "Gannet", "Hawthorn",
                 "Kittiwake", "Linnet", "Mallow", "Osprey", "Bramble", "Chalk", "Dunlin", "Eddy"]
NAME_SUFFIXES = ["Cove", "Ledge", "Quay", "Bank", "Rest", "Point", "Shallows", "Wharf",
                 "Haven", "Lagoon", "Mere", "Steps"]


def visible(nodes, a, b):
    """Aligned, with no other island strictly between them (rules.gd valid_level)."""
    (ra, ca), (rb, cb) = nodes[a], nodes[b]
    if not (ra == rb or ca == cb):
        return False
    for i, (ri, ci) in enumerate(nodes):
        if i in (a, b):
            continue
        if ra == rb == ri and min(ca, cb) < ci < max(ca, cb):
            return False
        if ca == cb == ci and min(ra, rb) < ri < max(ra, rb):
            return False
    return True


def visible_pairs(nodes):
    n = len(nodes)
    return [[a, b] for a in range(n) for b in range(a + 1, n) if visible(nodes, a, b)]


def crosses(nodes, e, f):
    """Mirror of rules.gd edge_crosses."""
    if e == f or set(e) & set(f):
        return False
    (pr, pc), (qr, qc) = nodes[e[0]], nodes[e[1]]
    (sr, sc), (tr, tc) = nodes[f[0]], nodes[f[1]]
    if pr == qr and sc == tc:
        return min(pc, qc) < sc < max(pc, qc) and min(sr, tr) < pr < max(sr, tr)
    if pc == qc and sr == tr:
        return min(sc, tc) < pc < max(sc, tc) and min(pr, qr) < sr < max(pr, qr)
    return False


def degrees(n, edges, entries):
    deg = [0] * n
    for (a, b), s in zip(edges, entries):
        deg[a] += s
        deg[b] += s
    return deg


def connected(n, edges, entries):
    seen = set()
    stack = [0]
    while stack:
        cur = stack.pop()
        if cur in seen:
            continue
        seen.add(cur)
        for (a, b), s in zip(edges, entries):
            if s == 0:
                continue
            if a == cur and b not in seen:
                stack.append(b)
            if b == cur and a not in seen:
                stack.append(a)
    return len(seen) == n


def no_crossing(nodes, edges, entries):
    used = [i for i, s in enumerate(entries) if s > 0]
    for x in range(len(used)):
        for y in range(x + 1, len(used)):
            if crosses(nodes, edges[used[x]], edges[used[y]]):
                return False
    return True


def complete(nodes, clues, edges, entries):
    if not no_crossing(nodes, edges, entries):
        return False
    return degrees(len(nodes), edges, entries) == clues and connected(len(nodes), edges, entries)


def valid_level(nodes, clues, edges):
    if not (5 <= len(nodes) <= 8) or len(clues) != len(nodes) or not edges:
        return False
    if len({tuple(p) for p in nodes}) != len(nodes):
        return False
    if any(not (0 <= r < SIZE and 0 <= c < SIZE) for r, c in nodes):
        return False
    if any(not (1 <= k <= 8) for k in clues):
        return False
    seen = set()
    for a, b in edges:
        if not (0 <= a < b < len(nodes)) or (a, b) in seen:
            return False
        if not visible(nodes, a, b):
            return False
        seen.add((a, b))
    return True


def count_solutions(nodes, clues, edges, limit=2):
    """Mirror of rules.gd count_solutions / _search (exhaustive, strengths 0..2)."""
    n, m = len(nodes), len(edges)
    entries = [0] * m
    found = [0]

    def search(k):
        if found[0] >= limit:
            return
        deg = degrees(n, edges, entries)
        for node in range(n):
            if deg[node] > clues[node]:
                return
            remaining = sum(2 for j in range(k, m) if node in edges[j])
            if deg[node] + remaining < clues[node]:
                return
        if k == m:
            if complete(nodes, clues, edges, entries):
                found[0] += 1
            return
        for s in range(3):
            entries[k] = s
            if s == 0 or no_crossing(nodes, edges, entries):
                search(k + 1)
                if found[0] >= limit:
                    break
        entries[k] = 0

    if not valid_level(nodes, clues, edges):
        return 0
    search(0)
    return found[0]


SYMMETRIES = [
    lambda r, c: (r, c), lambda r, c: (SIZE - 1 - r, c), lambda r, c: (r, SIZE - 1 - c),
    lambda r, c: (SIZE - 1 - r, SIZE - 1 - c), lambda r, c: (c, r),
    lambda r, c: (SIZE - 1 - c, r), lambda r, c: (c, SIZE - 1 - r),
    lambda r, c: (SIZE - 1 - c, SIZE - 1 - r),
]


def symmetry_key(nodes, clues):
    """Smallest encoding of the board over the eight grid symmetries (no shifts).

    Only the pool builder uses it, so the seeded pools, and with them every shipped board,
    rebuild exactly. Shifted copies are caught afterwards by canonical()."""
    best = None
    for f in SYMMETRIES:
        mapped = [f(r, c) for r, c in nodes]
        key = tuple(sorted((mapped[i], clues[i]) for i in range(len(nodes))))
        if best is None or key < best:
            best = key
    return best


def canonical(nodes, clues):
    """Smallest encoding of the board over the eight grid symmetries and every shift.

    Each mapped board is moved to touch row 0 and column 0 before encoding, so a board
    that is another board moved across the grid gets the same key."""
    best = None
    for f in SYMMETRIES:
        mapped = [f(r, c) for r, c in nodes]
        top = min(r for r, _ in mapped)
        left = min(c for _, c in mapped)
        mapped = [(r - top, c - left) for r, c in mapped]
        key = tuple(sorted((mapped[i], clues[i]) for i in range(len(nodes))))
        if best is None or key < best:
            best = key
    return best


def random_solution(rng, nodes, vis, p_take, p_double):
    """Random non-crossing bridge set where every island is used and all are connected."""
    for _ in range(60):
        strengths = [0] * len(vis)
        used = []
        for k in rng.sample(range(len(vis)), len(vis)):
            if rng.random() >= p_take:
                continue
            if any(crosses(nodes, vis[k], vis[j]) for j in used):
                continue
            strengths[k] = 2 if rng.random() < p_double else 1
            used.append(k)
        deg = degrees(len(nodes), vis, strengths)
        if min(deg) >= 1 and connected(len(nodes), vis, strengths):
            return strengths
    return None


def solver_effort(nodes, clues, edges):
    """Search nodes the exhaustive solver visits on the whole board, with no early stop.

    Same recursion as count_solutions(), mirrored by Rules._search in rules.gd: one node
    per call, pruned before the edge index is checked.
    """
    n, m = len(nodes), len(edges)
    entries = [0] * m
    visited = [0]

    def search(k):
        visited[0] += 1
        deg = degrees(n, edges, entries)
        for node in range(n):
            if deg[node] > clues[node]:
                return
            remaining = sum(2 for j in range(k, m) if node in edges[j])
            if deg[node] + remaining < clues[node]:
                return
        if k == m:
            return
        for s in range(3):
            entries[k] = s
            if s == 0 or no_crossing(nodes, edges, entries):
                search(k + 1)
        entries[k] = 0

    search(0)
    return visited[0]


def breather_score(level):
    """Difficulty for ordering: 100 * solver nodes + total bridges in the reference answer."""
    return 100 * solver_effort(level["nodes"], level["clues"], level["edges"]) + sum(level["bridges"])


def tags(level):
    """Idea tags a board uses, computed from its data (mirrored by level_plan.gd ideas_in)."""
    nodes, clues, edges, bridges = level["nodes"], level["clues"], level["edges"], level["bridges"]
    found = {"islands_%d" % len(nodes)}
    if any(s == 2 for s in bridges):
        found.add("double")
    if all(s == 2 for s in bridges):
        found.add("all_double")
    for k in (3, 4, 5, 6, 7, 8):
        if k in clues:
            found.add("clue_%d" % k)
    deg = degrees(len(nodes), edges, [1] * len(edges))
    if max(deg) >= 3:
        found.add("junction_3")
    if max(deg) >= 4:
        found.add("junction_4")
    if any(s == 0 for s in bridges):
        found.add("empty_pair")
    for x in range(len(edges)):
        for y in range(x + 1, len(edges)):
            if crosses(nodes, edges[x], edges[y]):
                found.add("crossing")
    return found


def generate_band(rng, islands, seen_keys, pool_size=POOL_PER_BAND, key_of=symmetry_key):
    pool = []
    attempts = 0
    while len(pool) < pool_size:
        attempts += 1
        if attempts > ATTEMPT_LIMIT:
            raise SystemExit("could not build a pool for %d islands (%d found)" % (islands, len(pool)))
        cells = [(r, c) for r in range(SIZE) for c in range(SIZE)]
        nodes = [list(p) for p in sorted(rng.sample(cells, islands))]
        vis = visible_pairs(nodes)
        if len(vis) < islands - 1:
            continue
        p_take = rng.choice(P_TAKE_CHOICES)
        p_double = rng.choice(P_DOUBLE_CHOICES)
        strengths = random_solution(rng, nodes, vis, p_take, p_double)
        if strengths is None:
            continue
        clues = degrees(islands, vis, strengths)
        if any(not (1 <= k <= 8) for k in clues):
            continue
        key = key_of(nodes, clues)
        if key in seen_keys:
            continue
        if count_solutions(nodes, clues, vis, limit=2) != 1:
            continue
        seen_keys.add(key)
        pool.append({"nodes": nodes, "clues": clues, "edges": vis, "bridges": strengths})
    return pool


def verify(levels):
    names = set()
    fingerprints = set()
    keys = set()
    for index, level in enumerate(levels):
        nodes, clues, edges, bridges = level["nodes"], level["clues"], level["edges"], level["bridges"]
        assert valid_level(nodes, clues, edges), "level %d invalid" % (index + 1)
        assert complete(nodes, clues, edges, bridges), "level %d reference fails" % (index + 1)
        solutions = count_solutions(nodes, clues, edges, limit=2)
        assert solutions == 1, "level %d has %d solutions" % (index + 1, solutions)
        assert level["name"] not in names, "duplicate name %s" % level["name"]
        names.add(level["name"])
        assert 9 <= len(level["name"]) <= 16, "name length %s" % level["name"]
        fp = json.dumps([nodes, clues, edges], separators=(",", ":"))
        assert fp not in fingerprints, "level %d identical to an earlier level" % (index + 1)
        fingerprints.add(fp)
        key = canonical(nodes, clues)
        assert key not in keys, "level %d is a rotation, reflection or shift of an earlier level" % (index + 1)
        keys.add(key)
    return True


def band_of(pos):
    band = 5
    for n, start in BAND_STARTS.items():
        if pos >= start:
            band = n
    return band


def check_plan(levels):
    """Idea rules from the brief, checked on the final order (also in level_plan.gd)."""
    seen = set()
    counts = []
    schedule_new = []
    for index, level in enumerate(levels, 1):
        t = tags(level)
        counts.append(len(t))
        new = t - seen
        assert len(new) <= 1, "board %d adds %s" % (index, sorted(new))
        if index == 1:
            assert t == {"islands_5"}, "board 1 must have one idea"
        assert all(tag in IDEA_NAMES for tag in t), "board %d has an unnamed idea" % index
        if new:
            schedule_new.append((index, next(iter(new))))
        seen |= t
    assert counts[0] == min(counts), "board 1 must have the fewest ideas"
    scored = [breather_score(lv) for lv in levels]
    for p in BREATHERS:
        assert 4 * scored[p - 1] < sum(scored[p - 5:p - 1]), "breather %d not below the four before" % p
        assert scored[p - 1] < scored[p], "breather %d not below the board after" % p
    gaps = [b - a for (a, _), (b, _) in zip(schedule_new, schedule_new[1:])]
    assert schedule_new[0][0] - 1 <= MAX_GAP, "first new idea too late"
    assert all(g <= MAX_GAP for g in gaps), "gap over %d boards between new ideas" % MAX_GAP
    assert schedule_new[-1][0] >= TOTAL - MAX_GAP, "last new idea before board %d" % (TOTAL - MAX_GAP)
    return schedule_new


RAMP_RATIO = 1.25
REORDER_STEPS = 300_000
REORDER_RESTARTS = 3


def ramp_spike_count(scored):
    """Boards that are spikes: score > max(1.25 * next, next + 1), next = max of the five
    after. Same rule as tests/test_breathers.gd."""
    spikes = 0
    for i in range(len(scored) - 5):
        nxt = max(scored[i + 1:i + 6])
        if scored[i] > max(RAMP_RATIO * float(nxt), float(nxt + 1)):
            spikes += 1
    return spikes


def breather_fails(scored):
    bad = 0
    for p in BREATHERS:
        if not (4 * scored[p - 1] < sum(scored[p - 5:p - 1]) and scored[p - 1] < scored[p]):
            bad += 1
    return bad


def ramp_spike_slots(scored):
    out = []
    for i in range(len(scored) - 5):
        nxt = max(scored[i + 1:i + 6])
        if scored[i] > max(RAMP_RATIO * float(nxt), float(nxt + 1)):
            out.append(i)
    return out


def ramp_cost(scored):
    """0 only when there is no spike, every breather holds and board 1 is among the three
    easiest. Spikes also add their excess over the limit, so the search has a slope."""
    first = 1 if scored[0] > sorted(scored)[2] else 0
    excess = 0.0
    for i in range(len(scored) - 5):
        nxt = max(scored[i + 1:i + 6])
        limit = max(RAMP_RATIO * float(nxt), float(nxt + 1))
        if scored[i] > limit:
            excess += scored[i] / limit - 1.0
    return 10 * (ramp_spike_count(scored) + breather_fails(scored) + first) + 100 * excess


def reorder(levels):
    """Reorder boards inside each band (by islands); boards keep their content and names.

    Intro boards (the first board showing each idea) and board 1 keep their positions. A
    free board may only move to a position where all its ideas have arrived before it.
    Seeded annealing swaps two free positions of one band; restarts use new seeds until no
    spike, every breather holds and board 1 stays among the three easiest.
    """
    count = len(levels)
    arrival = {}
    for index, level in enumerate(levels, 1):
        for tag in tags(level):
            arrival.setdefault(tag, index)
    pinned = {1} | set(arrival.values())
    tag_sets = [tags(level) for level in levels]
    own = [breather_score(level) for level in levels]
    bands = {}
    for k in range(1, count + 1):
        if k not in pinned:
            bands.setdefault(band_of(k), []).append(k)
    movable = [slots for slots in bands.values() if len(slots) > 1]

    def allowed(index, slot):
        return all(arrival[t] < slot for t in tag_sets[index])

    def scores_of(p):
        return [own[p[k]] for k in range(count)]

    best = None
    for attempt in range(REORDER_RESTARTS):
        rng = random.Random(SEED + attempt)
        perm = list(range(count))
        cur = ramp_cost(scores_of(perm))
        temp = 5.0
        step = 0
        for step in range(REORDER_STEPS):
            if cur == 0:
                break
            slots = rng.choice(movable)
            a, b = rng.sample(slots, 2)
            ia, ib = a - 1, b - 1
            if not (allowed(perm[ia], b) and allowed(perm[ib], a)):
                continue
            perm[ia], perm[ib] = perm[ib], perm[ia]
            new = ramp_cost(scores_of(perm))
            if new <= cur or rng.random() < pow(2.718281828, -(new - cur) / temp):
                cur = new
            else:
                perm[ia], perm[ib] = perm[ib], perm[ia]
            temp = max(0.1, temp * 0.99997)
        print("reorder attempt %d: cost %.2f after %d steps" % (attempt, cur, step + 1))
        if best is None or cur < best[0]:
            best = (cur, list(perm))
        if cur == 0:
            break
    cur, perm = best
    return cur, [levels[perm[k]] for k in range(count)]


REPLACE_ROUNDS = 40
HARD_WINDOW = 5  # slots after a spike that may take a harder board

_SCORE_MEMO = {}


def memo_score(level):
    """breather_score() cached per board object (boards keep their identity while ordering)."""
    key = id(level)
    if key not in _SCORE_MEMO:
        _SCORE_MEMO[key] = breather_score(level)
    return _SCORE_MEMO[key]


def min_next_for(score):
    """Smallest next-five maximum that keeps a board of `score` from being a spike:
    score <= max(1.25 * next, next + 1)."""
    n = 0
    while max(RAMP_RATIO * float(n), float(n + 1)) < score:
        n += 1
    return n


def arrival_of(levels):
    """First 1-based board index at which each idea tag appears."""
    arrival = {}
    for index, level in enumerate(levels, 1):
        for tag in tags(level):
            arrival.setdefault(tag, index)
    return arrival


def hard_board_after(arranged, spare, spike):
    """Fix the spike at 1-based slot `spike` by putting a board hard enough for it into one of
    the five slots after it (the approved extra boards come from `spare`, the unused part of
    the generated pools). The board it displaces moves to `spare`. The donor uses only ideas
    already introduced before its slot, is from the same island band, and is the least hard
    board that still covers the spike. Pinned slots (board 1, idea introductions) and breather
    slots are never used. Returns False when no donor fits."""
    need = min_next_for(memo_score(arranged[spike - 1]))
    arrival = arrival_of(arranged)
    pinned = {1} | set(arrival.values())
    best = None
    for k in range(spike + 1, min(spike + HARD_WINDOW, len(arranged)) + 1):
        if k in pinned or k in BREATHERS:
            continue
        arrived = {tag for tag, first in arrival.items() if first < k}
        for d_idx, donor in enumerate(spare):
            if len(donor["nodes"]) != band_of(k):
                continue
            score = memo_score(donor)
            if score < need or tags(donor) - arrived:
                continue
            cand = (score, k, d_idx)
            if best is None or cand < best:
                best = cand
    if best is None:
        return False
    score, k, d_idx = best
    donor = spare.pop(d_idx)
    old = arranged[k - 1]
    donor["name"] = old.pop("name")
    arranged[k - 1] = donor
    spare.append(old)
    print("hard board: slot %d (score %d) gets a score %d board from the spare pool "
          "to cover the spike at %d (need %d)" % (k, memo_score(old), score, spike, need))
    return True


def order_levels(levels, spare):
    """Reorder; while a spike remains, bring a hard board into the five slots after it (from
    the spare pool) and reorder again. Stops when the ramp and breathers hold."""
    for round_no in range(REPLACE_ROUNDS):
        cost, arranged = reorder(levels)
        if cost == 0:
            return arranged
        scores = [memo_score(l) for l in arranged]
        spikes = ramp_spike_slots(scores)
        print("round %d: cost %.2f, spikes at %s, breather failures %d" % (
            round_no, cost, [i + 1 for i in spikes], breather_fails(scores)))
        if not spikes:
            raise SystemExit("breather failure without a spike; not repairable by replacement")
        if not hard_board_after(arranged, spare, spikes[0] + 1):
            raise SystemExit("no hard board can cover the spike at board %d" % (spikes[0] + 1))
        levels = arranged
    raise SystemExit("ramp not satisfied within %d rounds" % REPLACE_ROUNDS)


def schedule(pools):
    """Order the boards: introduction boards (INTRO_POS) take the easiest board whose only
    unseen idea is new, breathers take the easiest allowed board, other boards rise by score
    toward the band's target (5th to 95th percentile); nothing is chosen twice."""
    score_of = {id(b): breather_score(b) for n in BAND_SIZES for b in pools[n]}
    tag_of = {id(b): tags(b) for n in BAND_SIZES for b in pools[n]}
    uid = {id(b): k for k, b in enumerate(b for n in BAND_SIZES for b in pools[n])}
    ranges = {}
    for n in BAND_SIZES:
        scores = sorted(score_of[id(b)] for b in pools[n])
        ranges[n] = (scores[len(scores) // 20], scores[-1 - len(scores) // 20])
    remaining = {n: list(pools[n]) for n in BAND_SIZES}
    seen = set()
    chosen = []
    recent = None
    for pos in range(1, TOTAL + 1):
        band = band_of(pos)
        lo, hi = ranges[band]
        frac = (pos - BAND_STARTS[band]) / max(1, BAND_SIZES[band] - 1)
        target = lo + frac * (hi - lo)
        is_intro = pos in INTRO_POS
        cands = []
        for b in remaining[band]:
            t = tag_of[id(b)]
            unseen = t - seen
            if pos == 1:
                if t != {"islands_5"}:
                    continue
            elif is_intro:
                if len(unseen) != 1:
                    continue
            elif unseen:
                continue
            cands.append(b)
        if not cands:
            raise SystemExit("no board fits position %d" % pos)
        if pos - 1 in BREATHERS:
            higher = [b for b in cands if score_of[id(b)] > score_of[id(chosen[-1])]]
            if higher:
                cands = higher
        if pos == 1 or is_intro or pos in BREATHERS:
            pick = min(cands, key=lambda b: (score_of[id(b)], uid[id(b)]))
            if is_intro:
                recent = (pos, next(iter(tag_of[id(pick)] - seen)))
        else:
            near = cands
            if recent and 0 < pos - recent[0] <= 3:
                tagged = [b for b in near if recent[1] in tag_of[id(b)]]
                if tagged:
                    near = tagged
            pick = min(near, key=lambda b: (abs(score_of[id(b)] - target), uid[id(b)]))
        remaining[band] = [b for b in remaining[band] if b is not pick]
        seen |= tag_of[id(pick)]
        chosen.append(pick)
    return chosen


def replace_shift_copies(ordered, pools):
    """Swap each board that is a shifted copy of an earlier board for an unused pool board.

    The replacement has the same island count and the same idea tags (so the idea plan is
    unchanged) and the closest breather_score; check_plan() must still pass with it. Every
    other board keeps its position, so saves and level numbers stay valid."""
    used = {id(b) for b in ordered}
    keys = {}
    replaced = []
    for pos, board in enumerate(ordered, 1):
        key = canonical(board["nodes"], board["clues"])
        if key not in keys:
            keys[key] = pos
            continue
        all_keys = {canonical(b["nodes"], b["clues"]) for b in ordered}
        want_tags, want_score = tags(board), breather_score(board)
        spares = [b for b in pools[len(board["nodes"])]
                  if id(b) not in used and tags(b) == want_tags
                  and canonical(b["nodes"], b["clues"]) not in all_keys]
        spares.sort(key=lambda b: abs(breather_score(b) - want_score))
        for spare in spares:
            trial = ordered[:pos - 1] + [spare] + ordered[pos:]
            try:
                check_plan(trial)
            except AssertionError:
                continue
            ordered[pos - 1] = spare
            used.add(id(spare))
            keys[canonical(spare["nodes"], spare["clues"])] = pos
            replaced.append((pos, keys[key]))
            break
        else:
            raise SystemExit("no replacement fits board %d (shifted copy of board %d)" % (pos, keys[key]))
    return replaced


def gd_literal(value):
    return json.dumps(value, separators=(",", ":"))


def factory_text(levels):
    lines = []
    for level in levels:
        lines.append('    {"name": %s, "nodes": %s, "clues": %s, "edges": %s, "bridges": %s}'
                     % (json.dumps(level["name"]), gd_literal(level["nodes"]),
                        gd_literal(level["clues"]), gd_literal(level["edges"]),
                        gd_literal(level["bridges"])))
    body = ",\n".join(lines)
    return (
        "extends RefCounted\n"
        "## Independently authored, uniquely solved small island bridge maps (%d boards).\n"
        "## Generated and verified by tools/levelgen/bridge-isles.py; edit that tool, not FIXTURES.\n"
        "const COUNT: int = %d\n"
        "const FIXTURES: Array = [\n%s\n]\n"
        "static func make(index: int) -> Dictionary:\n"
        "    var board: Dictionary = FIXTURES[clampi(index, 0, COUNT - 1)]\n"
        "    return {\"name\": board[\"name\"], \"size\": 5, \"nodes\": board[\"nodes\"].duplicate(true),\n"
        "        \"clues\": board[\"clues\"].duplicate(true), \"edges\": board[\"edges\"].duplicate(true)}\n"
        "static func reference_bridges(index: int) -> Array:\n"
        "    return FIXTURES[clampi(index, 0, COUNT - 1)][\"bridges\"].duplicate()\n"
    ) % (len(levels), len(levels), body)


def make_names(rng, used, need):
    combos = ["%s %s" % (p, s) for p in NAME_PREFIXES for s in NAME_SUFFIXES]
    combos = [c for c in combos if 9 <= len(c) <= 16 and c not in used]
    rng.shuffle(combos)
    if len(combos) < need:
        raise SystemExit("not enough names: %d" % len(combos))
    return combos[:need]


def main(check_only=False):
    rng = random.Random(SEED)
    base = [dict(level) for level in BASE]
    seen_keys = {symmetry_key(lv["nodes"], lv["clues"]) for lv in base}
    pools = {n: [] for n in BAND_SIZES}
    for lv in base:
        pools[len(lv["nodes"])].append(lv)
    for n in BAND_SIZES:
        for lv in generate_band(rng, n, seen_keys):
            pools[n].append(lv)
    names_used = {lv["name"] for lv in base}
    ordered = schedule(pools)
    assert len(ordered) == TOTAL, len(ordered)
    unnamed = [lv for lv in ordered if "name" not in lv]
    names = make_names(random.Random(SEED + 1), names_used, len(unnamed))
    for lv, name in zip(unnamed, names):
        lv["name"] = name
    chosen_ids = {id(lv) for lv in ordered}
    spare = [lv for n in BAND_SIZES for lv in pools[n] if id(lv) not in chosen_ids]
    ordered = order_levels(ordered, spare)
    # Shifted copies are caught only after ordering, since order_levels may pull in spares.
    replaced = replace_shift_copies(ordered, pools)
    late = [lv for lv in ordered if "name" not in lv]
    taken = {lv["name"] for lv in ordered if "name" in lv} | names_used
    for lv, name in zip(late, make_names(random.Random(SEED + 2), taken, len(late))):
        lv["name"] = name
    schedule_new = check_plan(ordered)
    verify(ordered)
    if check_only:
        return 0
    FACTORY.write_text(factory_text(ordered))
    idea_of = dict(schedule_new)
    for index, level in enumerate(ordered, 1):
        total, doubles = sum(level["bridges"]), sum(1 for s in level["bridges"] if s == 2)
        print("%3d %-18s islands=%d edges=%2d bridge_total=%2d doubles=%d score=%d new=%s"
              % (index, level["name"], len(level["nodes"]), len(level["edges"]), total, doubles,
                 breather_score(level), idea_of.get(index, "")))
    for pos, earlier in replaced:
        print("replaced board %d (a shifted copy of board %d)" % (pos, earlier))
    print("wrote %s with COUNT = %d" % (FACTORY, len(ordered)))
    return 0


def shipped_boards():
    """The boards in level_factory.gd, read back from its one-line FIXTURES entries."""
    boards = []
    for line in FACTORY.read_text().splitlines():
        text = line.strip()
        if text.startswith('{"name"'):
            boards.append(json.loads(text.rstrip(",")))
    return boards


def fresh_shares(count):
    """Boards per island band, in proportion to BAND_SIZES (largest remainder)."""
    total = sum(BAND_SIZES.values())
    raw = {n: count * BAND_SIZES[n] / total for n in BAND_SIZES}
    shares = {n: int(raw[n]) for n in BAND_SIZES}
    order = sorted(BAND_SIZES, key=lambda n: raw[n] - shares[n], reverse=True)
    for n in order[:count - sum(shares.values())]:
        shares[n] += 1
    return shares


# Names for fresh boards only, given in order and skipping any shipped name.
FRESH_NAMES = [
    "Herring Hard", "Mussel Strand", "Oyster Wharf", "Lobster Pot", "Cockle Bank",
    "Samphire Mere", "Tidal Marsh", "Salt Flats", "Gull Stairs", "Pilot Quay",
    "Lighthouse Reef", "Mariner Steps", "Shoal Lantern", "Wreck Point", "Sandbar Lane",
    "Tideway Harbour",
    "Reed Causeway", "Mudflat Quay", "Brackish Pool", "Ebb Crossing", "Flood Gate",
    "Driftline Bay", "Kittiwake Ledge", "Puffin Cove", "Fulmar Rock", "Cormorant Steps",
    "Skerry Walk", "Holm Landing", "Stack Island", "Nab Reach", "Scar Crossing",
    "Sound Bridge", "Anchorage Row", "Winch Quay", "Capstan Cove", "Bollard Point",
    "Tiller Isle", "Mizzen Ledge", "Rudder Reach", "Keel Bank", "Hull Terrace",
    "Spar Crossing", "Stern Hollow", "Halyard Row", "Mooring Field", "Berth Lane",
    "Cable Reach", "Buoy Garden", "Slipway Steps", "Mill Causeway", "Dinghy Cove",
    "Anemone Bank", "Limpet Rock", "Whelk Quay", "Periwinkle Steps", "Dulse Ledge",
    "Wrack Line", "Glassy Ledge", "Pebble Causeway", "Moorhen Reach", "Teal Crossing",
    "Widgeon Quay", "Eider Point", "Sanderling Bank", "Curlew Shallows", "Heron Shallows",
]


def fresh_names(used, need):
    """Names for fresh boards, in FRESH_NAMES order, skipping every shipped name."""
    if len(set(FRESH_NAMES)) != len(FRESH_NAMES):
        raise SystemExit("FRESH_NAMES contains duplicates")
    pool = [name for name in FRESH_NAMES if name not in used]
    if len(pool) < need:
        raise SystemExit("not enough unused fresh names: need %d, have %d" % (need, len(pool)))
    return pool[:need]


def fresh(seed, count=20, out=None):
    """Make `count` new boards from `seed` with the same builder and checks as the shipped set.

    Never writes into games/. Writes the boards as JSON only to `out` when given.
    Returns 0 only when made == verified == count.
    """
    started = time.time()
    shipped = shipped_boards()
    shipped_keys = {canonical(b["nodes"], b["clues"]) for b in shipped}
    seen = set(shipped_keys)
    rng = random.Random(seed)
    boards = []
    for islands, need in fresh_shares(count).items():
        if need:
            boards.extend(generate_band(rng, islands, seen, pool_size=need, key_of=canonical))
    for lv, name in zip(boards, fresh_names({b["name"] for b in shipped} | {b["name"] for b in BASE}, len(boards))):
        lv["name"] = name
    made = len(boards)
    verified = 0
    for lv in boards:
        try:
            verify([lv])
        except AssertionError as problem:
            print("rejected: %s" % problem)
            continue
        verified += 1
    shipped_duplicates = sum(1 for lv in boards if canonical(lv["nodes"], lv["clues"]) in shipped_keys)
    if out:
        Path(out).write_text(json.dumps([{k: lv[k] for k in ("name", "nodes", "clues", "edges", "bridges")}
                                         for lv in boards], indent=1) + "\n")
    seconds = time.time() - started
    print("FRESH bridge-isles seed=%d made=%d verified=%d shipped_duplicates=%d seconds=%.1f"
          % (seed, made, verified, shipped_duplicates, seconds))
    return 0 if made == verified == count and shipped_duplicates == 0 else 1


def fresh_cli(argv):
    args = argv[argv.index("--fresh") + 1:]
    if not args or not args[0].isdigit():
        raise SystemExit("usage: bridge-isles.py --fresh SEED [--count N] [--out PATH]")
    seed, count, out = int(args[0]), 20, None
    rest = args[1:]
    for i in range(0, len(rest), 2):
        if rest[i] == "--count" and i + 1 < len(rest) and rest[i + 1].isdigit():
            count = int(rest[i + 1])
        elif rest[i] == "--out" and i + 1 < len(rest):
            out = rest[i + 1]
            if Path(out).resolve().is_relative_to((FACTORY.parents[2]).resolve()):
                raise SystemExit("refusing to write into games/: %s" % out)
        else:
            raise SystemExit("unknown argument: %s" % rest[i])
    return fresh(seed, count, out)


if __name__ == "__main__":
    if "--fresh" in sys.argv:
        sys.exit(fresh_cli(sys.argv))
    sys.exit(main(check_only="--check" in sys.argv))
