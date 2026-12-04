"""Independent exhaustive final-board validation."""
import itertools
import json
from pathlib import Path

MASKS = [63,6,91,79,102,109,125,7,127,111]
def correct(d, op):
    return d[0]+d[1]==d[2] if op=="+" else d[0]-d[1]==d[2]
def board(d):
    return sum(MASKS[x] << (7*i) for i,x in enumerate(d))

data=json.loads((Path(__file__).parents[1]/"content/puzzles.json").read_text())
assert data["schema"]==1
items=data["puzzles"]
assert len(items)==28
assert len({(tuple(p["digits"]),p["op"]) for p in items})==28
assert [p["id"] for p in items]==list(range(1,29))
for p in items:
    d,op=p["digits"],p["op"]
    assert len(d)==3 and all(type(x) is int and 0<=x<=9 for x in d)
    assert op in ("+","-") and not correct(d,op)
    start=board(d)
    expected=[]
    for end in itertools.product(range(10),repeat=3):
        if correct(end,op):
            b=board(end)
            if (start & ~b).bit_count()==(b & ~start).bit_count()==1:
                expected.append("".join(map(str,end)))
    assert expected and sorted(expected)==sorted(p["answers"]),p
assert any(len(p["answers"])>=3 for p in items)
print(f"PASS: {len(items)} puzzles; all legal final equations enumerated.")
