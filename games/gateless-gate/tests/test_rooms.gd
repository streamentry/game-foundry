extends SceneTree
## Per-room twist proof for The Gateless Gate.
## For every room: goal-seeking presses alone never pass it; the same room with its
## koan requirements already met is navigable by goal-seeking presses; the full set
## of presses (including SIT, PUT DOWN, the chest and idle time) does pass it, and
## the solution contains the room's declared koan. Also checks the difficulty ramp
## and that no riddle contains its own solution words.

const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")
const Search = preload("res://tests/room_search.gd")

var checks: int = 0
var failures: int = 0
var report: Array = []


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var count: int = RoomData.count()
	expect(count == 24, "the gate has 24 rooms")
	expect(Rules.room_count() == count, "rules and room data agree on the count")
	var previous_kinds: int = 0
	var ramp_ok: bool = true
	for index in range(count):
		var def: Dictionary = RoomData.definition(index)
		var kinds: Array = def["kinds"]
		ramp_ok = ramp_ok and kinds.size() >= previous_kinds
		previous_kinds = kinds.size()
		_check_room(index, def)
	expect(ramp_ok, "rooms run from simplest (one koan) to most combined (several koans)")
	_check_ramp_counts()
	_check_riddles()
	print("Rooms table (room | koan | goal-only states | full-search states | shortest solution length):")
	for line in report:
		print(line)
	print("Gateless Gate rooms: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_room(index: int, def: Dictionary) -> void:
	var name: String = str(def["name"])
	var label: String = "room %d (%s)" % [index + 1, name]
	var start: Dictionary = Rules.new_room(index)
	var exit_cell: Vector2i = def["exit"]
	expect(not Rules.is_solved(start), "%s: starts unsolved" % label)
	expect(not (def["walls"] as Array).has(exit_cell), "%s: exit is not inside a wall" % label)

	var goal: Dictionary = Search.search(start, true, Search.GOAL_VERBS)
	expect((goal["path"] as Array).is_empty(), "%s: goal-seeking presses never pass the room" % label)

	var control: Dictionary = Search.cleared(index)
	var navigable: Dictionary = Search.search(control, false, Search.MOVES_ONLY)
	expect(not (navigable["path"] as Array).is_empty(),
		"%s: with the koan met, plain moves can walk the figure to the exit (layout is navigable)" % label)

	var full: Dictionary = Search.search(start, false, Search.ALL_VERBS)
	var path: Array = full["path"]
	expect(not path.is_empty(), "%s: the full set of presses passes the room" % label)
	var koan: Array = def["koan"]
	for need in koan:
		expect(_path_has(index, start, path, str(need)), "%s: the solution uses '%s'" % [label, need])

	var no_time: Dictionary = Search.search(start, false, Search.MOVES_ONLY)
	if koan.has("tick"):
		expect((no_time["path"] as Array).is_empty(),
			"%s: moves alone (no idle time) never pass the room" % label)
		if _pure_time(def):
			var with_time: Dictionary = Search.search(start, false, ["up", "down", "left", "right", "tick"])
			expect(not (with_time["path"] as Array).is_empty(),
				"%s: idle time with moves passes the room" % label)

	report.append("%2d %-26s %-30s %6d %6d %4d  %s" % [
		index + 1, name, RoomData.kind_label(def["kinds"]), int(goal["states"]), int(full["states"]),
		path.size(), " ".join(PackedStringArray(path)),
	])


## True when every koan of the room is idle time (no SIT, PUT DOWN or chest).
func _pure_time(def: Dictionary) -> bool:
	for kind in def["kinds"]:
		if kind != "stillness" and kind != "echoes":
			return false
	return true


## Does the shortest solution contain the named koan step?
func _path_has(index: int, start: Dictionary, path: Array, need: String) -> bool:
	match need:
		"walk away":
			return Search.path_has_away_move(index, start, path)
		"tick":
			return path.has("tick")
		"sit":
			return path.has("sit")
		"put_down":
			return path.has("put_down")
		"open":
			return path.has("open_chest")
		"close":
			return path.has("close_chest")
	return false


func _check_ramp_counts() -> void:
	var one: int = 0
	var two: int = 0
	var three: int = 0
	for index in range(RoomData.count()):
		match (RoomData.definition(index)["kinds"] as Array).size():
			1:
				one += 1
			2:
				two += 1
			_:
				three += 1
	print("ramp: %d single-koan rooms, %d two-koan rooms, %d three-koan rooms" % [one, two, three])
	expect(one >= 12 and two >= 6 and three >= 1, "the ramp has single, paired and combined rooms")


## No riddle may contain the solution words of its own room (whole-word match).
func _check_riddles() -> void:
	for index in range(RoomData.count()):
		var def: Dictionary = RoomData.definition(index)
		var text: String = " " + _plain(str(def["riddle"])) + " "
		for word in def["words"]:
			var needle: String = " " + _plain(str(word)) + " "
			expect(text.find(needle) == -1,
				"room %d: the riddle does not give away '%s'" % [index + 1, word])


func _plain(text: String) -> String:
	var out: String = ""
	for ch in text.to_lower():
		var code: int = ch.unicode_at(0)
		var is_letter: bool = (code >= 97 and code <= 122) or (code >= 48 and code <= 57)
		out += ch if is_letter else " "
	var parts: PackedStringArray = out.split(" ", false)
	return " ".join(parts)
