extends RefCounted
## Pure rules for The Gateless Gate. No scene, input or OS-time access.
## Every function returns new data: inputs are duplicated and never mutated.
## Time moves only through step(state, dt). There is no randomness, so the same
## actions always give the same result.
##
## Presses: four moves, TAP (a move toward a square), SIT, PUT DOWN, OPEN CHEST,
## CLOSE CHEST and WAIT. A refused press that is a genuine attempt (the room blocks
## the figure, the way is shut, a guardian or glass or crowd stands in the way)
## counts toward hints. Invalid input (unknown verb, bad tap) changes nothing.

const RoomData = preload("res://scripts/room_data.gd")

const NONE: Vector2i = Vector2i(-1, -1)
const WAIT_STANDARD: float = 6.0
const WAIT_GENTLE: float = 4.0
const SIT_STILL_SECONDS: float = 1.0
const ECHO_QUIET_SECONDS: float = 1.0
const HINT_FAILURES: int = 4
const HINT_STUCK_MOVES: int = 40
const HINT_LIMIT: int = 2
const MAX_DT: float = 10.0
const DIRECTIONS: Dictionary = {
	"up": Vector2i(0, -1),
	"down": Vector2i(0, 1),
	"left": Vector2i(-1, 0),
	"right": Vector2i(1, 0),
}
const REQUIRED_KEYS: Array = ["room", "kinds", "pos", "start", "exit", "walls", "held", "solved"]


static func room_count() -> int:
	return RoomData.count()


static func wait_for(gentle: bool) -> float:
	return WAIT_GENTLE if gentle else WAIT_STANDARD


static func new_room(index: int, gentle: bool = false) -> Dictionary:
	var room: int = clampi(index, 0, RoomData.count() - 1)
	var def: Dictionary = RoomData.definition(room)
	var kinds: Array = def["kinds"].duplicate()
	return {
		"room": room,
		"kinds": kinds,
		"start": def["start"],
		"pos": def["start"],
		"exit": def["exit"],
		"walls": def["walls"].duplicate(),
		"mirror_walls": def["mirror_walls"].duplicate(),
		"echoes": def["echoes"].duplicate(),
		"staff": def["staff"],
		"guardian": def["guardian"],
		"chest": def["chest"],
		"key": def["key"],
		"pad": def["pad"],
		"held": "",
		"seated": false,
		"bowed": false,
		"gate_open": false,
		"revealed": false,
		"mirror_off": false,
		"rotating": "rotate" in kinds,
		"rot": 0,
		"chest_open": false,
		"key_seen": false,
		"left_chest": false,
		"left_start": false,
		"returned": false,
		"echo_loud": false,
		"still": 0.0,
		"elapsed": 0.0,
		"failures": 0,
		"stuck": 0,
		"hints": 0,
		"gentle": gentle,
		"wait_needed": wait_for(gentle),
		"solved": false,
	}


static func is_solved(state: Dictionary) -> bool:
	return _valid(state) and bool(state["solved"])


static func has_kind(state: Dictionary, kind: String) -> bool:
	return _valid(state) and kind in state["kinds"]


static func mirror_active(state: Dictionary) -> bool:
	return has_kind(state, "mirror") and not bool(state["mirror_off"])


static func exit_open(state: Dictionary) -> bool:
	return _valid(state) and _shut_reason(state) == ""


## Why the way is shut, or "" when every condition of this room is met.
static func shut_reason(state: Dictionary) -> String:
	if not _valid(state):
		return "There is no room to act in."
	return _shut_reason(state)


static func act(state: Dictionary, action: String, arg: Variant = null) -> Dictionary:
	if not _valid(state):
		return _refuse(state, "There is no room to act in.", false)
	if bool(state["solved"]):
		return _refuse(state, "This room is already passed.", false)
	var before: String = _milestones(state)
	var result: Dictionary = _dispatch(state, action, arg)
	if bool(result["ok"]) and action != "wait":
		var s: Dictionary = result["state"]
		s["still"] = 0.0
		s["stuck"] = 0 if _milestones(s) != before else int(s["stuck"]) + 1
	return result


static func step(state: Dictionary, dt: float) -> Dictionary:
	if not _valid(state) or bool(state["solved"]) or not is_finite(dt) or dt <= 0.0:
		return state.duplicate(true)
	var s: Dictionary = state.duplicate(true)
	var amount: float = minf(dt, MAX_DT)
	s["elapsed"] = float(s["elapsed"]) + amount
	s["still"] = float(s["still"]) + amount
	if has_kind(s, "stillness") and float(s["still"]) >= float(s["wait_needed"]):
		s["revealed"] = true
	if has_kind(s, "echoes") and float(s["still"]) >= ECHO_QUIET_SECONDS:
		s["echo_loud"] = false
	return s


static func still_fraction(state: Dictionary) -> float:
	if not has_kind(state, "stillness") or float(state["wait_needed"]) <= 0.0:
		return 0.0
	return clampf(float(state["still"]) / float(state["wait_needed"]), 0.0, 1.0)


