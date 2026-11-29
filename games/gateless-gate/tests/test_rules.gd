extends SceneTree
## Rules checks for The Gateless Gate: each koan feature, refusals and attempts,
## stillness progress, pace, hints, invalid input, determinism, and the twist policy
## comparison per level (goal-seeking policy against letting-go policy).

const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")
const Search = preload("res://tests/room_search.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_structure()
	_check_gate()
	_check_return()
	_check_stillness()
	_check_echoes()
	_check_mirror()
	_check_rotate()
	_check_key()
	_check_chest()
	_check_guardian()
	_check_invalid_input()
	_check_hints()
	_check_pace()
	_check_determinism()
	_check_twist_policies()
	print("Gateless Gate rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _play(index: int, steps: Array, gentle: bool = false) -> Dictionary:
	var state: Dictionary = Rules.new_room(index, gentle)
	var refused: int = 0
	for step in steps:
		var verb: String = str(step[0])
		if verb == "tick":
			state = Rules.step(state, float(step[1]))
			continue
		var arg: Variant = step[1] if step.size() > 1 else null
		var result: Dictionary = Rules.act(state, verb, arg)
		if not bool(result["ok"]):
			refused += 1
		state = result["state"]
	return {"state": state, "refused": refused}


func _check_structure() -> void:
	expect(Rules.room_count() == 24, "twenty-four rooms")
	expect(Rules.new_room(99)["room"] == 23, "room index clamps high")
	expect(Rules.new_room(-3)["room"] == 0, "room index clamps low")
	for index in range(Rules.room_count()):
		var state: Dictionary = Rules.new_room(index)
		expect(state["pos"] == state["start"] and not Rules.is_solved(state),
			"room %d starts unsolved at its start" % (index + 1))
	expect(Rules.mirror_active(Rules.new_room(5)), "mirror room starts with the glass up")
	expect(not Rules.mirror_active(Rules.new_room(0)), "gate room has no glass")


func _check_gate() -> void:
	var shut: Dictionary = _play(0, [["up"]])
	expect(not bool(shut["state"]["solved"]) and shut["refused"] == 1, "gate: pushing at the shut gate is refused")
	expect(int(shut["state"]["failures"]) == 1, "gate: a refused push at the gate counts as an attempt")
	expect(bool(_play(0, [["down"]])["state"]["gate_open"]), "gate: walking away opens it")
	expect(bool(_play(0, [["down"], ["up"]])["state"]["gate_open"]), "gate: standing near it keeps it open")
	var closing: Dictionary = _play(0, [["down"], ["left"], ["up"]])["state"]
	expect(not bool(closing["gate_open"]), "gate: approaching from two squares away closes it")
	expect(Rules.is_solved(_play(0, [["down"], ["up"], ["up"]])["state"]), "gate: walk away, return, pass")


func _check_return() -> void:
	var first: Dictionary = _play(1, [["up"]])["state"]
	expect(not bool(first["returned"]), "return: leaving the start is not yet a return")
	var back: Dictionary = _play(1, [["down"], ["up"]])["state"]
	expect(bool(back["returned"]), "return: stepping back onto the start counts")
	expect(not Rules.exit_open(_play(1, [["up"], ["up"]])["state"]), "return: the way stays shut without a return")


func _check_stillness() -> void:
	expect(not bool(_play(2, [["tick", 5.9]])["state"]["revealed"]), "stillness: 5.9 seconds is not enough")
	expect(bool(_play(2, [["tick", 6.0]])["state"]["revealed"]), "stillness: six idle seconds reveal the way")
	expect(bool(_play(2, [["tick", 6.0], ["right"]])["state"]["revealed"]), "stillness: the reveal stays once it happens")
	var fight: Array = []
	for verb in ["right", "up", "right", "up", "right", "up", "right", "up"]:
		fight.append([verb])
		fight.append(["tick", 1.0])
	expect(not bool(_play(2, fight)["state"]["revealed"]), "stillness: pressing every second never reveals the way")
	var wait_only: Dictionary = _play(2, [["tick", 3.0], ["wait"], ["tick", 3.0]])["state"]
	expect(bool(wait_only["revealed"]), "stillness: WAIT does not reset the count")
	var refused_tap: Dictionary = _play(2, [["tick", 3.0], ["left"], ["tick", 3.0]])["state"]
	expect(bool(refused_tap["revealed"]), "stillness: a refused wall press does not reset the count")
	var moved: Dictionary = _play(2, [["tick", 5.0], ["right"], ["tick", 5.0]])["state"]
	expect(not bool(moved["revealed"]), "stillness: an accepted move starts the count again")
	var gentle: Dictionary = _play(2, [["tick", 4.0]], true)["state"]
	expect(bool(gentle["revealed"]), "stillness: gentle pace needs less stillness")
	var last: float = -1.0
	var rises: bool = true
	var idle: Dictionary = Rules.new_room(2)
	for _tick in range(5):
		idle = Rules.step(idle, 1.0)
		var fraction: float = Rules.still_fraction(idle)
		rises = rises and fraction > last
		last = fraction
	expect(rises, "stillness: the ring fills while idle")
	var reset: Dictionary = Rules.act(idle, "right")["state"]
	expect(Rules.still_fraction(reset) == 0.0, "stillness: an accepted press empties the ring")
	expect(not Rules.has_kind(Rules.new_room(0), "stillness") and Rules.still_fraction(Rules.new_room(0)) == 0.0,
		"stillness: rooms without idle time show no ring")
	expect(Rules.seconds_left(Rules.new_room(2)) == Rules.WAIT_STANDARD, "stillness: the full count shows before any idle time")


func _check_echoes() -> void:
	var first: Dictionary = _play(8, [["right"]])["state"]
	expect(bool(first["echo_loud"]), "echoes: a move makes the room loud")
	var blocked: Dictionary = _play(8, [["right"], ["right"], ["right"]])
	expect(int(blocked["refused"]) == 2 and Vector2i(blocked["state"]["pos"]) == Vector2i(1, 2),
		"echoes: a crowded square refuses entry while loud")
	var passed: Dictionary = _play(8, [["right"], ["tick", 1.0], ["right"]])["state"]
	expect(Vector2i(passed["pos"]) == Vector2i(2, 2), "echoes: idle time quiets the crowd and lets you through")


func _check_mirror() -> void:
	var manual: Dictionary = Rules.new_room(5)
	manual["pos"] = Vector2i(2, 4)
	expect(Vector2i(Rules.act(manual, "right")["state"]["pos"]) == Vector2i(1, 4),
		"mirror: right moves the figure left while the glass is up")
	var facing: Dictionary = Rules.new_room(5)
	facing["pos"] = Vector2i(0, 3)
	var glass_block: Dictionary = Rules.act(facing, "down")
	expect(not bool(glass_block["ok"]) and str(glass_block["reason"]).find("glass") != -1,
		"mirror: a press into the glass wall is refused and says so")
	expect(int(glass_block["state"]["failures"]) == 1, "mirror: a glass refusal counts as an attempt")
	expect(not bool(Rules.act(_play(5, [["up"]])["state"], "sit")["ok"]), "mirror: sitting straight after a press is refused")
	expect(bool(_play(5, [["tick", 1.0], ["sit"]])["state"]["mirror_off"]),
		"mirror: rest, then sit, clears the glass")
	var cleared: Dictionary = _play(5, [["tick", 1.0], ["sit"]])["state"]
	expect(Rules.blocking_walls(cleared).is_empty(), "mirror: sitting clears the glass wall with it")
	expect(Vector2i(Rules.act(cleared, "right")["state"]["pos"]) == Vector2i(1, 4),
		"mirror: after sitting, right moves right")


func _check_rotate() -> void:
	var turned: Dictionary = _play(6, [["right"], ["right"]])
	expect(int(turned["refused"]) == 1 and Vector2i(turned["state"]["pos"]) == Vector2i(1, 4),
		"rotate: after one step the same press turns and meets the edge")
	var rotated: Dictionary = _play(6, [["tick", 0.5]])["state"]
	expect(bool(rotated["rotating"]), "rotate: the floor keeps turning until sitting")
	var still: Dictionary = _play(6, [["sit"], ["right"]])["state"]
	expect(not bool(still["rotating"]) and Vector2i(still["pos"]) == Vector2i(1, 4),
		"rotate: sitting stops the turning, so a press goes where it points")


func _check_key() -> void:
	var picked: Dictionary = _play(7, [["right"], ["right"]])["state"]
	expect(String(picked["held"]) == "key" and picked["key"] == Rules.NONE, "key: stepping onto it picks it up")
	var carried: Dictionary = _play(7, [["right"], ["right"], ["up"], ["up"], ["up"], ["up"]])["state"]
	expect(not Rules.exit_open(carried), "key: carrying it to the pad does not open the way")
	var dropped: Dictionary = _play(7, [["right"], ["right"], ["up"], ["up"], ["up"], ["up"], ["put_down"]])["state"]
	expect(Vector2i(dropped["key"]) == Vector2i(2, 0) and String(dropped["held"]) == "",
		"key: putting it down on the pad leaves it there")
	expect(Rules.exit_open(dropped), "key: a key that lies on the pad opens the way")
	expect(not bool(Rules.act(Rules.new_room(7), "put_down")["ok"]), "key: putting down with empty hands is refused")


func _check_chest() -> void:
	var far: Dictionary = Rules.new_room(3)
	far["pos"] = Vector2i(0, 0)
	expect(not bool(Rules.act(far, "open_chest")["ok"]), "chest: cannot open it from afar")
	var toggled: Dictionary = _play(3, [["open_chest"], ["close_chest"]])["state"]
	expect(not bool(toggled["chest_open"]) and bool(toggled["key_seen"]),
		"chest: lifting the lid shows the key, and the lid can be shut again")
	expect(not bool(_play(3, [["open_chest"], ["right"], ["right"], ["up"], ["up"], ["up"], ["up"]])["state"]["solved"]),
		"chest: an open lid keeps the way shut")
	expect(Rules.is_solved(_play(3, [["open_chest"], ["close_chest"], ["right"], ["up"], ["up"], ["up"], ["right"]])["state"]),
		"chest: shut the lid, walk off, and the way opens")


func _check_guardian() -> void:
	var grasp: Dictionary = _play(4, [["right"], ["right"]])["state"]
	expect(String(grasp["held"]) == "staff", "guardian: stepping onto the staff picks it up")
	expect(not bool(Rules.act(grasp, "sit")["ok"]), "guardian: sitting while holding the staff is refused")
	var held_refused: Dictionary = _play(4, [["right"], ["right"], ["up"]])
	expect(int(held_refused["refused"]) == 1, "guardian: a press while carrying the staff is refused")
	var bowed: Dictionary = _play(4, [["sit"]])["state"]
	expect(bool(bowed["bowed"]) and bowed["guardian"] == Rules.NONE, "guardian: sitting empty-handed bows it aside")


func _check_invalid_input() -> void:
	var before: Dictionary = Rules.new_room(0)
	var snapshot: Dictionary = before.duplicate(true)
	var unknown: Dictionary = Rules.act(before, "jump")
	expect(not bool(unknown["ok"]) and unknown["state"] == snapshot, "an unknown press changes nothing")
	expect(before == snapshot, "acting does not mutate the input")
	expect(not bool(Rules.act(before, "tap", "two")["ok"]), "a tap without a square is refused")
	var edge: Dictionary = Rules.new_room(1)
	edge["pos"] = Vector2i(0, 0)
	expect(not bool(Rules.act(edge, "left")["ok"]), "leaving the board is refused")
	expect(Rules.step(before, NAN) == before, "a NaN time step changes nothing")
	expect(Rules.step(before, -1.0) == before, "a negative time step changes nothing")
	expect(is_equal_approx(float(Rules.step(before, 1000.0)["elapsed"]), Rules.MAX_DT), "one huge step is capped")
	var passed: Dictionary = _play(0, [["down"], ["up"], ["up"]])["state"]
	expect(not bool(Rules.act(passed, "up")["ok"]), "a passed room accepts no further presses")
	expect(Rules.step(passed, 5.0) == passed, "a passed room stops its clock")


func _check_hints() -> void:
	var fresh: Dictionary = Rules.new_room(0)
	expect(not Rules.hint_ready(fresh) and not bool(Rules.hint(fresh)["ok"]), "no hint at the start")
	var three: Dictionary = _play(0, [["up"], ["up"], ["up"]])["state"]
	expect(int(three["failures"]) == 3 and not Rules.hint_ready(three), "no hint after three failed attempts")
	var four: Dictionary = _play(0, [["up"], ["up"], ["up"], ["up"]])["state"]
	expect(Rules.hint_ready(four), "a hint is offered after four failed attempts")
	var nudged: Dictionary = Rules.hint(four)["state"]
	expect(Rules.hint_text(nudged) != "" and int(nudged["hints"]) == 1, "the first hint shows a nudge")
	expect(Rules.hint_text(nudged) != Rules.hint_text(Rules.hint(nudged)["state"]), "the second hint goes further")
	expect(not Rules.hint_ready(Rules.hint(nudged)["state"]), "hints stop at the limit")
	var wandering: Dictionary = Rules.new_room(3)
	for _move in range(Rules.HINT_STUCK_MOVES + 2):
		wandering = Rules.act(wandering, "right" if _move % 2 == 0 else "left")["state"]
	expect(Rules.hint_ready(wandering), "forty moves without progress also offer a hint (first step sets a milestone)")
	var progress: Dictionary = _play(4, [["open_chest"], ["close_chest"]])["state"]
	expect(int(progress["stuck"]) == 0, "a real change of the room resets the no-progress count")


func _check_pace() -> void:
	var never_stricter: bool = true
	for index in range(Rules.room_count()):
		never_stricter = never_stricter and Rules.wait_for(true) <= Rules.wait_for(false)
	expect(never_stricter and Rules.WAIT_GENTLE < Rules.WAIT_STANDARD, "gentle pace is never stricter than standard")
	expect(Rules.set_pace(Rules.new_room(2), true)["state"]["wait_needed"] == Rules.WAIT_GENTLE,
		"set_pace applies the gentle count")
	expect(Rules.set_pace(Rules.new_room(2), false)["state"]["wait_needed"] == Rules.WAIT_STANDARD,
		"set_pace returns to the standard count")


func _check_determinism() -> void:
	var sequence: Array = [["right"], ["right"], ["up"], ["up"], ["up"], ["up"], ["put_down"]]
	expect(_play(7, sequence)["state"] == _play(7, sequence)["state"], "the same presses give the same state")
	expect(_play(2, [["tick", 6.0]])["state"] == _play(2, [["tick", 6.0]], false)["state"],
		"time passes the same way for the same pace")


## Twist evidence, per level: the goal-seeking policy (goal-only presses) against the
## letting-go policy (the presses that actually pass the room). Asserted per level.
func _check_twist_policies() -> void:
	var goal_passes: int = 0
	var letting_go_passes: int = 0
	for index in range(Rules.room_count()):
		var start: Dictionary = Rules.new_room(index)
		var goal: Array = Search.search(start, true, Search.GOAL_VERBS)["path"]
		var letting: Array = Search.search(start, false, Search.ALL_VERBS)["path"]
		if not goal.is_empty():
			goal_passes += 1
		if not letting.is_empty():
			letting_go_passes += 1
		expect(goal.is_empty(), "level %d: the goal-seeking policy does not pass it" % (index + 1))
		expect(not letting.is_empty(), "level %d: the letting-go policy passes it" % (index + 1))
	print("twist evidence: goal-seeking policy passes %d of %d levels; letting-go policy passes %d of %d"
		% [goal_passes, Rules.room_count(), letting_go_passes, Rules.room_count()])
