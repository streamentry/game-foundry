import json
from pathlib import Path
from functools import lru_cache
puzzles=json.loads((Path(__file__).parents[1]/"content/puzzles.json").read_text())["puzzles"]
assert len(puzzles)==24
assert len({tuple(p["rolls"]) for p in puzzles})==24
names=[p["name"] for p in puzzles]
assert len(set(names))==24 and all(0<len(n)<=18 for n in names), "puzzle names must be distinct and at most 18 characters"
for p in puzzles:
    rolls=p["rolls"]
    assert sum(rolls)==45 and all(2<=r<=12 for r in rolls)
    def moves(mask, target):
        return [s for s in range(1,512) if s & mask == s and sum(i+1 for i in range(9) if s>>i&1)==target]
    @lru_cache(None)
    def count(mask, step):
        if step==len(rolls): return int(mask==0)
        return sum(count(mask^s,step+1) for s in moves(mask,rolls[step]))
    assert count(511,0)==p["solutions"]>0
    choices=moves(511,rolls[0])
    assert 0<sum(count(511^s,1)>0 for s in choices)<len(choices)
print("PASS: 24 distinct solvable forecasts with both safe and losing opening choices")
