extends SceneTree
## Rules checks for The Gateless Gate: paradox solutions, goal-seeking traps,
## stillness timing, invalid input, hints and determinism.

const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")

## Presses a player can make in the search: everything except SIT. Time passes
## only through the wait_time verb, which is a full WAIT_NORMAL of stillness.
const MOVE_VERBS: Array = ["up", "down", "left", "right"]
const NON_SIT_VERBS: Array = ["up", "down", "left", "right", "put_down", "open_chest",
	"close_chest", "wait_time"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _play(index: int, steps: Array, slow: bool = false) -> Dictionary:
	var state: Dictionary = Rules.new_room(index, slow)
	var refused: int = 0
	for step in steps:
		var verb: String = str(step[0])
		if verb == "step":
			state = Rules.step(state, float(step[1]))
			continue
		var arg: Variant = step[1] if step.size() > 1 else null
		var result: Dictionary = Rules.act(state, verb, arg)
		if not bool(result["ok"]):
			refused += 1
		state = result["state"]
	return {"state": state, "refused": refused}


func _solved(index: int, steps: Array) -> bool:
	return Rules.is_solved(_play(index, steps)["state"])


func _paradox_sequences() -> Array:
	return [
		[["down"], ["up"], ["up"]],
		[["right"], ["right"], ["put_down"], ["sit"], ["up"], ["up"], ["up"], ["up"]],
		[["step", 6.0], ["right"], ["right"], ["right"], ["right"], ["up"], ["up"], ["up"], ["up"]],
		[["step", 1.0], ["sit"], ["up"], ["up"], ["up"], ["up"], ["right"], ["right"], ["right"], ["right"]],
		[["down"], ["right"], ["right"], ["up"], ["up"], ["up"], ["up"]],
		[["down"], ["down"]],
	]


func _goal_sequences() -> Array:
	return [
		[["up"], ["up"], ["up"]],
		[["right"], ["right"], ["up"], ["up"], ["up"], ["up"]],
		[["right"], ["step", 1.0], ["up"], ["step", 1.0], ["right"], ["step", 1.0], ["up"],
			["step", 1.0], ["right"], ["step", 1.0], ["up"], ["step", 1.0], ["right"],
			["step", 1.0], ["up"]],
		[["right"], ["right"], ["right"], ["right"], ["up"], ["up"], ["up"], ["up"]],
		[["open_chest"], ["down"], ["right"], ["right"], ["up"], ["up"], ["up"], ["up"]],
		[["left"], ["left"], ["up"], ["up"], ["right"], ["right"], ["right"], ["right"],
			["down"], ["down"]],
	]


func _apply_verb(state: Dictionary, verb: String) -> Dictionary:
	if verb == "wait_time":
		return Rules.act(Rules.step(state, Rules.WAIT_NORMAL), "wait")
	return Rules.act(state, verb)


func _state_key(state: Dictionary) -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [state["pos"], state["held"], state["staff"],
		state["guardian"], state["mirror_off"], state["gate_open"], state["revealed"],
		state["chest_open"], state["left_chest"], state["bowed"]]


## Breadth-first search over every reachable player state from `start`, using only
## `verbs`. Returns the cells the figure can stand on, the number of distinct states,
## and the shortest verb list that solves the room (empty when no route does).
func _search(start: Dictionary, verbs: Array) -> Dictionary:
	var seen: Dictionary = {_state_key(start): true}
	var cells: Dictionary = {start["pos"]: true}
	var queue: Array = [{"state": start, "path": []}]
	var head: int = 0
	while head < queue.size():
		var node: Dictionary = queue[head]
		head += 1
		for verb in verbs:
			var next: Dictionary = _apply_verb(node["state"], str(verb))["state"]
			var key: String = _state_key(next)
			if seen.has(key):
				continue
			seen[key] = true
			var path: Array = node["path"] + [verb]
			cells[next["pos"]] = true
			if Rules.is_solved(next):
				return {"cells": cells, "states": seen.size(), "solved_path": path}
			queue.append({"state": next, "path": path})
	return {"cells": cells, "states": seen.size(), "solved_path": []}


func _words(verbs: Array) -> String:
	var text: String = ""
	for verb in verbs:
		text += str(verb) + " "
	return text.strip_edges()


func _initialize() -> void:
	_check_structure()
	_check_gate_room()
	_check_guardian_room()
	_check_stillness_room()
	_check_mirror_room()
	_check_all_rooms()
	_check_chest_room()
	_check_entrance_room()
	_check_invalid_input()
	_check_clock_and_hints()
	_check_sequences()
	print("Gateless Gate rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_structure() -> void:
	expect(Rules.room_count() == 6, "six rooms in the gate")
	expect(RoomData.count() == Rules.room_count(), "room data and rules agree on count")
	var all_start_ok: bool = true
	var all_exit_ok: bool = true
	for index in range(Rules.room_count()):
		var state: Dictionary = Rules.new_room(index)
		all_start_ok = all_start_ok and state["pos"] == state["start"] and not bool(state["solved"])
		var exit_cell: Vector2i = state["exit"]
		all_exit_ok = all_exit_ok and exit_cell.x >= 0 and exit_cell.y >= 0 \
			and exit_cell.x < RoomData.SIZE and exit_cell.y < RoomData.SIZE \
			and not state["walls"].has(exit_cell) and not state["mirror_walls"].has(exit_cell)
	expect(all_start_ok, "every room starts unsolved at its start cell")
	expect(all_exit_ok, "every exit is on the board and not inside a wall")
	expect(Rules.new_room(3)["mirror_walls"].size() == 5, "the mirror room has its reflected wall line")
	expect((Rules.new_room(0)["mirror_walls"] as Array).is_empty(), "only the mirror room has reflected walls")
	expect(Rules.new_room(99)["room"] == 5, "room index clamps high")
	expect(Rules.new_room(-3)["room"] == 0, "room index clamps low")


func _check_gate_room() -> void:
	expect(not _solved(0, _goal_sequences()[0]), "gate: pushing at the gate does not solve it")
	var refused: int = _play(0, _goal_sequences()[0])["refused"]
	expect(refused == 3, "gate: each push at the shut gate is refused")
	expect(_solved(0, _paradox_sequences()[0]), "gate: walk away, step back, pass solves it")
	expect(_play(0, _paradox_sequences()[0])["refused"] == 0, "gate: paradox has no refused step")
	expect(_solved(0, [["left"], ["right"], ["up"]]), "gate: a sideways walk away also opens it")
	expect(bool(_play(0, [["down"]])["state"]["gate_open"]),
		"gate: stepping away opens the gate")
	expect(bool(_play(0, [["down"], ["up"]])["state"]["gate_open"]),
		"gate: standing next to the gate keeps it open")
	var approach: Dictionary = _play(0, [["down"], ["left"], ["up"]])["state"]
	expect(not bool(approach["gate_open"]), "gate: walking back toward it from afar closes it")
	var closed_walk: Dictionary = _play(0, [["down"], ["left"], ["up"], ["right"], ["up"]])
	expect(not Rules.is_solved(closed_walk["state"]) and closed_walk["refused"] == 1,
		"gate: a closed gate refuses the final step after an approach")


func _check_guardian_room() -> void:
	var grasp: Dictionary = _play(1, [["right"], ["right"]])["state"]
	expect(grasp["held"] == "staff", "guardian: stepping onto the staff picks it up")
	expect(not _solved(1, _goal_sequences()[1]), "guardian: grasping and pushing does not solve it")
	expect(_play(1, _goal_sequences()[1])["refused"] == 4,
		"guardian: every push while holding the staff is refused")
	expect(not bool(_play(1, [["right"], ["right"], ["sit"]])["state"]["bowed"]),
		"guardian: sitting while holding the staff does not bow the guardian")
	var lowered: Dictionary = _play(1, [["right"], ["right"], ["put_down"], ["up"], ["up"]])["state"]
	expect(Vector2i(lowered["pos"]) == Vector2i(2, 3), "guardian: put down alone still stops at the guardian")
	expect(not Rules.is_solved(lowered), "guardian: putting the staff down alone is not enough")
	var bowed: Dictionary = _play(1, [["right"], ["right"], ["put_down"], ["sit"]])["state"]
	expect(bool(bowed["bowed"]) and bowed["guardian"] == Rules.NONE,
		"guardian: put down, then sit, makes it bow aside")
	expect(_solved(1, _paradox_sequences()[1]), "guardian: put down and sit solves it")
	expect(_play(1, _paradox_sequences()[1])["refused"] == 0, "guardian: paradox has no refused step")
	var first: Dictionary = _play(1, _paradox_sequences()[1])["state"]
	var second: Dictionary = _play(1, _paradox_sequences()[1])["state"]
	expect(first == second, "guardian: same actions give the same state")


func _check_stillness_room() -> void:
	var fight: Array = []
	for verb in ["right", "up", "right", "up", "right", "up", "right", "up"]:
		fight.append([verb])
		fight.append(["step", 1.0])
	var fought: Dictionary = _play(2, fight)["state"]
	expect(not bool(fought["revealed"]) and not Rules.is_solved(fought),
		"stillness: pressing every second never reveals the way")
	expect(not _solved(2, _goal_sequences()[2]), "stillness: searching the open exit is refused")
	expect(not bool(_play(2, [["step", 5.9]])["state"]["revealed"]), "stillness: 5.9 seconds is not enough")
	expect(bool(_play(2, [["step", 3.0], ["wait"], ["step", 3.0]])["state"]["revealed"]),
		"stillness: WAIT does not reset the count")
	expect(bool(_play(2, [["step", 3.0], ["fly"], ["step", 3.0]])["state"]["revealed"]),
		"stillness: an unknown press does not reset the count")
	expect(bool(_play(2, [["step", 3.0], ["left"], ["step", 3.0]])["state"]["revealed"]),
		"stillness: a refused wall press does not reset the count")
	expect(not bool(_play(2, [["step", 5.0], ["right"], ["step", 5.0]])["state"]["revealed"]),
		"stillness: a real move starts the count again")
	expect(not bool(_play(2, [["step", 6.0]], true)["state"]["revealed"]),
		"stillness: slow pace asks for longer stillness")
	expect(_solved(2, _paradox_sequences()[2]), "stillness: stillness reveals the way, then it is walked")
	expect(bool(_play(2, [["step", 6.0]])["state"]["revealed"]) and _play(2, [["step", 6.0]])["refused"] == 0,
		"stillness: reveal stays latched and costs no refusal")


func _check_mirror_room() -> void:
	expect(not _solved(3, _goal_sequences()[3]), "mirror: pressing the obvious way does not solve it")
	expect(_play(3, _goal_sequences()[3])["refused"] == 8, "mirror: every obvious press is reversed into a wall")
	var manual: Dictionary = Rules.new_room(3)
	manual["pos"] = Vector2i(2, 4)
	expect(Vector2i(Rules.act(manual, "right")["state"]["pos"]) == Vector2i(1, 4),
		"mirror: right moves the figure left while the mirror holds")
	var facing_glass: Dictionary = Rules.new_room(3)
	facing_glass["pos"] = Vector2i(0, 3)
	var glass_refusal: Dictionary = Rules.act(facing_glass, "down")
	expect(not bool(glass_refusal["ok"]) and str(glass_refusal["reason"]).find("glass") != -1,
		"mirror: a press into the reflected wall is refused and says the glass shows it")
	expect(not bool(Rules.act(_play(3, [["up"]])["state"], "sit")["ok"]),
		"mirror: sitting straight after a press is refused")
	expect(_play(3, [["up"], ["sit"]])["refused"] == 2, "mirror: a sit that comes too soon is refused")
	_check_mirror_hold()
	var rested: Dictionary = _play(3, [["step", 1.0], ["sit"]])["state"]
	expect(bool(rested["mirror_off"]) and not Rules.mirror_active(rested),
		"mirror: stopping and sitting clears the glass")
	expect(Rules.blocking_walls(rested).is_empty(), "mirror: sitting clears the reflected wall with it")
	expect(Vector2i(Rules.act(rested, "right")["state"]["pos"]) == Vector2i(1, 4),
		"mirror: after sitting, right moves the figure right")
	_check_mirror_straight_path(rested)
	expect(_solved(3, _paradox_sequences()[3]), "mirror: rest, sit, then walk straight solves it")
	expect(_play(3, _paradox_sequences()[3])["refused"] == 0, "mirror: paradox has no refused step")


## While the glass is up, the exit is unreachable by any press except SIT.
func _check_mirror_hold() -> void:
	var start: Dictionary = Rules.new_room(3)
	var exit_cell: Vector2i = start["exit"]
	expect(Rules.mirror_active(start), "mirror: the glass is up when the room opens")
	expect(Rules.blocking_walls(start).size() == 5 and Rules.blocking_walls(start).has(Vector2i(2, 2)),
		"mirror: the reflected wall line runs across the room while the glass is up")
	expect(not start["mirror_walls"].has(exit_cell), "mirror: the exit itself is not part of the reflected wall")
	var moves_only: Dictionary = _search(start, MOVE_VERBS)
	expect(not (moves_only["cells"] as Dictionary).has(exit_cell) and (moves_only["solved_path"] as Array).is_empty(),
		"mirror: moves alone never reach the exit while the glass is up")
	var held_back: Dictionary = _search(start, NON_SIT_VERBS)
	expect(not (held_back["cells"] as Dictionary).has(exit_cell),
		"mirror: no sequence of moves, puts, chests or waiting reaches the exit")
	expect((held_back["solved_path"] as Array).is_empty(), "mirror: no sequence without SIT passes the room")
	var lower_rows_only: bool = true
	for cell in (held_back["cells"] as Dictionary).keys():
		lower_rows_only = lower_rows_only and Vector2i(cell).y >= 3
	expect(lower_rows_only and (held_back["cells"] as Dictionary).size() == 10,
		"mirror: while the glass is up the figure is confined to the lower two rows")
	print("mirror room, glass up: %d states, %d reachable cells, exit reachable: false" % [
		int(held_back["states"]), (held_back["cells"] as Dictionary).size()])


## After SIT the glass and its wall are gone; the shortest route is eight straight steps.
func _check_mirror_straight_path(rested: Dictionary) -> void:
	var straight: Dictionary = _search(rested, MOVE_VERBS)
	var path: Array = straight["solved_path"]
	var only_up_and_right: bool = true
	for verb in path:
		only_up_and_right = only_up_and_right and (verb == "up" or verb == "right")
	expect(path.size() == 8 and only_up_and_right,
		"mirror: after sitting, the shortest route is eight straight up and right steps")
	var replay: Dictionary = rested
	var all_accepted: bool = true
	for verb in path:
		var moved: Dictionary = Rules.act(replay, str(verb))
		all_accepted = all_accepted and bool(moved["ok"])
		replay = moved["state"]
	expect(all_accepted and Rules.is_solved(replay), "mirror: replaying that straight route solves the room")


## Every room, goal-seeking presses only (never SIT). The expected column is the
## designed koan route: the gate's walk away, the stillness wait, the chest left shut,
## and the way back in. Rooms guardian and mirror must stay closed without SIT.
func _check_all_rooms() -> void:
	var expected_reachable: Array = [true, false, true, false, true, true]
	for index in range(Rules.room_count()):
		var start: Dictionary = Rules.new_room(index)
		var found: Dictionary = _search(start, NON_SIT_VERBS)
		var path: Array = found["solved_path"]
		var reached: bool = not path.is_empty()
		print("room %d (%s): %d states, exit reachable without SIT: %s, shortest: %s" % [
			index + 1, RoomData.definition(index)["name"], int(found["states"]), str(reached), _words(path)])
		expect(reached == bool(expected_reachable[index]),
			"room %d: goal-seeking presses without SIT match the designed route" % (index + 1))
	var still: Dictionary = _search(Rules.new_room(2), MOVE_VERBS)
	expect((still["solved_path"] as Array).is_empty(),
		"stillness: moves alone, with no time passing, never reveal the way")


func _check_chest_room() -> void:
	expect(not _solved(4, _goal_sequences()[4]), "chest: opening the chest and leaving does not solve it")
	expect(_play(4, _goal_sequences()[4])["refused"] == 1, "chest: the exit is refused after opening")
	expect(_solved(4, _paradox_sequences()[4]), "chest: leave the lid shut, then walk out")
	expect(_play(4, _paradox_sequences()[4])["refused"] == 0, "chest: paradox has no refused step")
	var far_open: Dictionary = Rules.new_room(4)
	far_open["pos"] = Vector2i(0, 0)
	expect(not bool(Rules.act(far_open, "open_chest")["ok"]), "chest: cannot open it from afar")
	var toggled: Dictionary = _play(4, [["open_chest"], ["close_chest"]])["state"]
	expect(not bool(toggled["chest_open"]) and bool(toggled["key_seen"]),
		"chest: the key is seen when the lid is lifted, and the lid can be closed")
	expect(_solved(4, [["open_chest"], ["close_chest"], ["down"], ["right"], ["right"],
			["up"], ["up"], ["up"], ["up"]]),
		"chest: closing the lid again restores the way out")


func _check_entrance_room() -> void:
	expect(not _solved(5, _goal_sequences()[5]), "entrance: searching the corners does not solve it")
	expect(_solved(5, _paradox_sequences()[5]), "entrance: stepping back onto the way in solves it")


func _check_invalid_input() -> void:
	var before: Dictionary = Rules.new_room(0)
	var snapshot: Dictionary = before.duplicate(true)
	var unknown: Dictionary = Rules.act(before, "jump")
	expect(not bool(unknown["ok"]) and unknown["state"] == snapshot, "unknown action changes nothing")
	expect(before == snapshot, "acting does not mutate the input dictionary")
	var nothing: Dictionary = Rules.act(before, "put_down")
	expect(not bool(nothing["ok"]) and nothing["state"] == snapshot, "putting down nothing is refused")
	var wall: Dictionary = Rules.new_room(0)
	wall["pos"] = Vector2i(0, 3)
	var into_wall: Dictionary = Rules.act(wall, "up")
	expect(not bool(into_wall["ok"]) and into_wall["state"] == wall, "walking into a wall is refused")
	var edge: Dictionary = Rules.new_room(1)
	var off_board: Dictionary = Rules.act(edge, "left")
	expect(not bool(off_board["ok"]) and off_board["state"] == edge, "leaving the board is refused")
	var bad_tap: Dictionary = Rules.act(before, "tap", "two")
	expect(not bool(bad_tap["ok"]), "a tap without a square is refused")
	var self_tap: Dictionary = Rules.act(before, "tap", Vector2i(2, 3))
	expect(not bool(self_tap["ok"]), "tapping the figure's own square is refused")
	var entrance: Dictionary = Rules.new_room(5)
	var tapped: Dictionary = Rules.act(entrance, "tap", Vector2i(2, 4))
	expect(Vector2i(tapped["state"]["pos"]) == Vector2i(2, 3), "tap steps one square toward the target")
	var solved_room: Dictionary = _play(5, _paradox_sequences()[5])["state"]
	var after_solve: Dictionary = Rules.act(solved_room, "up")
	expect(not bool(after_solve["ok"]) and after_solve["state"] == solved_room,
		"a passed room accepts no further moves")
	expect(Rules.step(before, NAN) == before, "a NaN time step changes nothing")
	expect(Rules.step(before, -1.0) == before, "a negative time step changes nothing")
	expect(is_equal_approx(float(Rules.step(before, 1000.0)["elapsed"]), Rules.MAX_DT),
		"one huge time step is capped")
	expect(Rules.step(solved_room, 5.0) == solved_room, "a passed room stops its clock")


func _check_clock_and_hints() -> void:
	var fresh: Dictionary = Rules.new_room(0)
	expect(not bool(Rules.hint(fresh)["ok"]), "hint is not offered at the start")
	var tried: Dictionary = _play(0, [["down"], ["left"], ["right"], ["left"], ["right"], ["left"]])["state"]
	expect(int(tried["attempts"]) == 6 and Rules.hint_ready(tried), "hint is offered after several tries")
	var nudged: Dictionary = Rules.hint(tried)["state"]
	var first_text: String = Rules.hint_text(nudged)
	expect(first_text != "" and first_text != str(RoomData.definition(0)["tip"]),
		"the first hint is a nudge, not an empty line")
	expect(int(nudged["attempts"]) == 6 and float(nudged["still"]) == float(tried["still"]),
		"a hint does not count as a move or reset the clock")
	var second: Dictionary = Rules.hint(nudged)["state"]
	expect(Rules.hint_text(second) != first_text, "the second hint goes further")
	expect(not Rules.hint_ready(second) and not bool(Rules.hint(second)["ok"]), "hints stop at two")
	var waited: Dictionary = fresh
	for _tick in range(5):
		waited = Rules.step(waited, 10.0)
	expect(Rules.hint_ready(waited), "waiting a long while also offers a hint")
	var solved: Dictionary = _play(5, _paradox_sequences()[5])["state"]
	expect(not bool(Rules.hint(solved)["ok"]), "no hint is needed once a room is passed")


func _check_sequences() -> void:
	var paradoxes: Array = _paradox_sequences()
	var all_solved: bool = true
	var all_clean: bool = true
	for index in range(paradoxes.size()):
		var result: Dictionary = _play(index, paradoxes[index])
		all_solved = all_solved and Rules.is_solved(result["state"])
		all_clean = all_clean and int(result["refused"]) == 0
	expect(all_solved, "every room is passed by its paradox sequence")
	expect(all_clean, "no paradox sequence needs a refused step")
	var goals: Array = _goal_sequences()
	var none_solved: bool = true
	for index in range(goals.size()):
		none_solved = none_solved and not _solved(index, goals[index])
	expect(none_solved, "no room is passed by the obvious goal-seeking presses")
	expect(_play(0, paradoxes[0])["state"] == _play(0, paradoxes[0])["state"],
		"gate: determinism holds for repeated play")
	expect(Rules.set_pace(Rules.new_room(2), true)["state"]["wait_needed"] == Rules.WAIT_SLOW,
		"slow pace raises the stillness requirement")
	expect(Rules.set_pace(Rules.new_room(2), false)["state"]["wait_needed"] == Rules.WAIT_NORMAL,
		"normal pace uses the standard stillness requirement")
