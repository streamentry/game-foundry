extends RefCounted

const FULL = 511

static func tile_sum(mask: int) -> int:
	var total := 0
	for i in range(9):
		if mask & (1 << i):
			total += i + 1
	return total

static func legal(mask: int, total: int) -> Array[int]:
	var result: Array[int] = []
	var subset := mask
	while subset > 0:
		if tile_sum(subset) == total:
			result.append(subset)
		subset = (subset - 1) & mask
	return result

static func count(mask: int, rolls: Array, step: int, memo: Dictionary) -> int:
	if step == rolls.size():
		return 1 if mask == 0 else 0
	var key := "%d:%d" % [mask, step]
	if memo.has(key):
		return int(memo[key])
	var result := 0
	for subset in legal(mask, int(rolls[step])):
		result += count(mask ^ subset, rolls, step + 1, memo)
	memo[key] = result
	return result

static func hint(mask: int, rolls: Array, step: int) -> int:
	if step >= rolls.size():
		return 0
	var memo := {}
	for subset in legal(mask, int(rolls[step])):
		if count(mask ^ subset, rolls, step + 1, memo) > 0:
			return subset
	return 0

static func safe_count(mask: int, rolls: Array, step: int) -> Array[int]:
	var result: Array[int] = [0, 0]
	if step >= rolls.size():
		return result
	var memo := {}
	for subset in legal(mask, int(rolls[step])):
		result[1] += 1
		if count(mask ^ subset, rolls, step + 1, memo) > 0:
			result[0] += 1
	return result

static func load_puzzles() -> Array:
	var data = JSON.parse_string(FileAccess.get_file_as_string("res://content/puzzles.json"))
	if not data is Dictionary or int(data.get("schema", 0)) != 1:
		return []
	return data.get("puzzles", [])

static func daily_index(day: int, size: int) -> int:
	return posmod(day, size) if size > 0 else -1

static func challenge(puzzle: Dictionary) -> String:
	var labels := PackedStringArray()
	for roll in puzzle["rolls"]:
		labels.append(str(int(roll)))
	return "Box Forecast #%d\nTiles: 1 2 3 4 5 6 7 8 9\nRolls: %s\nCross out unused tiles adding to each roll, in order. Can you close all nine? Reply with your groups; no app needed." % [int(puzzle["id"]), " / ".join(labels)]