static func seconds_left(state: Dictionary) -> float:
	if not has_kind(state, "stillness"):
		return 0.0
	return maxf(0.0, float(state["wait_needed"]) - float(state["still"]))


static func set_pace(state: Dictionary, gentle: bool) -> Dictionary:
	if not _valid(state):
		return _refuse(state, "There is no room to change pace in.", false)
	var s: Dictionary = state.duplicate(true)
	s["gentle"] = gentle
	s["wait_needed"] = wait_for(gentle)
	return {"ok": true, "state": s, "reason": ""}


static func hint_ready(state: Dictionary) -> bool:
	if not _valid(state) or bool(state["solved"]) or int(state["hints"]) >= HINT_LIMIT:
		return false
	return int(state["failures"]) >= HINT_FAILURES or int(state["stuck"]) >= HINT_STUCK_MOVES


static func hint(state: Dictionary) -> Dictionary:
	if not hint_ready(state):
		return _refuse(state, "A nudge appears after a few more tries.", false)
	var s: Dictionary = state.duplicate(true)
	s["hints"] = int(s["hints"]) + 1
	return {"ok": true, "state": s, "reason": ""}


static func hint_text(state: Dictionary) -> String:
	if not _valid(state) or not state.has("hints"):
		return ""
	var shown: int = int(state["hints"])
	if shown <= 0:
		return ""
	var nudges: Array = RoomData.definition(int(state["room"]))["nudges"]
	return str(nudges[mini(shown, nudges.size()) - 1])


## Walls that block the figure right now: the room's walls, the glass wall while
## the mirror is up, and crowded squares while the room is loud.
static func blocking_walls(state: Dictionary) -> Array:
	if not _valid(state):
		return []
	var walls: Array = state["walls"].duplicate()
	if mirror_active(state):
		walls.append_array(state["mirror_walls"])
	if bool(state["echo_loud"]):
		walls.append_array(state["echoes"])
	return walls


static func _dispatch(state: Dictionary, action: String, arg: Variant) -> Dictionary:
	if DIRECTIONS.has(action):
		var delta: Vector2i = DIRECTIONS[action]
		return _move(state, delta)
	match action:
		"tap":
			return _tap(state, arg)
		"sit":
			return _sit(state)
		"put_down":
			return _put_down(state)
		"open_chest":
			return _chest(state, true)
		"close_chest":
			return _chest(state, false)
		"wait":
			return {"ok": true, "state": state.duplicate(true), "reason": ""}
	return _refuse(state, "That action is not known in this room.", false)


static func _valid(state: Dictionary) -> bool:
	for key in REQUIRED_KEYS:
		if not state.has(key):
			return false
	return true


static func _refuse(state: Dictionary, reason: String, attempt: bool) -> Dictionary:
	var s: Dictionary = state.duplicate(true)
	if attempt and _valid(s):
		s["failures"] = int(s["failures"]) + 1
	return {"ok": false, "state": s, "reason": reason}


static func _block(reason: String, attempt: bool) -> Dictionary:
	return {"reason": reason, "attempt": attempt}


