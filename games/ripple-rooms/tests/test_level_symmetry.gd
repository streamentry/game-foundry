extends SceneTree
## No duplicate levels (QA checklist L3). Two Ripple Rooms boards are the same puzzle when one
## becomes the other under a rotation or reflection of the 4x4 grid. Room ids are interchangeable
## (only which squares share a room matters), so rooms are relabelled by first appearance.
## Digits are NOT interchangeable here: a room of size 3 holds 1..3, so givens keep their digits.
const Factory = preload("res://scripts/level_factory.gd")
var checks: int = 0
var failures: int = 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func _initialize() -> void:
	var keys: Dictionary = {}
	for level_index in range(Factory.COUNT):
		var key: String = _canonical(Factory.make(level_index))
		if keys.has(key):
			expect(false, "level %d repeats level %d (same puzzle under rotation, reflection or room relabelling)" % [level_index + 1, int(keys[key]) + 1])
		else:
			keys[key] = level_index
	expect(keys.size() == Factory.COUNT, "all %d levels have distinct canonical keys (found %d)" % [Factory.COUNT, keys.size()])

	# The helper itself: every symmetry and every room relabelling keeps a level's key.
	for level_index in range(Factory.COUNT):
		var board: Dictionary = Factory.make(level_index)
		var key: String = _canonical(board)
		for k in range(8):
			expect(_canonical(_transform(board, k)) == key,
				"level %d keeps its key under symmetry %d" % [level_index + 1, k])
		expect(_canonical(_relabel(board)) == key, "level %d keeps its key when room ids are renamed" % (level_index + 1))

	# A planted rotated copy is caught, and changing one given makes a different puzzle.
	var copy: Dictionary = _transform(Factory.make(0), 3)
	expect(_canonical(copy) == _canonical(Factory.make(0)), "a rotated copy of level 1 is recognised as the same puzzle")
	var changed: Dictionary = Factory.make(0)
	changed["givens"][0] = [changed["givens"][0][0], 1 + (int(changed["givens"][0][1]) % 2)]
	expect(_canonical(changed) != _canonical(Factory.make(0)), "changing one given digit makes a different puzzle")

	print("Level symmetry: %d checks, %d failures, %d distinct keys" % [checks, failures, keys.size()])
	quit(0 if failures == 0 else 1)

## Square index for one of the 8 symmetries of a 4x4 board (0 = identity, 1-3 rotations, 4-7 reflections).
@warning_ignore("integer_division")
func _map(p: int, k: int) -> int:
	var r: int = p / 4
	var c: int = p % 4
	var moves: Array = [[r, c], [c, 3 - r], [3 - r, 3 - c], [3 - c, r],
		[r, 3 - c], [3 - r, c], [c, r], [3 - c, 3 - r]]
	return int(moves[k][0]) * 4 + int(moves[k][1])

func _transform(board: Dictionary, k: int) -> Dictionary:
	var rooms: Array = []
	for room in board["rooms"]:
		var moved: Array = []
		for p in room:
			moved.append(_map(int(p), k))
		rooms.append(moved)
	var givens: Array = []
	for pair in board["givens"]:
		givens.append([_map(int(pair[0]), k), int(pair[1])])
	return {"name": board["name"], "size": board["size"], "rooms": rooms, "givens": givens}

## Same board with its rooms listed in reverse order (room ids are only labels).
func _relabel(board: Dictionary) -> Dictionary:
	var rooms: Array = board["rooms"].duplicate()
	rooms.reverse()
	return {"name": board["name"], "size": board["size"], "rooms": rooms, "givens": board["givens"]}

## Smallest text over all 8 symmetries. Within one symmetry each square is labelled with its room
## number, where rooms are numbered by first appearance in reading order, then its given digit.
func _canonical(board: Dictionary) -> String:
	var best: String = ""
	for k in range(8):
		var room_of: Array = []
		room_of.resize(16)
		room_of.fill(-1)
		for i in range(board["rooms"].size()):
			for p in board["rooms"][i]:
				room_of[_map(int(p), k)] = i
		var digit_of: Array = []
		digit_of.resize(16)
		digit_of.fill(0)
		for pair in board["givens"]:
			digit_of[_map(int(pair[0]), k)] = int(pair[1])
		var labels: Dictionary = {}
		var parts: Array = []
		for q in range(16):
			var room: int = int(room_of[q])
			if not labels.has(room):
				labels[room] = labels.size()
			parts.append("%d:%d" % [int(labels[room]), int(digit_of[q])])
		var text: String = ",".join(parts)
		if k == 0 or text < best:
			best = text
	return best
