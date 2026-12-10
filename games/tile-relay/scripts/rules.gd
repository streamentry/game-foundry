extends RefCounted

static func load_boards() -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://content/boards.json"))
	return data["boards"] if data is Dictionary and data.get("schema") == 1 else []

static func padded(tiles: Array) -> Array:
	var g: Array = []
	g.resize(36)
	g.fill(0)
	for i in range(16):
		g[(i / 4 + 1) * 6 + i % 4 + 1] = int(tiles[i])
	return g

static func valid_resume(board_tiles: Array, g: Variant) -> bool:
	if not (g is Array) or g.size() != 36 or board_tiles.size() < 16:
		return false
	var expected := padded(board_tiles)
	var counts := {}
	var nonzero := 0
	for k in range(36):
		var v = g[k]
		if not (v is int or v is float):
			return false
		var n := int(v)
		if float(n) != float(v):
			return false
		if n == 0:
			continue
		var outer := k < 6 or k >= 30 or k % 6 == 0 or k % 6 == 5
		if outer or n != expected[k]:
			return false
		nonzero += 1
		counts[n] = int(counts.get(n, 0)) + 1
	if nonzero == 0 or nonzero % 2 != 0:
		return false
	for value in counts:
		if counts[value] % 2 != 0:
			return false
	return true

static func segment(a: int, b: int) -> Array:
	var ax: int = a % 6
	var ay: int = a / 6
	var bx: int = b % 6
	var by: int = b / 6
	if ax != bx and ay != by:
		return []
	var step: int = signi(by - ay) * 6 if ax == bx else signi(bx - ax)
	var p: Array = [a]
	while a != b:
		a += step
		p.append(a)
	return p

static func route(g: Array, a: int, b: int) -> Array:
	if a < 0 or a >= 36 or b < 0 or b >= 36 or a == b or g[a] == 0 or g[a] != g[b]:
		return []
	var ax: int = a % 6
	var ay: int = a / 6
	var bx: int = b % 6
	var by: int = b / 6
	var tries: Array = [[a,b], [a,ay*6+bx,b], [a,by*6+ax,b]]
	for i in range(6):
		tries.append([a,ay*6+i,by*6+i,b])
		tries.append([a,i*6+ax,i*6+bx,b])
	for corners in tries:
		var path: Array = [a]
		var valid := true
		for i in range(1,corners.size()):
			var line := segment(corners[i-1], corners[i])
			if line.is_empty():
				valid = false
				break
			path.append_array(line.slice(1))
		if not valid:
			continue
		var seen := {}
		for i in range(path.size()):
			var cell: int = path[i]
			if seen.has(cell) or (i > 0 and i < path.size()-1 and g[cell] != 0):
				valid = false
				break
			seen[cell] = true
		if valid:
			return path
	return []

static func solve(g: Array, memo: Dictionary = {}) -> Variant:
	if g.count(0) == 36:
		return []
	var key := str(g)
	if memo.has(key):
		return null
	for a in range(36):
		if g[a] == 0:
			continue
		for b in range(a+1,36):
			if route(g,a,b).is_empty():
				continue
			var next := g.duplicate()
			next[a] = 0
			next[b] = 0
			var rest = solve(next,memo)
			if rest != null:
				return [[a,b]] + rest
	memo[key] = true
	return null

static func daily_index(seconds: int, count: int) -> int:
	return posmod(floori(float(seconds)/86400.0),count) if count > 0 else -1

const BOARD_NAMES := ["First Light","Ferry Steps","Tea Shelf","Willow Bend","Paper Lantern","Stone Weir","Kiln Door","Reed Margin","Quiet Harbor","Twin Bridges","Glaze Room","Low Tide","Ink Well","River Mouth","Market Lane","Moon Gate","Salt Marsh","Clay Garden","Lock Keeper","Pine Ridge","North Wharf","Lamp Post","Long Eddy","Last Ferry"]

static func board_name(i: int) -> String:
	if BOARD_NAMES.is_empty():
		return ""
	return BOARD_NAMES[posmod(i, BOARD_NAMES.size())]

static func cleared_count(completed: Dictionary, count: int) -> int:
	var n := 0
	for i in range(count):
		if completed.get("practice:%d" % i, false):
			n += 1
	return n

static func cleared_marks(completed: Dictionary, count: int) -> String:
	var out := ""
	for i in range(count):
		if i > 0 and i % 6 == 0:
			out += " "
		out += "●" if completed.get("practice:%d" % i, false) else "○"
	return out

static func milestone_line(cleared: int) -> String:
	match cleared:
		6:
			return "Six boards cleared. A quarter of the desk."
		12:
			return "Twelve boards cleared. Halfway along the river."
		24:
			return "Every board cleared. The whole desk is yours."
		_:
			return ""

static func challenge(item: Dictionary) -> String:
	var lines := PackedStringArray(["Tile Relay · Board %02d · %s" % [int(item["id"]), board_name(int(item["id"]) - 1)], "Remove matching numbers using a clear line with at most two right-angle turns. Outside the board is allowed.", ""])
	for r in range(4):
		var row := PackedStringArray()
		for c in range(4):
			row.append(str(int(item["tiles"][r*4+c])))
		lines.append("  ".join(row))
	lines.append("")
	lines.append("Can you clear all eight pairs without a dead end?")
	return "\n".join(lines)
