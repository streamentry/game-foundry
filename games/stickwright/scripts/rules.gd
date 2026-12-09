extends RefCounted

const FULL: int = (1 << 24) - 1

static func load_puzzles() -> Array:
	var parsed = JSON.parse_string(FileAccess.get_file_as_string("res://content/puzzles.json"))
	if not parsed is Dictionary or parsed.get("schema") != 1:
		return []
	var items = parsed.get("puzzles", [])
	return items if items is Array else []

static func edge_at(row: int, col: int) -> int:
	if row < 0 or row > 6 or col < 0 or col > 6:
		return -1
	if row % 2 == 0 and col % 2 == 1:
		return (row >> 1) * 3 + (col >> 1)
	if row % 2 == 1 and col % 2 == 0:
		return 12 + (row >> 1) * 4 + (col >> 1)
	return -1

static func count_squares(mask: int) -> int:
	var total := 0
	for side in range(1, 4):
		for y in range(4 - side):
			for x in range(4 - side):
				var outline := 0
				for i in range(side):
					outline |= 1 << (y * 3 + x + i)
					outline |= 1 << ((y + side) * 3 + x + i)
					outline |= 1 << (12 + (y + i) * 4 + x)
					outline |= 1 << (12 + (y + i) * 4 + x + side)
				if (mask & outline) == outline:
					total += 1
	return total

static func square_outlines(mask: int) -> Array:
	var result: Array = []
	for side in range(1, 4):
		for y in range(4 - side):
			for x in range(4 - side):
				var outline := 0
				for i in range(side):
					outline |= 1 << (y * 3 + x + i)
					outline |= 1 << ((y + side) * 3 + x + i)
					outline |= 1 << (12 + (y + i) * 4 + x)
					outline |= 1 << (12 + (y + i) * 4 + x + side)
				if (mask & outline) == outline:
					result.append(Rect2i(x, y, side, side))
	return result

static func move(mask: int, source: int, dest: int) -> int:
	if mask < 0 or mask > FULL or source < 0 or source >= 24 or dest < 0 or dest >= 24:
		return -1
	if (mask & (1 << source)) == 0 or (mask & (1 << dest)) != 0:
		return -1
	return mask ^ (1 << source) ^ (1 << dest)

static func solutions(mask: int, target: int) -> Array[Vector2i]:
	var result: Array[Vector2i] = []
	for a in range(24):
		for b in range(24):
			var moved := move(mask, a, b)
			if moved >= 0 and count_squares(moved) == target:
				result.append(Vector2i(a, b))
	return result

static func daily_index(unix_seconds: int, size: int) -> int:
	return posmod(floori(float(unix_seconds) / 86400.0), size) if size > 0 else -1

static func challenge(p: Dictionary) -> String:
	var mask := int(p["mask"])
	var lines := PackedStringArray(["Stickwright #"+str(int(p["id"])), "Move ONE stick to make exactly %d squares." % int(p["target"]), "Count every size. Dots are empty. + are fixed corners.", ""])
	for r in range(7):
		var line := ""
		for c in range(7):
			var id := edge_at(r, c)
			if id >= 0:
				line += ("-" if r % 2 == 0 else "|") if (mask & (1 << id)) != 0 else "."
			else:
				line += "+" if r % 2 == 0 and c % 2 == 0 else "."
		lines.append(line)
	lines.append("Reply with the stick you would move. No app needed.")
	return "\n".join(lines)
