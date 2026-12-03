extends RefCounted

static func load_puzzles() -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://content/puzzles.json"))
	if not data is Dictionary or data.get("schema") != 1:
		return []
	var items = data.get("puzzles", [])
	if not items is Array:
		return []
	# JSON numbers may decode as floats; normalize before membership checks.
	for p in items:
		for i in range(p.values.size()):
			p.values[i] = int(p.values[i])
		for pair in p.solution:
			pair[0] = int(pair[0])
			pair[1] = int(pair[1])
	return items

static func adjacent(a: int, b: int, p: Dictionary) -> bool:
	var w := int(p.w)
	var n := int(p.w) * int(p.h)
	if a < 0 or b < 0 or a >= n or b >= n:
		return false
	return (absi(a - b) == 1 and a / w == b / w) or absi(a - b) == w

static func kind(a: int, b: int, p: Dictionary) -> String:
	var x := int(p.values[a])
	var y := int(p.values[b])
	return "%d-%d" % [mini(x,y), maxi(x,y)]

static func can_add(a: int, b: int, p: Dictionary, pairs: Array) -> bool:
	if not adjacent(a,b,p):
		return false
	for pair in pairs:
		if a in pair or b in pair or kind(a,b,p) == kind(int(pair[0]),int(pair[1]),p):
			return false
	return true

static func valid(p: Dictionary, pairs: Array) -> bool:
	var previous: Array = []
	for pair in pairs:
		if not pair is Array or pair.size() != 2:
			return false
		if not can_add(int(pair[0]),int(pair[1]),p,previous):
			return false
		previous.append(pair)
	return true

static func solved(p: Dictionary, pairs: Array) -> bool:
	return pairs.size() * 2 == p.values.size() and valid(p,pairs)

static func hint(p: Dictionary, pairs: Array) -> Array:
	# Each fixture is exhaustively verified to have one solution.
	for pair in pairs:
		var found := false
		for answer in p.solution:
			if int(pair[0]) in answer and int(pair[1]) in answer:
				found = true
				break
		if not found:
			return []
	for answer in p.solution:
		if can_add(int(answer[0]),int(answer[1]),p,pairs):
			return answer
	return []

static func share_text(p: Dictionary) -> String:
	var lines := PackedStringArray(["DOMINO QUILT | Board %02d" % int(p.id), "Pair adjacent cells horizontally or vertically. Use every unordered pair from 0 to %d exactly once." % int(p.m)])
	for y in range(int(p.h)):
		var row := PackedStringArray()
		for x in range(int(p.w)):
			row.append(str(int(p.values[y * int(p.w) + x])))
		lines.append(" ".join(row))
	lines.append("Can you find all the hidden dominoes? Reply with your first pair (row, column).")
	return "\n".join(lines)
