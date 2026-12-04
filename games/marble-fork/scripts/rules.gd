extends RefCounted

const TARGETS = [6, 9]
const BOARDS = [384,352,135424,270464,34112,134400,268416,7552,140048,372736,4580,263112,858240,3556,393580,2955520,3555,660300,5048451,3565,467066,2429353,6556898,13082816,
	496938,15011648,685000,26028432,871368,463338,9195884,342189,14036064,1355234,365050,11773376,479002,13996422,4634560,2486722,506209,752072,1543082,4796386,518478,2962371,1636840,517578,9400652,751930,15675840,20655720,7715632,334846,11247440,2590190,368587,2846957,4695526,13589192]

static func has_peg(mask: int, i: int) -> bool:
	return i >= 0 and i < 25 and (mask & (1 << i)) != 0

static func count(mask: int) -> int:
	var total := 0
	for i in range(25):
		if has_peg(mask, i):
			total += 1
	return total

static func legal(mask: int, start: int, finish: int) -> bool:
	if start < 0 or start >= 25 or finish < 0 or finish >= 25:
		return false
	if not has_peg(mask, start) or has_peg(mask, finish):
		return false
	var dx := finish % 5 - start % 5
	var dy := floori(float(finish) / 5.0) - floori(float(start) / 5.0)
	if not ((absi(dx) == 2 and dy == 0) or (absi(dy) == 2 and dx == 0)):
		return false
	return has_peg(mask, (start + finish) >> 1)

static func jump(mask: int, start: int, finish: int) -> int:
	if not legal(mask, start, finish):
		return mask
	return mask ^ (1 << start) ^ (1 << ((start + finish) >> 1)) ^ (1 << finish)

static func moves(mask: int) -> Array:
	var result: Array = []
	for i in range(25):
		for j in [i - 10, i + 10, i - 2, i + 2]:
			if legal(mask, i, j):
				result.append(Vector2i(i, j))
	return result

static func hint(mask: int, target: int, dead: Dictionary = {}) -> Vector2i:
	for move: Vector2i in moves(mask):
		var next := jump(mask, move.x, move.y)
		if next == (1 << target):
			return move
		if not dead.has(next):
			if hint(next, target, dead) != Vector2i(-1, -1):
				return move
			dead[next] = true
	return Vector2i(-1, -1)

static func daily_index(seconds: int) -> int:
	return posmod(floori(float(seconds) / 86400.0), BOARDS.size())

static func challenge(index: int) -> String:
	var lines := PackedStringArray(["Marble Fork #%02d — can you finish in BOTH A and B? (separate tries)" % (index + 1)])
	var mask: int = BOARDS[index]
	for y in range(5):
		var row := PackedStringArray()
		for x in range(5):
			var i := y * 5 + x
			var token := "o" if has_peg(mask, i) else "."
			if i in TARGETS:
				token += "A" if i == TARGETS[0] else "B"
			row.append(token)
		lines.append(" ".join(row))
	lines.append("o = marble, . = empty. Jump over a marble horizontally or vertically into an empty hole; remove the jumped marble. Leave one marble on A, then reset and finish on B.")
	return "\n".join(lines)
