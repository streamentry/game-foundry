"""Independent BFS checks of every stored solution; no semantic difficulty claim."""
import json
from pathlib import Path
from collections import deque
data=json.loads((Path(__file__).parents[1]/"content/boards.json").read_text())
assert data["schema"]==1 and len(data["boards"])==24
assert [b["id"] for b in data["boards"]]==list(range(1,25))
assert len({tuple(b["tiles"]) for b in data["boards"]})==24
def reachable(g,a,b):
    if a==b or not g[a] or g[a]!=g[b]: return False
    q=deque([(a,-1,0)])
    seen=set()
    while q:
        p,d,t=q.popleft()
        if p==b: return True
        for nd,(dx,dy) in enumerate(((1,0),(-1,0),(0,1),(0,-1))):
            x,y=p%6+dx,p//6+dy
            if not (0<=x<6 and 0<=y<6): continue
            nxt=y*6+x
            turns=t+int(d!=-1 and d!=nd)
            key=(nxt,nd,turns)
            if turns>2 or nxt==a or (g[nxt] and nxt!=b) or key in seen: continue
            seen.add(key); q.append(key)
    return False
for item in data["boards"]:
    t=item["tiles"]
    assert len(t)==16 and all(t.count(i)==4 for i in range(1,5))
    g=[0]*36
    for i,v in enumerate(t): g[(i//4+1)*6+i%4+1]=v
    assert len(item["solution"])==8
    for a,b in item["solution"]:
        assert reachable(g,a,b), (item["id"],a,b)
        g[a]=g[b]=0
    assert not any(g)
print("PASS: 24 boards / 192 verified removals with independent BFS")
