extends RefCounted
## One move worth showing, and why. It looks one move ahead and no further: a line now, else the
## move that gathers most buttons of a kind where five still fit, while keeping the free squares
## joined. It knows nothing the player cannot see.

const Tray = preload("res://scripts/tray.gd")
const SHORT_LIST := 24


## {from, to, reason: "line" | "build" | "space", count} or {} when nothing can move.
static func find(s: Dictionary) -> Dictionary:
	if s["over"]:
		return {}
	var board: Array = s["board"]
	var size := int(s["size"])
	var ranked: Array = []  # [score without the room left, from, to, reason, count]
	var room_before := _largest_room(board, size)
	var kinds := int(s["kinds"])
	var cut := {}
	for from in board.size():
		var kind := int(board[from])
		if kind == Tray.EMPTY:
			continue
		var reach := Tray.reachable(s, from)
		if reach.is_empty():
			continue
		var held := _promise(board, size, from, kind)
		for to in reach:
			var after := board.duplicate()
			after[from] = Tray.EMPTY
			after[to] = kind
			var line := _line_through(after, size, to)
			if line["total"] >= Tray.LINE:
				ranked.append([100000.0 + line["total"], from, to, "line", line["longest"]])
				continue
			var there := _promise(after, size, to, kind)
			var score: float = (there["value"] - held["value"]) * 10.0
			var key: int = to * 8 + kind
			if not cut.has(key):
				cut[key] = _blocks(board, size, to, kind, kinds)
			score -= cut[key] * 4.0
			var builds: bool = there["most"] >= 3 and there["most"] > held["most"]
			ranked.append([score, from, to, "build" if builds else "space", there["most"] if builds else 0])
	if ranked.is_empty():
		return {}
	ranked.sort_custom(_better)
	# Counting the room left is the slow part: done only for the strongest few.
	var best: Array = ranked[0]
	var best_score := -1.0e18
	for entry in ranked.slice(0, SHORT_LIST):
		var score: float = entry[0]
		if entry[3] != "line":
			var after := board.duplicate()
			after[entry[2]] = after[entry[1]]
			after[entry[1]] = Tray.EMPTY
			score += (_largest_room(after, size) - room_before) * 1.5
		if score > best_score:
			best_score = score
			best = entry
	return {"from": best[1], "to": best[2], "reason": best[3], "count": best[4]}


static func _better(a: Array, b: Array) -> bool:
	if a[0] != b[0]:
		return a[0] > b[0]
	return a[1] < b[1] if a[1] != b[1] else a[2] < b[2]


## How promising a button's place is: over every stretch of five through it that holds only its
## kind or nothing, the most of its kind (`most`) and a value that favours longer starts.
static func _promise(board: Array, size: int, cell: int, kind: int) -> Dictionary:
	var col := cell % size
	var row := cell / size
	var value := 0.0
	var most := 1
	for d in Tray.DIRECTIONS:
		var best := 0
		for back in Tray.LINE:
			var c: int = col - d.x * back
			var r: int = row - d.y * back
			var same := 0
			var fits := true
			for i in Tray.LINE:
				var x: int = c + d.x * i
				var y: int = r + d.y * i
				if x < 0 or x >= size or y < 0 or y >= size:
					fits = false
					break
				var v := int(board[y * size + x])
				if v == kind:
					same += 1
				elif v != Tray.EMPTY:
					fits = false
					break
			if fits:
				best = maxi(best, same)
		value += float(best * best * best)
		most = maxi(most, best)
	return {"value": value, "most": most}


## The buttons in lines through `cell` (`total`) and the longest of those lines (`longest`).
static func _line_through(board: Array, size: int, cell: int) -> Dictionary:
	var kind := int(board[cell])
	var col := cell % size
	var row := cell / size
	var total := 0
	var longest := 0
	for d in Tray.DIRECTIONS:
		var length := 1
		for way in [1, -1]:
			var x: int = col + d.x * way
			var y: int = row + d.y * way
			while x >= 0 and x < size and y >= 0 and y < size and int(board[y * size + x]) == kind:
				length += 1
				x += d.x * way
				y += d.y * way
		if length >= Tray.LINE:
			total += length
			longest = maxi(longest, length)
	return {"total": total, "longest": longest}


## How many near-lines of another kind (three with room for five) this square would cut off.
static func _blocks(board: Array, size: int, cell: int, kind: int, kinds: int) -> int:
	var total := 0
	var was := int(board[cell])
	for other in kinds:
		if other == kind:
			continue
		board[cell] = other
		if _promise(board, size, cell, other)["most"] >= 4:
			total += 1
	board[cell] = was
	return total


static func _largest_room(board: Array, size: int) -> int:
	var seen := PackedByteArray()
	seen.resize(board.size())
	var largest := 0
	for start in board.size():
		if seen[start] == 1 or int(board[start]) != Tray.EMPTY:
			continue
		var queue: Array[int] = [start]
		seen[start] = 1
		var head := 0
		while head < queue.size():
			var cell := queue[head]
			head += 1
			var col := cell % size
			var row := cell / size
			if col > 0:
				_grow(queue, seen, board, cell - 1)
			if col < size - 1:
				_grow(queue, seen, board, cell + 1)
			if row > 0:
				_grow(queue, seen, board, cell - size)
			if row < size - 1:
				_grow(queue, seen, board, cell + size)
		largest = maxi(largest, queue.size())
	return largest


static func _grow(queue: Array[int], seen: PackedByteArray, board: Array, cell: int) -> void:
	if seen[cell] == 0 and int(board[cell]) == Tray.EMPTY:
		seen[cell] = 1
		queue.append(cell)
