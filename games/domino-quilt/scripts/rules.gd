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

static func in_solution(p: Dictionary, a: int, b: int) -> bool:
	for answer in p.solution:
		if (int(answer[0]) == a and int(answer[1]) == b) or (int(answer[0]) == b and int(answer[1]) == a):
			return true
	return false

static func wrong_pairs(p: Dictionary, pairs: Array) -> Array:
	var wrong: Array = []
	for pair in pairs:
		if not in_solution(p,int(pair[0]),int(pair[1])):
			wrong.append(pair)
	return wrong

static func forced_move(p: Dictionary, pairs: Array) -> Dictionary:
	if not wrong_pairs(p,pairs).is_empty():
		return {}
	var n := int(p.values.size())
	var w := int(p.w)
	var used := {}
	var used_kinds := {}
	for pair in pairs:
		used[int(pair[0])] = true
		used[int(pair[1])] = true
		used_kinds[kind(int(pair[0]),int(pair[1]),p)] = true
	# Lonely cell: a free cell with exactly one legal open neighbour must take it.
	for a in range(n):
		if used.has(a):
			continue
		var options: Array = []
		for b in [a-1,a+1,a-w,a+w]:
			if can_add(a,b,p,pairs):
				options.append(b)
		if options.size() == 1:
			var lonely_b := int(options[0])
			return {"pair":[a,lonely_b], "kind":"lonely", "label":kind(a,lonely_b,p)}
	# Only place: an unused kind with exactly one legal adjacent placement.
	var m := int(p.m)
	for x in range(m+1):
		for y in range(x,m+1):
			var tag := "%d-%d" % [x,y]
			if used_kinds.has(tag):
				continue
			var places: Array = []
			for a in range(n):
				for b in [a+1,a+w]:
					if can_add(a,b,p,pairs) and kind(a,b,p) == tag:
						places.append([a,b])
			if places.size() == 1:
				return {"pair":places[0], "kind":"only_place", "label":tag}
	return {}

static func partner(i: int, pairs: Array) -> int:
	for pair in pairs:
		if int(pair[0]) == i:
			return int(pair[1])
		if int(pair[1]) == i:
			return int(pair[0])
	return -1

static func pair_index(i: int, pairs: Array) -> int:
	for k in range(pairs.size()):
		if i in pairs[k]:
			return k
	return -1

static func finished_count(finished: Dictionary) -> int:
	var count := 0
	for k in finished.keys():
		if str(k).begins_with("p-") and bool(finished[k]):
			count += 1
	return count

static func share_text(p: Dictionary) -> String:
	var lines := PackedStringArray(["DOMINO QUILT | Board %02d" % int(p.id), "Pair adjacent cells horizontally or vertically. Use every unordered pair from 0 to %d exactly once." % int(p.m)])
	for y in range(int(p.h)):
		var row := PackedStringArray()
		for x in range(int(p.w)):
			row.append(str(int(p.values[y * int(p.w) + x])))
		lines.append(" ".join(row))
	lines.append("Can you find all the hidden dominoes? Reply with your first pair (row, column).")
	return "\n".join(lines)
