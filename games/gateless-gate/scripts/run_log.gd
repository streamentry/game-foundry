extends RefCounted
## The in-progress room is saved as its log of presses and idle time, not as raw
## state. Replaying the log through the pure rules rebuilds the exact room, so a
## restart resumes mid-room and a damaged log is simply dropped.
##
## Entries: ["act", verb] or ["act", "tap", x, y], ["hint"], ["pace", gentle],
## and ["t", seconds] for idle time (each chunk at most TICK_CHUNK seconds).

const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")

const TICK_CHUNK: float = 5.0
const MAX_ENTRIES: int = 3000
const VERBS: Array = ["up", "down", "left", "right", "tap", "sit", "put_down",
	"open_chest", "close_chest", "wait"]


static func act_entry(verb: String, arg: Variant) -> Array:
	if verb == "tap" and typeof(arg) == TYPE_VECTOR2I:
		var cell: Vector2i = arg
		return ["act", "tap", cell.x, cell.y]
	return ["act", verb]


static func time_entries(seconds: float) -> Array:
	var out: Array = []
	var left: float = seconds
	while left > TICK_CHUNK:
		out.append(["t", TICK_CHUNK])
		left -= TICK_CHUNK
	if left > 0.0:
		out.append(["t", left])
	return out


## Rebuilds a room from its log. Returns {ok, state}; ok is false for any entry
## that does not match the format, in which case the caller starts the room fresh.
static func replay(room: int, gentle: bool, log: Array) -> Dictionary:
	var accepted: Array = []
	var result: Dictionary = replay_with_outcomes(room, gentle, log, accepted)
	return {"ok": bool(result["ok"]), "state": result["state"]}


## Like replay, and also fills `accepted` with one bool per entry: true only for
## a press the rules accepted. Every other entry records false.
static func replay_with_outcomes(room: int, gentle: bool, log: Array, accepted: Array) -> Dictionary:
	if log.size() > MAX_ENTRIES:
		return {"ok": false, "state": {}}
	var state: Dictionary = Rules.new_room(room, gentle)
	for entry in log:
		if typeof(entry) != TYPE_ARRAY or (entry as Array).is_empty():
			return {"ok": false, "state": {}}
		var parts: Array = entry
		var kind: String = str(parts[0]) if typeof(parts[0]) == TYPE_STRING else ""
		var outcome: bool = false
		match kind:
			"act":
				if parts.size() < 2 or typeof(parts[1]) != TYPE_STRING or not VERBS.has(parts[1]):
					return {"ok": false, "state": {}}
				var arg: Variant = null
				if parts[1] == "tap":
					if parts.size() != 4 or not _cell_part(parts[2]) or not _cell_part(parts[3]):
						return {"ok": false, "state": {}}
					arg = Vector2i(int(parts[2]), int(parts[3]))
				var result: Dictionary = Rules.act(state, str(parts[1]), arg)
				state = result["state"]
				outcome = bool(result["ok"])
			"hint":
				state = Rules.hint(state)["state"]
			"pace":
				if parts.size() != 2 or typeof(parts[1]) != TYPE_BOOL:
					return {"ok": false, "state": {}}
				state = Rules.set_pace(state, bool(parts[1]))["state"]
			"t":
				if parts.size() != 2 or not _number(parts[1]):
					return {"ok": false, "state": {}}
				var seconds: float = float(parts[1])
				if seconds <= 0.0 or seconds > TICK_CHUNK:
					return {"ok": false, "state": {}}
				state = Rules.step(state, seconds)
			_:
				return {"ok": false, "state": {}}
		accepted.append(outcome)
	return {"ok": true, "state": state}


## Plans an undo of the most recent accepted press. Returns {ok, log, state, reason}.
static func undo_plan(room: int, gentle: bool, log: Array) -> Dictionary:
	var saved: Array = log.duplicate(true)
	var accepted: Array = []
	var run: Dictionary = replay_with_outcomes(room, gentle, saved, accepted)
	if not bool(run["ok"]):
		return _undo_refused(saved, "This room cannot be undone.")
	var last: int = -1
	for index in range(saved.size()):
		if _kind(saved[index]) == "act" and bool(accepted[index]):
			last = index
	if last < 0:
		return _undo_refused(saved, "There is nothing to undo yet.")
	if Rules.is_solved(run["state"]):
		return _undo_refused(saved, "This room is already passed.")
	for index in range(last + 1, saved.size()):
		if _kind(saved[index]) == "hint":
			return _undo_refused(saved, "A nudge was shown after that press, so it stays.")
	var kept: Array = saved.slice(0, last)
	for index in range(last + 1, saved.size()):
		if _kind(saved[index]) == "pace":
			kept.append(saved[index])
	var rebuilt: Dictionary = replay(room, gentle, kept)
	if not bool(rebuilt["ok"]):
		return _undo_refused(saved, "This room cannot be undone.")
	return {"ok": true, "log": kept, "state": rebuilt["state"], "reason": ""}


static func _undo_refused(saved: Array, reason: String) -> Dictionary:
	return {"ok": false, "log": saved, "state": {}, "reason": reason}


static func _kind(entry: Variant) -> String:
	if typeof(entry) != TYPE_ARRAY or (entry as Array).is_empty():
		return ""
	var parts: Array = entry
	return str(parts[0]) if typeof(parts[0]) == TYPE_STRING else ""


static func valid_entry(entry: Variant) -> bool:
	if typeof(entry) != TYPE_ARRAY or (entry as Array).is_empty():
		return false
	var parts: Array = entry
	if parts[0] == "t":
		return parts.size() == 2 and _number(parts[1]) and float(parts[1]) > 0.0 and float(parts[1]) <= TICK_CHUNK
	if parts[0] == "hint":
		return parts.size() == 1
	if parts[0] == "pace":
		return parts.size() == 2 and typeof(parts[1]) == TYPE_BOOL
	if parts[0] == "act":
		return parts.size() >= 2 and typeof(parts[1]) == TYPE_STRING and VERBS.has(parts[1])
	return false


static func _number(value: Variant) -> bool:
	return typeof(value) in [TYPE_FLOAT, TYPE_INT] and is_finite(float(value))


static func _cell_part(value: Variant) -> bool:
	if not _number(value):
		return false
	var v: float = float(value)
	return floorf(v) == v and v >= 0.0 and v < float(RoomData.SIZE)
