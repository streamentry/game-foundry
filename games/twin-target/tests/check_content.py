"""Independent exhaustive positive integer reachability check."""
import json
from functools import lru_cache
from pathlib import Path

@lru_cache(None)
def reach(ns):
    if len(ns) == 1:
        return {ns[0]}
    result = set()
    for i, a in enumerate(ns):
        for j, b in enumerate(ns):
            if i == j:
                continue
            rest = [n for k, n in enumerate(ns) if k not in (i, j)]
            for v in (a+b, a-b, a*b, a//b if a%b == 0 else 0):
                if v > 0:
                    result |= reach(tuple(sorted(rest+[v])))
    return result

data = json.loads((Path(__file__).parents[1]/"content/hands.json").read_text())
assert data["schema"] == 1
hands = data["hands"]
assert len(hands) == 24
assert [h["id"] for h in hands] == list(range(1,25))
assert len({tuple(sorted(h["numbers"])) for h in hands}) == 24
for h in hands:
    ns, ts = h["numbers"], h["targets"]
    assert len(ns) == 4 and all(type(n) is int and 1 <= n <= 9 for n in ns)
    assert len(ts) == len(set(ts)) == 2
    assert set(ts) <= reach(tuple(sorted(ns))), h
print("PASS: 24 hands, 48 reachable targets; multiple solutions allowed.")
