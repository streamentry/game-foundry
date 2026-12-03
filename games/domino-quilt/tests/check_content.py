"""Exhaustive uniqueness check; no dependency on the game solver."""
import json
from pathlib import Path

data = json.loads((Path(__file__).parents[1] / "content/puzzles.json").read_text())
assert data["schema"] == 1
items = data["puzzles"]
assert len(items) == 24
assert len({(p["w"], tuple(p["values"])) for p in items}) == 24
for i, p in enumerate(items, 1):
    w, h, m, v = p["w"], p["h"], p["m"], p["values"]
    assert p["id"] == i and len(v) == w*h == (m+1)*(m+2)
    assert all(0 <= n <= m for n in v)
    def search(free, used, path):
        if not free:
            yield tuple(sorted(tuple(sorted(pair)) for pair in path))
            return
        a = min(free)
        for b in (a-1,a+1,a-w,a+w):
            if b not in free or not (abs(a-b)==w or abs(a-b)==1 and a//w==b//w):
                continue
            kind = tuple(sorted((v[a],v[b])))
            if kind not in used:
                yield from search(free-{a,b},used|{kind},path+[(a,b)])
    solutions = list(search(set(range(w*h)),set(),[]))
    assert len(solutions) == 1, (i,len(solutions))
    assert solutions[0] == tuple(sorted(tuple(sorted(pair)) for pair in p["solution"]))
print("PASS: 24 distinct full-set boards, each with exactly one solution")
