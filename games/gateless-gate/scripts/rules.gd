extends RefCounted
## Pure rules for The Gateless Gate. No scene, input or OS-time access.
## Every function returns new data: inputs are duplicated and never mutated.
## Time moves only through step(state, dt). There is no randomness, so the
## same actions always give the same result (no seed is needed).

const RoomData = preload("res://scripts/room_data.gd")

const NONE: Vector2i = Vector2i(-1, -1)
const WAIT_NORMAL: float = 6.0
const WAIT_SLOW: float = 9.0
const SIT_STILL_SECONDS: float = 1.0
const HINT_TRIES: int = 6
const HINT_SECONDS: float = 45.0
const HINT_LIMIT: int = 2
const MAX_DT: float = 10.0
const DIRECTIONS: Dictionary = {
	"up": Vector2i(0, -1),
	"down": Vector2i(0, 1),
	"left": Vector2i(-1, 0),
	"right": Vector2i(1, 0),
}
const REQUIRED_KEYS: Array = ["room", "mechanic", "pos", "exit", "walls", "solved"]


static func room_count() -> int:
	return RoomData.count()


static func new_room(index: int, slow_pace: bool = false) -> Dictionary:
	var room: int = clampi(index, 0, RoomData.count() - 1)
	var def: Dictionary = RoomData.definition(room)
	return {
		"room": room,
		"mechanic": def["mechanic"],
		"pos": def["start"],
		"start": def["start"],
		"exit": def["exit"],
		"walls": def["walls"].duplicate(),
		"mirror_walls": def["mirror_walls"].duplicate(),
		"staff": def["staff"],
		"guardian": def["guardian"],
		"chest": def["chest"],
		"held": "",
		"seated": false,
		"bowed": false,
		"gate_open": false,
		"revealed": false,
		"mirror_off": false,
		"chest_open": false,
		"left_chest": false,
		"key_seen": false,
		"still": 0.0,
		"elapsed": 0.0,
		"attempts": 0,
		"hints": 0,
		"wait_needed": WAIT_SLOW if slow_pace else WAIT_NORMAL,
		"solved": false,
	}


static func is_solved(state: Dictionary) -> bool:
	return _valid(state) and bool(state["solved"])


static func act(state: Dictionary, action: String, arg: Variant = null) -> Dictionary:
	if not _valid(state):
		return _refuse(state, "There is no room to act in.")
	if bool(state["solved"]):
		return _refuse(state, "This room is already passed.")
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
	return _refuse(state, "That action is not known in this room.")


static func step(state: Dictionary, dt: float) -> Dictionary:
	if not _valid(state) or bool(state["solved"]) or not is_finite(dt) or dt <= 0.0:
		return state.duplicate(true)
	var s: Dictionary = state.duplicate(true)
	var amount: float = minf(dt, MAX_DT)
	s["elapsed"] = float(s["elapsed"]) + amount
	s["still"] = float(s["still"]) + amount
	if s["mechanic"] == "stillness" and float(s["still"]) >= float(s["wait_needed"]):
		s["revealed"] = true
	return s


static func exit_open(state: Dictionary) -> bool:
	match state["mechanic"]:
		"gate":
			return bool(state["gate_open"])
		"stillness":
			return bool(state["revealed"])
		"chest":
			return bool(state["left_chest"]) and not bool(state["chest_open"])
	return true


static func still_fraction(state: Dictionary) -> float:
	if not _valid(state) or float(state["wait_needed"]) <= 0.0:
		return 0.0
	return clampf(float(state["still"]) / float(state["wait_needed"]), 0.0, 1.0)


static func set_pace(state: Dictionary, slow_pace: bool) -> Dictionary:
	if not _valid(state):
		return _refuse(state, "There is no room to change pace in.")
	var s: Dictionary = state.duplicate(true)
	s["wait_needed"] = WAIT_SLOW if slow_pace else WAIT_NORMAL
	return {"ok": true, "state": s, "reason": ""}


static func hint_ready(state: Dictionary) -> bool:
	if not _valid(state) or bool(state["solved"]) or int(state["hints"]) >= HINT_LIMIT:
		return false
	return int(state["attempts"]) >= HINT_TRIES or float(state["elapsed"]) >= HINT_SECONDS


static func hint(state: Dictionary) -> Dictionary:
	if not hint_ready(state):
		return _refuse(state, "A nudge appears if you keep exploring a little longer.")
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


static func _valid(state: Dictionary) -> bool:
	for key in REQUIRED_KEYS:
		if not state.has(key):
			return false
	return true


static func _refuse(state: Dictionary, reason: String) -> Dictionary:
	return {"ok": false, "state": state.duplicate(true), "reason": reason}


static func _accepted(state: Dictionary) -> Dictionary:
	state["still"] = 0.0
	state["attempts"] = int(state["attempts"]) + 1
	return {"ok": true, "state": state, "reason": ""}


static func _distance(a: Vector2i, b: Vector2i) -> int:
	var d: Vector2i = (a - b).abs()
	return d.x + d.y


static func _mirrored(s: Dictionary) -> bool:
	return s["mechanic"] == "mirror" and not bool(s["mirror_off"])


