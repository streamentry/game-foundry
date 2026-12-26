#!/usr/bin/env python3
"""Word list and ladders of Word Ladder Lane 1.1 (Python 3 standard library, fixed seed).

Reads the hand-written lists beside this file and writes scripts/word_list.gd and
scripts/level_factory.gd. It replaces tools/levelgen/word-ladder-lane.py, which made the
word-card boards of 1.0.

A ladder is a START, a GOAL and a number of rungs. Its `par` is the shortest route over
EVERY word the game accepts, so no player can find a shorter one, and `limit` is par + 2,
so there is room for a detour. At least one shortest route uses common words only; that
route is stored for tests and pictures. The game itself never needs it.

Usage: python3 games/word-ladder-lane/tools/build_content.py [--check]
  --check   write nothing; fail when the shipped files differ from what this makes
"""
import random
import sys
from collections import deque
from pathlib import Path

HERE = Path(__file__).resolve().parent
SCRIPTS = HERE.parent / "scripts"
SEED = 20261226
COUNT = 200
SPARE = 2


def read(name: str) -> set:
    lines = (HERE / name).read_text(encoding="utf-8").splitlines()
    words = [w for line in lines if not line.startswith("#") for w in line.split()]
    assert len(words) == len(set(words)), f"{name}: a word is listed twice"
    assert all(len(w) == 4 and w.isascii() and w.isalpha() and w.isupper() for w in words), name
    return set(words)


EVERYDAY, COMMON, MORE = read("words_everyday.txt"), read("words_common.txt"), read("words_more.txt")
assert not (EVERYDAY & COMMON or EVERYDAY & MORE or COMMON & MORE), "the lists overlap"
KNOWN = EVERYDAY | COMMON
ALL = KNOWN | MORE
assert not ALL & read("words_blocked.txt"), "a blocked word is on a list"


def graph(words: set) -> dict:
    slots = {}
    for w in words:
        for i in range(4):
            slots.setdefault((i, w[:i] + w[i + 1:]), []).append(w)
    near = {w: set() for w in words}
    for group in slots.values():
        for w in group:
            near[w].update(x for x in group if x != w)
    return {w: sorted(n) for w, n in near.items()}


NEAR, NEAR_KNOWN = graph(ALL), graph(KNOWN)


def reach(start: str, near: dict) -> tuple:
    """Distance and number of shortest routes from `start` to every word it can reach."""
    dist, ways, queue = {start: 0}, {start: 1}, deque([start])
    while queue:
        w = queue.popleft()
        for n in near[w]:
            if n not in dist:
                dist[n], ways[n] = dist[w] + 1, 0
                queue.append(n)
            if dist[n] == dist[w] + 1:
                ways[n] += ways[w]
    return dist, ways


def known_route(start: str, goal: str, rng: random.Random) -> list:
    """One shortest route over the known words, everyday words first where there is a choice."""
    left, _ = reach(goal, NEAR_KNOWN)
    route, w = [], start
    while w != goal:
        onward = [n for n in NEAR_KNOWN[w] if left.get(n, 99) == left[w] - 1]
        plain = [n for n in onward if n in EVERYDAY]
        w = rng.choice(plain or onward)
        route.append(w)
    return route


def par_of(board: int) -> int:
    """Shortest route of 1-based board k. Every ninth board is a breather, one step shorter."""
    par = 2 if board <= 4 else 3 if board <= 45 else 4 if board <= 105 else 5 if board <= 160 else 6
    return par - 1 if board % 9 == 0 and par > 2 else par


def shared(a: str, b: str) -> int:
    return sum(x == y for x, y in zip(a, b))


def pairs(rng: random.Random) -> dict:
    """Candidate START/GOAL pairs by par, as (difficulty, start, goal)."""
    out = {p: [] for p in range(2, 7)}
    for start in sorted(EVERYDAY):
        dist, ways = reach(start, NEAR)
        known, _ = reach(start, NEAR_KNOWN)
        for goal in sorted(EVERYDAY):
            par = dist.get(goal, 0)
            if par not in out or known.get(goal) != par or (start[3] == goal[3] == "S"):
                continue
            # Letters that must be changed and changed back make a ladder harder; many routes make it easier.
            detour = par - (4 - shared(start, goal))
            out[par].append((detour * 3 - min(ways[goal], 12), start, goal))
    for p in out:
        rng.shuffle(out[p])
    return out


def levels() -> list:
    rng = random.Random(SEED)
    pool = pairs(rng)
    used, picked = set(), {p: [] for p in range(2, 7)}
    need = {p: sum(par_of(k) == p for k in range(1, COUNT + 1)) for p in picked}
    for p in sorted(picked, reverse=True):   # the longest ladders have the fewest candidates
        for score, start, goal in pool[p]:
            if len(picked[p]) == need[p]:
                break
            if start in used or goal in used:
                continue
            used |= {start, goal}
            picked[p].append((score, start, goal))
        assert len(picked[p]) == need[p], f"only {len(picked[p])} of {need[p]} ladders with par {p}"
        picked[p].sort()
    out = []
    for k in range(1, COUNT + 1):
        _, start, goal = picked[par_of(k)].pop(0)
        out.append({"start": start, "goal": goal, "par": par_of(k), "limit": par_of(k) + SPARE,
                    "route": known_route(start, goal, rng)})
    return out


def word_rows(words: set) -> str:
    row = sorted(words)
    return "\n".join('\t+ "%s "' % " ".join(row[i:i + 18]) for i in range(0, len(row), 18))


def word_list_text() -> str:
    return f'''extends RefCounted
## Every four-letter word a ladder may use ({len(ALL)}). Generated by tools/build_content.py from the
## lists in tools/, which were written by hand for this game. Nothing is copied from a dictionary file.

## Words most adults use or read often ({len(KNOWN)}). Hints prefer them.
const KNOWN: String = ("" # z4: not ui
{word_rows(KNOWN)})
## Further real words, accepted as steps ({len(MORE)}).
const MORE: String = ("" # z4: not ui
{word_rows(MORE)})
'''


def factory_text(boards: list) -> str:
    rows = ",\n".join('\t{"start": "%s", "goal": "%s", "par": %d, "limit": %d, "route": [%s]}' % (
        b["start"], b["goal"], b["par"], b["limit"], ", ".join(f'"{w}"' for w in b["route"])) for b in boards)
    return f'''extends RefCounted
## The ladders. Generated by tools/build_content.py. `par` is the shortest route over every accepted
## word, `limit` the number of rungs, `route` one shortest route for tests and pictures.
const COUNT: int = {COUNT}
const LADDERS: Array = [
{rows},
]


static func make(index: int) -> Dictionary:
	return (LADDERS[clampi(index, 0, COUNT - 1)] as Dictionary).duplicate(true)


static func reference_solution(index: int) -> Array:
	return make(index)["route"]
'''


def main() -> int:
    boards = levels()
    texts = {"word_list.gd": word_list_text(), "level_factory.gd": factory_text(boards)}
    if "--check" in sys.argv:
        stale = [n for n, t in texts.items() if (SCRIPTS / n).read_text(encoding="utf-8") != t]
        print("content is current" if not stale else f"stale: {', '.join(stale)}")
        return 1 if stale else 0
    for name, text in texts.items():
        (SCRIPTS / name).write_text(text, encoding="utf-8")
    print(f"{len(ALL)} words ({len(KNOWN)} known), {len(boards)} ladders")
    return 0


if __name__ == "__main__":
    sys.exit(main())
