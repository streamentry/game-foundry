"""Independent coordinate-set enumeration of every legal one-stick move."""
import json
from pathlib import Path

data = json.loads((Path(__file__).parents[1] / "content/puzzles.json").read_text())
assert data["schema"] == 1
items = data["puzzles"]
assert len(items) == 24
edges = [((x,y),(x+1,y)) for y in range(4) for x in range(3)]
edges += [((x,y),(x,y+1)) for y in range(3) for x in range(4)]
outlines = []
for k in (1,2,3):
    for y in range(4-k):
        for x in range(4-k):
            outline = set()
            for d in range(k):
                outline.update([((x+d,y),(x+d+1,y)),((x+d,y+k),(x+d+1,y+k)),
                                ((x,y+d),(x,y+d+1)),((x+k,y+d),(x+k,y+d+1))])
            outlines.append(outline)
def count(board):
    return sum(s <= board for s in outlines)
assert count(set(edges)) == 14
assert [p["id"] for p in items] == list(range(1,25))
assert len({p["mask"] for p in items}) == 24
for p in items:
    mask = p["mask"]
    assert 0 < mask < (1<<24)
    board = {e for i,e in enumerate(edges) if mask & (1<<i)}
    assert count(board) == p["start"] != p["target"]
    found = []
    for a,e in enumerate(edges):
        if e not in board:
            continue
        for b,f in enumerate(edges):
            if f not in board and count((board-{e})|{f}) == p["target"]:
                found.append([a,b])
    assert found == [p["solution"]], (p["id"],found)
print("PASS: 24 distinct boards, exactly one legal move per target.")