static func _move(state: Dictionary, delta: Vector2i) -> Dictionary:
	if state["held"] == "staff" and state["guardian"] != NONE:
		return _refuse(state, "The guardian holds the way while you carry the staff.")
	var s: Dictionary = state.duplicate(true)
	var direction: Vector2i = -delta if _mirrored(s) else delta
	var here: Vector2i = s["pos"]
	var target: Vector2i = here + direction
	var reason: String = _blocked_reason(s, target)
	if reason != "":
		return _refuse(state, reason)
	s["pos"] = target
	s["seated"] = false
	_pick_up_staff(s)
	_update_gate(s, here)
	_update_chest(s)
	if target == s["exit"]:
		s["solved"] = true
	return _accepted(s)


static func mirror_active(state: Dictionary) -> bool:
	return _valid(state) and _mirrored(state)


## Walls that block the figure right now: the room's own walls, plus any walls
## that exist only in the glass while the mirror is up.
static func blocking_walls(state: Dictionary) -> Array:
	if not _valid(state):
		return []
	var walls: Array = state["walls"].duplicate()
	if _mirrored(state):
		walls.append_array(state["mirror_walls"])
	return walls


static func _blocked_reason(s: Dictionary, target: Vector2i) -> String:
	var inside: bool = target.x >= 0 and target.y >= 0 \
		and target.x < RoomData.SIZE and target.y < RoomData.SIZE
	if not inside or s["walls"].has(target):
		return "A wall is in the way."
	if _mirrored(s) and s["mirror_walls"].has(target):
		return "The glass shows a wall here, and the figure cannot pass it."
	if s["guardian"] != NONE and target == s["guardian"]:
		return "The guardian stands in the way."
	if s["mechanic"] == "chest" and target == s["chest"]:
		return "The chest is in the way."
	if target == s["exit"] and not exit_open(s):
		return _shut_reason(s)
	return ""


static func _shut_reason(s: Dictionary) -> String:
	match s["mechanic"]:
		"gate":
			return "The gate is shut."
		"stillness":
			return "The way is not visible yet."
		"chest":
			if bool(s["chest_open"]):
				return "The lid is open, and the way stays shut."
			return "The way has not opened yet."
	return "The way is shut."


static func _pick_up_staff(s: Dictionary) -> void:
	if s["staff"] != NONE and s["staff"] == s["pos"] and s["held"] == "":
		s["held"] = "staff"
		s["staff"] = NONE


static func _update_gate(s: Dictionary, before: Vector2i) -> void:
	if s["mechanic"] != "gate":
		return
	var was: int = _distance(before, s["exit"])
	var now: int = _distance(s["pos"], s["exit"])
	if now > was:
		s["gate_open"] = true
	elif now < was and now >= 2:
		s["gate_open"] = false


static func _update_chest(s: Dictionary) -> void:
	if s["mechanic"] == "chest" and not bool(s["chest_open"]) \
			and _distance(s["pos"], s["chest"]) >= 2:
		s["left_chest"] = true


static func _tap(state: Dictionary, arg: Variant) -> Dictionary:
	if typeof(arg) != TYPE_VECTOR2I:
		return _refuse(state, "Tap a square on the board.")
	var cell: Vector2i = arg
	var here: Vector2i = state["pos"]
	var offset: Vector2i = cell - here
	if offset == Vector2i.ZERO:
		return _refuse(state, "You are already standing here.")
	var delta: Vector2i = Vector2i(signi(offset.x), 0)
	if absi(offset.y) > absi(offset.x):
		delta = Vector2i(0, signi(offset.y))
	return _move(state, delta)


static func _sit(state: Dictionary) -> Dictionary:
	if state["held"] == "staff":
		return _refuse(state, "Put the staff down before you sit.")
	if _mirrored(state) and float(state["still"]) < SIT_STILL_SECONDS:
		return _refuse(state, "Stop pressing for a moment, then sit.")
	var s: Dictionary = state.duplicate(true)
	if _mirrored(s):
		s["mirror_off"] = true
	if s["mechanic"] == "guardian" and s["guardian"] != NONE:
		s["guardian"] = NONE
		s["bowed"] = true
	s["seated"] = true
	return _accepted(s)


static func _put_down(state: Dictionary) -> Dictionary:
	if state["held"] != "staff":
		return _refuse(state, "You have nothing in your hands.")
	var s: Dictionary = state.duplicate(true)
	s["held"] = ""
	s["staff"] = s["pos"]
	return _accepted(s)


static func _chest(state: Dictionary, opening: bool) -> Dictionary:
	if state["mechanic"] != "chest":
		return _refuse(state, "There is no chest here.")
	if bool(state["chest_open"]) == opening:
		return _refuse(state, "The chest is already open." if opening else "The chest is already closed.")
	if _distance(state["pos"], state["chest"]) != 1:
		return _refuse(state, "Stand beside the chest first.")
	var s: Dictionary = state.duplicate(true)
	s["chest_open"] = opening
	if opening:
		s["key_seen"] = true
	return _accepted(s)
