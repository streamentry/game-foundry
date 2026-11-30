extends RefCounted
## Ideas a board uses, computed from the board data (see DESIGN.md, Level plan).
## The data is the board itself: its dots, its lines and where they cross. Mirrors
## ideas_of() in tools/levelgen/one-path.py; keep the two equal.

## Plain names of the ideas a board can add. Keys must match the tags in ideas_in().
const IDEA_NAMES := {
	"closed": "a closed circuit: every dot has an even number of lines, so any dot can start",  # z4: not ui
	"open": "an open trail: two dots have an odd number of lines, so you start at one of them",  # z4: not ui
	"dead_end": "a dead end: a dot with one line, where the trail must start or finish",  # z4: not ui
	"hub": "a dot with four lines: the trail must pass through it twice",  # z4: not ui
	"bridge": "a bridge line between two loops: save it for last or a loop is left behind",  # z4: not ui
	"crossing": "two lines cross with no dot at the crossing, which is never a turn",  # z4: not ui
	"dots5": "five or more dots",  # z4: not ui
	"dots6": "six or more dots",  # z4: not ui
	"dots7": "seven or more dots",  # z4: not ui
	"dots8": "eight dots, the most the letter buttons allow",  # z4: not ui
	"lines6": "6 or more lines",  # z4: not ui
	"lines7": "7 or more lines",  # z4: not ui
	"lines8": "8 or more lines",  # z4: not ui
	"lines9": "9 or more lines",  # z4: not ui
	"lines10": "10 or more lines",  # z4: not ui
	"lines11": "11 or more lines",  # z4: not ui
	"lines12": "12 or more lines",  # z4: not ui
	"lines13": "13 or more lines",  # z4: not ui
	"lines14": "14 or more lines",  # z4: not ui
	"lines15": "15 or more lines",  # z4: not ui
}


## Idea tags of one board, in no particular order.
static func ideas_in(level: Dictionary) -> Array:
	var nodes: PackedVector2Array = level["nodes"]
	var edges: Array = level["edges"]
	var n: int = nodes.size()
	var deg: Array = []
	deg.resize(n)
	deg.fill(0)
	for edge in edges:
		deg[int(edge[0])] += 1
		deg[int(edge[1])] += 1
	var odd: int = 0
	var lowest: int = 1 << 30
	var highest: int = 0
	for d in deg:
		if d % 2 == 1:
			odd += 1
		lowest = mini(lowest, d)
		highest = maxi(highest, d)
	var tags: Array = ["closed" if odd == 0 else "open"]
	if lowest == 1:
		tags.append("dead_end")
	if highest >= 4:
		tags.append("hub")
	for k in range(edges.size()):
		var a: int = int(edges[k][0])
		var b: int = int(edges[k][1])
		if deg[a] >= 2 and deg[b] >= 2 and not _connected(n, edges, k):
			tags.append("bridge")
			break
	if _has_crossing(nodes, edges):
		tags.append("crossing")
	for k in [5, 6, 7, 8]:
		if n >= k:
			tags.append("dots%d" % k)
	for k in range(6, 16):
		if edges.size() >= k:
			tags.append("lines%d" % k)
	return tags


## True when every dot is reachable from dot 0 without the line at index skip.
static func _connected(n: int, edges: Array, skip: int) -> bool:
	var adj: Array = []
	adj.resize(n)
	for i in range(n):
		adj[i] = []
	for k in range(edges.size()):
		if k == skip:
			continue
		var a: int = int(edges[k][0])
		var b: int = int(edges[k][1])
		adj[a].append(b)
		adj[b].append(a)
	var seen: Dictionary = {0: true}
	var stack: Array = [0]
	while not stack.is_empty():
		var u: int = stack.pop_back()
		for v in adj[u]:
			if not seen.has(v):
				seen[v] = true
				stack.append(v)
	return seen.size() == n


static func _has_crossing(nodes: PackedVector2Array, edges: Array) -> bool:
	for i in range(edges.size()):
		for j in range(i + 1, edges.size()):
			var a: int = int(edges[i][0])
			var b: int = int(edges[i][1])
			var c: int = int(edges[j][0])
			var d: int = int(edges[j][1])
			if a == c or a == d or b == c or b == d:
				continue
			if _segments_cross(nodes[a], nodes[b], nodes[c], nodes[d]):
				return true
	return false


## Proper crossing: each segment's ends lie strictly on opposite sides of the other.
static func _segments_cross(a: Vector2, b: Vector2, c: Vector2, d: Vector2) -> bool:
	return _orient(c, d, a) * _orient(c, d, b) < 0.0 and _orient(a, b, c) * _orient(a, b, d) < 0.0


static func _orient(p: Vector2, q: Vector2, r: Vector2) -> float:
	return (q.x - p.x) * (r.y - p.y) - (q.y - p.y) * (r.x - p.x)
