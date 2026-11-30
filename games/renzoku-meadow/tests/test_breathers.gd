extends SceneTree
## Breather boards (QA checklist L6). The difficulty score of a board is the number of
## legal partial placements a row-major backtracking search makes over the whole board
## (no early stop), the same count as tools/levelgen/renzoku-meadow.py `difficulty()`.
## Board 1 must be among the 3 easiest, and each window 8-10, 17-19, ..., 116-118 (one per
## breather at boards 9, 18, ..., 117) must hold a breather: a board scoring below the mean of
## the four boards before it and below the board after.
const Factory = preload("res://scripts/level_factory.gd")

const N: int = 4
const WINDOWS: Array = [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55], [62, 64],
	[71, 73], [80, 82], [89, 91], [98, 100], [107, 109], [116, 118]]

var count: int = 0
var errors: int = 0
var grid: Array = []
var fixed: Dictionary = {}
var marked: Dictionary = {}
var nodes: int = 0


func expect(ok: bool, note: String) -> void:
	count += 1
	if not ok:
		errors += 1
		push_error("FAIL: " + note)


func _edge_key(a: int, b: int) -> int:
	return mini(a, b) * 100 + maxi(a, b)


func _place(i: int) -> void:
	if i == N * N:
		return
	var r: int = i / N
	var c: int = i % N
	var neighbours: Array = []
	if c > 0:
		neighbours.append(i - 1)
	if r > 0:
		neighbours.append(i - N)
	for v in range(1, N + 1):
		var clash: bool = false
		for k in range(c):
			if grid[r * N + k] == v:
				clash = true
		for k in range(r):
			if grid[k * N + c] == v:
				clash = true
		if clash:
			continue
		if fixed.has(i) and int(fixed[i]) != v:
			continue
		grid[i] = v
		var ok: bool = true
		for a in neighbours:
			var is_step: bool = absi(int(grid[a]) - v) == 1
			var is_marked: bool = marked.has(_edge_key(a, i))
			if is_step != is_marked:
				ok = false
		if not ok:
			grid[i] = 0
			continue
		nodes += 1
		_place(i + 1)
		grid[i] = 0


func _board_nodes(board: Dictionary) -> int:
	fixed = {}
	for pair in board["givens"]:
		fixed[int(pair[0])] = int(pair[1])
	marked = {}
	for dot in board["dots"]:
		marked[_edge_key(int(dot[0]), int(dot[1]))] = true
	grid = []
	for i in range(N * N):
		grid.append(0)
	nodes = 0
	_place(0)
	return nodes


func _scores() -> Array:
	var out: Array = []
	for index in range(Factory.COUNT):
		var board: Dictionary = Factory.make(index)
		out.append(_board_nodes(board))
	return out


## A breather at 0-based index `b`: strictly below the mean of the four boards before it,
## and strictly below the board after it. Compared as 4*s < sum.
func _is_breather(scores: Array, b: int) -> bool:
	if b < 4 or b + 1 >= scores.size():
		return false
	var before: int = int(scores[b - 4]) + int(scores[b - 3]) + int(scores[b - 2]) + int(scores[b - 1])
	return 4 * int(scores[b]) < before and int(scores[b]) < int(scores[b + 1])


func _initialize() -> void:
	var scores: Array = _scores()
	var listed: PackedStringArray = PackedStringArray()
	for i in range(scores.size()):
		listed.append("%d: %d" % [i + 1, scores[i]])
	print("renzoku-meadow difficulty scores (board: nodes): " + ", ".join(listed))

	var ascending: Array = scores.duplicate()
	ascending.sort()
	expect(int(scores[0]) <= int(ascending[2]), "board 1 is among the 3 easiest (score %d)" % int(scores[0]))

	var found: Array = []
	for window in WINDOWS:
		var hit: int = -1
		for number in range(window[0], window[1] + 1):
			if _is_breather(scores, number - 1):
				hit = number
				break
		expect(hit != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
		found.append(hit)
	print("renzoku-meadow breathers found at boards: %s" % str(found))

	# L4 ramp: no board is a spike. Board i (1-based) with five boards after it is a spike when
	# its score exceeds max(1.25 * next, next + 1), next = the max score of the five after it.
	var spikes: int = 0
	var worst_ratio: float = 0.0
	for i in range(scores.size() - 5):
		var next: int = 0
		for k in range(i + 1, i + 6):
			next = maxi(next, int(scores[k]))
		var score: int = int(scores[i])
		if float(score) > maxf(1.25 * next, float(next + 1)):
			spikes += 1
			push_error("FAIL: board %d is a spike (score %d, next five max %d)" % [i + 1, score, next])
		if next > 0:
			worst_ratio = maxf(worst_ratio, float(score) / float(next))
	expect(spikes == 0, "no difficulty spike: %d boards are much harder than the next five" % spikes)
	print("renzoku-meadow ramp spikes=%d worst_ratio=%.2f" % [spikes, worst_ratio])

	print("renzoku-meadow breathers: %d checks, %d failures" % [count, errors])
	quit(0 if errors == 0 else 1)