static func _distance(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = (a - b).abs()
	return d.x + d.y


## Every requirement of the room that is not yet met; "" when the way is open.
static func _shut_reason(s: Dictionary) -> String:
	for kind in s["kinds"]:
		match kind:
			"gate":
				if not bool(s["gate_open"]):
					return "The gate is shut."
			"stillness":
				if not bool(s["revealed"]):
					return "The way is not visible yet."
			"chest":
				if bool(s["chest_open"]):
					return "The lid is open, and the way stays shut."
				if not (bool(s["key_seen"]) and bool(s["left_chest"])):
					return "The way has not opened yet."
			"return":
				if not bool(s["returned"]):
					return "The way has not opened yet."
			"rotate":
				if bool(s["rotating"]):
					return "The floor is still turning."
			"key":
				if s["key"] != s["pad"]:
					return "Something is still missing from the way."
	return ""


## What changes the room in a way a player can point to. Used for hints when a
## player has pressed on for many moves without anything giving.
static func _milestones(s: Dictionary) -> String:
	return "%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s|%s" % [
		s["held"], s["staff"], s["key"], s["guardian"], s["gate_open"], s["revealed"],
		s["mirror_off"], s["rotating"], s["chest_open"], s["left_chest"], s["returned"],
		s["bowed"], s["key_seen"],
	]


static func _turned(state: Dictionary, delta: Vector2i) -> Vector2i:
	var d: Vector2i = delta
	if bool(state["rotating"]):
		for _turn in range(int(state["rot"]) % 4):
			d = Vector2i(-d.y, d.x)
	if mirror_active(state):
		d = -d
	return d


static func _move(state: Dictionary, delta: Vector2i) -> Dictionary:
	if String(state["held"]) == "staff" and state["guardian"] != NONE:
		return _refuse(state, "The guardian holds the way while you carry the staff.", true)
	var here: Vector2i = state["pos"]
	var target: Vector2i = here + _turned(state, delta)
	var block: Dictionary = _blocked(state, target)
	if str(block["reason"]) != "":
		return _refuse(state, str(block["reason"]), bool(block["attempt"]))
	var s: Dictionary = state.duplicate(true)
	s["pos"] = target
	s["seated"] = false
	if target != _cell(s["start"]):
		s["left_start"] = true
	elif bool(s["left_start"]):
		s["returned"] = true
	if bool(s["rotating"]):
		s["rot"] = int(s["rot"]) + 1
	if has_kind(s, "echoes"):
		s["echo_loud"] = true
	_pick_up(s)
	if has_kind(s, "gate"):
		_update_gate(s, here)
	if has_kind(s, "chest") and not bool(s["chest_open"]):
		var chest: Vector2i = s["chest"]
		if _distance(target, chest) >= 2:
			s["left_chest"] = true
	if target == _cell(s["exit"]) and _shut_reason(s) == "":
		s["solved"] = true
	return {"ok": true, "state": s, "reason": ""}


static func _blocked(s: Dictionary, target: Vector2i) -> Dictionary:
	var inside: bool = target.x >= 0 and target.y >= 0 \
		and target.x < RoomData.SIZE and target.y < RoomData.SIZE
	if not inside or (s["walls"] as Array).has(target):
		return _block("A wall is in the way.", false)
	if mirror_active(s) and (s["mirror_walls"] as Array).has(target):
		return _block("The glass shows a wall here, and the figure cannot pass it.", true)
	if bool(s["echo_loud"]) and (s["echoes"] as Array).has(target):
		return _block("The crowd presses back. It is not quiet yet.", true)
	if s["guardian"] != NONE and target == _cell(s["guardian"]):
		return _block("The guardian stands in the way.", true)
	if has_kind(s, "chest") and target == _cell(s["chest"]):
		return _block("The chest is in the way.", false)
	if target == _cell(s["exit"]):
		var why: String = _shut_reason(s)
		if why != "":
			return _block(why, true)
	return _block("", false)


static func _pick_up(s: Dictionary) -> void:
	if String(s["held"]) != "":
		return
	var pos: Vector2i = s["pos"]
	if s["staff"] != NONE and _cell(s["staff"]) == pos:
		s["held"] = "staff"
		s["staff"] = NONE
	elif s["key"] != NONE and _cell(s["key"]) == pos:
		s["held"] = "key"
		s["key"] = NONE


static func _update_gate(s: Dictionary, before: Vector2i) -> void:
	var exit_cell: Vector2i = s["exit"]
	var was: int = _distance(before, exit_cell)
	var now: int = _distance(s["pos"], exit_cell)
	if now > was:
		s["gate_open"] = true
	elif now < was and now >= 2:
		s["gate_open"] = false


static func _tap(state: Dictionary, arg: Variant) -> Dictionary:
	if typeof(arg) != TYPE_VECTOR2I:
		return _refuse(state, "Tap a square on the board.", false)
	var cell: Vector2i = arg
	var here: Vector2i = state["pos"]
	var offset: Vector2i = cell - here
	if offset == Vector2i.ZERO:
		return _refuse(state, "You are already standing here.", false)
	var delta: Vector2i = Vector2i(signi(offset.x), 0)
	if absi(offset.y) > absi(offset.x):
		delta = Vector2i(0, signi(offset.y))
	return _move(state, delta)


static func _sit(state: Dictionary) -> Dictionary:
	if String(state["held"]) == "staff":
		return _refuse(state, "Put the staff down before you sit.", true)
	if mirror_active(state) and float(state["still"]) < SIT_STILL_SECONDS:
		return _refuse(state, "Stop pressing for a moment, then sit.", false)
	var s: Dictionary = state.duplicate(true)
	if mirror_active(s):
		s["mirror_off"] = true
	if s["guardian"] != NONE:
		s["guardian"] = NONE
		s["bowed"] = true
	if has_kind(s, "rotate"):
		s["rotating"] = false
	s["seated"] = true
	return {"ok": true, "state": s, "reason": ""}


static func _put_down(state: Dictionary) -> Dictionary:
	var held: String = String(state["held"])
	if held == "":
		return _refuse(state, "You have nothing in your hands.", false)
	var s: Dictionary = state.duplicate(true)
	if held == "staff":
		s["staff"] = s["pos"]
	else:
		s["key"] = s["pos"]
	s["held"] = ""
	return {"ok": true, "state": s, "reason": ""}


static func _chest(state: Dictionary, opening: bool) -> Dictionary:
	if not has_kind(state, "chest"):
		return _refuse(state, "There is no chest here.", false)
	if bool(state["chest_open"]) == opening:
		var same: String = "The chest is already open." if opening else "The chest is already closed."
		return _refuse(state, same, false)
	var chest: Vector2i = state["chest"]
	var pos: Vector2i = state["pos"]
	if _distance(pos, chest) != 1:
		return _refuse(state, "Stand beside the chest first.", false)
	var s: Dictionary = state.duplicate(true)
	s["chest_open"] = opening
	s["left_chest"] = false
	if opening:
		s["key_seen"] = true
	return {"ok": true, "state": s, "reason": ""}


static func _cell(value: Variant) -> Vector2i:
	return value as Vector2i
