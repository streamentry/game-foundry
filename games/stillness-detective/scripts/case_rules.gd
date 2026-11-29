extends RefCounted
## Pure rules for Stillness Detective. No Node, Input or OS-time dependencies.
## Time moves only through step(). Every function returns a new Dictionary and
## never mutates the state it receives. Rejected calls return ok=false with the
## original state. Room geometry and clue timings come from the case files.

const Library = preload("res://scripts/case_library.gd")
const Content = preload("res://scripts/case_content.gd")

const PACES: Array = ["standard", "gentle"]
## First-prototype saves used "normal" and "slow". They now load as "standard"
## and "gentle".
const LEGACY_PACES: Dictionary = {"normal": "standard", "slow": "gentle"}
const EPSILON: float = 0.000001
## time_scale: multiplier on every hold time. Gentle is never stricter than
## Standard on any field (tests/test_rules.gd checks this).
## jitter: focus movement in px, measured from where the focus last came to rest.
## lift_grace: seconds a finger may be up on WATCH or LEAN without losing progress.
const PACE_RULES: Dictionary = {
	"standard": {"time_scale": 1.0, "jitter": 10.0, "lift_grace": 0.25},
	"gentle": {"time_scale": 0.8, "jitter": 28.0, "lift_grace": 0.8},
}
## Two strays (a touch-down or a large move) closer together than this are
## restless. Standard zeroes progress on every stray. Gentle halves it on a
## single stray and zeroes it on a restless one.
const RESTLESS_WINDOW: float = 1.5
const NO_STRAY: float = 999.0
## Seconds of touching in a case without a new clue before hints appear.
const HINT_FIRST: float = 60.0
const HINT_LATER: float = 120.0
const STATE_KEYS: Array = ["case_id", "seed", "pace", "progress", "revealed", "open_note",
	"prev_touching", "prev_eyes", "options", "solved", "still_at", "released_for",
	"since_stray", "touch_seconds"]
const INPUT_KEYS: Array = ["touching", "focus", "eyes_closed"]

const ADVANCE: String = "advance"
const HOLD: String = "hold"
const SOFT: String = "soft"
const HARD: String = "hard"


## A fresh case. The seed only decides the order of the answer options.
static func new_case(seed_value: int, pace: String = "standard", case_id: String = Content.DEFAULT_CASE) -> Dictionary:
	var spec: Dictionary = _spec_for(case_id)
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	var options: Array = []
	for option in spec["options"]:
		options.append(String(option["id"]))
	for i in range(options.size() - 1, 0, -1):
		var j: int = rng.randi_range(0, i)
		var held: Variant = options[i]
		options[i] = options[j]
		options[j] = held
	var progress: Dictionary = {}
	for clue in spec["clues"]:
		progress[String(clue["id"])] = 0.0
	var clean_pace: String = normalize_pace(pace)
	return {
		"case_id": String(spec["id"]),
		"seed": seed_value,
		"pace": clean_pace if clean_pace != "" else "standard",
		"progress": progress,
		"revealed": [],
		"open_note": "",
		"prev_touching": false,
		"prev_eyes": false,
		"still_at": Content.SETTLE_ANCHOR,
		"released_for": NO_STRAY,
		"since_stray": NO_STRAY,
		"touch_seconds": 0.0,
		"options": options,
		"solved": false,
	}


## Rebuilds a case from saved facts. Holds are never restored.
static func restore_case(seed_value: int, pace: String, case_id: String, revealed_ids: Array, solved: bool) -> Dictionary:
	var state: Dictionary = new_case(seed_value, pace, case_id)
	var spec: Dictionary = _spec(state)
	var revealed: Array = state["revealed"]
	for id in revealed_ids:
		if _clue(spec, String(id)).is_empty() == false and not revealed.has(id):
			revealed.append(id)
	state["solved"] = solved and revealed.size() == (spec["clues"] as Array).size()
	return state


## Returns "standard" or "gentle" for a current or legacy pace name, else "".
static func normalize_pace(pace: String) -> String:
	if LEGACY_PACES.has(pace):
		return String(LEGACY_PACES[pace])
	return pace if PACES.has(pace) else ""


## Advances every eligible, unrevealed clue by dt seconds if its technique is
## held. input = {touching: bool, focus: Vector2, eyes_closed: bool}. Movement is
## worked out here from the focus, not supplied by the caller.
## Returns {ok: bool, state: Dictionary}.
static func step(state: Dictionary, dt: float, input: Dictionary) -> Dictionary:
	if not _valid_state(state) or not _valid_input(input):
		return _reject(state)
	if not is_finite(dt) or dt < 0.0 or dt > Content.MAX_DT:
		return _reject(state)
	var spec: Dictionary = _spec(state)
	var frame: Dictionary = _frame(state, dt, input)
	var next: Dictionary = state.duplicate(true)
	var progress: Dictionary = next["progress"]
	var revealed: Array = next["revealed"]
	var touch_seconds: float = float(state["touch_seconds"])
	if bool(input["touching"]):
		touch_seconds += dt
	for clue in spec["clues"]:
		var id: String = String(clue["id"])
		if revealed.has(id) or not _eligible(clue, revealed):
			continue
		var verdict: String = _verdict(spec, clue, frame)
		if verdict == ADVANCE:
			progress[id] = float(progress[id]) + dt
			if float(progress[id]) >= required_seconds(next, id) - EPSILON:
				revealed.append(id)
				next["open_note"] = id
				progress[id] = 0.0
				touch_seconds = 0.0
		elif verdict == SOFT:
			progress[id] = float(progress[id]) * 0.5
		elif verdict == HARD:
			progress[id] = 0.0
	next["touch_seconds"] = touch_seconds
	next["prev_touching"] = frame["touching"]
	next["prev_eyes"] = frame["eyes"]
	next["still_at"] = frame["still_at"]
	next["released_for"] = frame["released_for"]
	next["since_stray"] = frame["since_stray"]
	return {"ok": true, "state": next}


## Seconds a clue needs under the current pace.
static func required_seconds(state: Dictionary, id: String) -> float:
	var clue: Dictionary = _clue(_spec(state), id)
	if clue.is_empty():
		return 1.0
	var rules: Dictionary = PACE_RULES[String(state["pace"])]
	return float(clue["seconds"]) * float(rules["time_scale"])


## 0.0 to 1.0 progress on one clue. Revealed clues report 1.0.
static func progress_ratio(state: Dictionary, id: String) -> float:
	if not _valid_state(state) or _clue(_spec(state), id).is_empty():
		return 0.0
	if (state["revealed"] as Array).has(id):
		return 1.0
	var progress: Dictionary = state["progress"]
	return clampf(float(progress[id]) / required_seconds(state, id), 0.0, 1.0)


## The eligible, unrevealed clue with the most progress, or "" when none has started.
static func active_clue(state: Dictionary) -> String:
	if not _valid_state(state):
		return ""
	var best: String = ""
	var best_ratio: float = 0.0
	for clue in _spec(state)["clues"]:
		var id: String = String(clue["id"])
		if (state["revealed"] as Array).has(id) or not _eligible(clue, state["revealed"]):
			continue
		var ratio: float = progress_ratio(state, id)
		if ratio > best_ratio:
			best = id
			best_ratio = ratio
	return best


## How strongly a focus point is on a target: 1.0 at the centre, 0.0 at twice the radius.
static func focus_strength(state: Dictionary, focus: Vector2, target: String) -> float:
	var zone: Dictionary = _target(_spec(state), target)
	if zone.is_empty():
		return 0.0
	var radius: float = float(zone["r"])
	var distance: float = focus.distance_to(zone["at"])
	return clampf(1.0 - distance / (radius * 2.0), 0.0, 1.0)


static func revealed_clues(state: Dictionary) -> Array:
	if not _valid_state(state):
		return []
	return (state["revealed"] as Array).duplicate()


static func is_complete(state: Dictionary) -> bool:
	return _valid_state(state) and (state["revealed"] as Array).size() == (_spec(state)["clues"] as Array).size()


## Hint stage from touching time spent without a new clue: 0 (none), 1 or 2.
static func hint_level(state: Dictionary) -> int:
	if not _valid_state(state):
		return 0
	var seconds: float = float(state["touch_seconds"])
	if seconds >= HINT_LATER:
		return 2
	if seconds >= HINT_FIRST:
		return 1
	return 0


## Answers the deduction question. option is an index into state.options.
## Wrong answers change nothing except the reply; there is no penalty.
static func answer(state: Dictionary, option: int) -> Dictionary:
	if not _valid_state(state) or bool(state["solved"]) or not is_complete(state):
		return _answer_reject(state)
	var options: Array = state["options"]
	if option < 0 or option >= options.size():
		return _answer_reject(state)
	var correct: bool = String(options[option]) == String(_spec(state)["correct"])
	var next: Dictionary = state.duplicate(true)
	next["solved"] = correct
	return {"ok": true, "correct": correct, "state": next}


## Closes the one open note. The clue stays in the notebook.
static func close_note(state: Dictionary) -> Dictionary:
	if not _valid_state(state) or String(state["open_note"]) == "":
		return _reject(state)
	var next: Dictionary = state.duplicate(true)
	next["open_note"] = ""
	return {"ok": true, "state": next}


## Switches between "standard" and "gentle" (legacy names accepted).
static func set_pace(state: Dictionary, pace: String) -> Dictionary:
	var clean: String = normalize_pace(pace)
	if not _valid_state(state) or clean == "":
		return _reject(state)
	var next: Dictionary = state.duplicate(true)
	next["pace"] = clean
	return {"ok": true, "state": next}


## What this frame means: touch-down, large move, timing and restlessness.
static func _frame(state: Dictionary, dt: float, input: Dictionary) -> Dictionary:
	var rules: Dictionary = PACE_RULES[String(state["pace"])]
	var touching: bool = input["touching"]
	var focus: Vector2 = input["focus"]
	var was_touching: bool = state["prev_touching"]
	var still_at: Vector2 = state["still_at"]
	var tapped: bool = touching and not was_touching
	var moved: bool = not tapped and focus.distance_to(still_at) > float(rules["jitter"])
	var stray: bool = tapped or moved
	var since_stray: float = float(state["since_stray"])
	var released_for: float = 0.0 if touching else float(state["released_for"]) + dt
	return {
		"gentle": String(state["pace"]) == "gentle",
		"grace": float(rules["lift_grace"]),
		"touching": touching,
		"was_touching": was_touching,
		"eyes": input["eyes_closed"],
		"toggled": bool(input["eyes_closed"]) != bool(state["prev_eyes"]),
		"focus": focus,
		"tapped": tapped,
		"moved": moved,
		"restless": stray and since_stray < RESTLESS_WINDOW,
		"released_for": released_for,
		"since_stray": 0.0 if stray else since_stray + dt,
		"still_at": focus if stray else still_at,
	}


static func _verdict(spec: Dictionary, clue: Dictionary, frame: Dictionary) -> String:
	var technique: String = String(clue["technique"])
	var target: String = String(clue["target"])
	if technique == "settle":
		return _settle_verdict(frame)
	if technique == "dim":
		return _dim_verdict(spec, frame, target)
	if technique == "watch" or technique == "lean":
		return _hold_verdict(spec, frame, target)
	return HARD


## Settle: no touch, no move, no eye toggle. A touch is a stray on Gentle and
## pauses the clue while the finger rests on the glass.
static func _settle_verdict(frame: Dictionary) -> String:
	if bool(frame["toggled"]):
		return HARD
	if bool(frame["tapped"]) or bool(frame["moved"]):
		return _stray(frame)
	if bool(frame["touching"]):
		return HOLD if bool(frame["gentle"]) else HARD
	if bool(frame["gentle"]):
		return HOLD if float(frame["released_for"]) < float(frame["grace"]) else ADVANCE
	return HARD if bool(frame["was_touching"]) else ADVANCE


## Dim: eyes closed and the dot near the target. Any new tap is a stray.
static func _dim_verdict(spec: Dictionary, frame: Dictionary, target: String) -> String:
	if not bool(frame["eyes"]) or not _near(spec, frame["focus"], target):
		return HARD
	if bool(frame["tapped"]) or bool(frame["moved"]):
		return _stray(frame)
	return ADVANCE


## Watch and lean: finger on the target, focus steady. A lift shorter than the
## grace period holds progress; a longer one resets it. A tap that comes back
## within the grace period is not a stray unless it is restless.
static func _hold_verdict(spec: Dictionary, frame: Dictionary, target: String) -> String:
	if bool(frame["moved"]):
		return _stray(frame)
	if not bool(frame["touching"]):
		return HOLD if float(frame["released_for"]) < float(frame["grace"]) else HARD
	if not _near(spec, frame["focus"], target):
		return HARD
	if bool(frame["tapped"]) and bool(frame["restless"]):
		return HARD
	return ADVANCE


## Standard zeroes on any stray. Gentle halves on a single stray and zeroes
## when strays come close together.
static func _stray(frame: Dictionary) -> String:
	if not bool(frame["gentle"]):
		return HARD
	return HARD if bool(frame["restless"]) else SOFT


static func _near(spec: Dictionary, focus: Vector2, target: String) -> bool:
	var zone: Dictionary = _target(spec, target)
	return not zone.is_empty() and focus.distance_to(zone["at"]) <= float(zone["r"])


## A clue with an "after" waits until that clue is in the notebook.
static func _eligible(clue: Dictionary, revealed: Array) -> bool:
	var after: String = String(clue.get("after", ""))
	return after == "" or revealed.has(after)


static func _spec_for(case_id: String) -> Dictionary:
	var spec: Dictionary = Library.get_case(case_id)
	if spec.is_empty():
		spec = Library.get_case(Content.DEFAULT_CASE)
	return spec


static func _spec(state: Dictionary) -> Dictionary:
	return _spec_for(String(state.get("case_id", "")))


static func _clue(spec: Dictionary, id: String) -> Dictionary:
	var index: Dictionary = spec["clue_index"]
	return index[id] if index.has(id) else {}


static func _target(spec: Dictionary, name: String) -> Dictionary:
	var targets: Dictionary = spec["targets"]
	return targets[name] if targets.has(name) else {}


static func _valid_state(state: Dictionary) -> bool:
	for key in STATE_KEYS:
		if not state.has(key):
			return false
	return PACES.has(state["pace"]) and typeof(state["case_id"]) == TYPE_STRING \
		and not Library.get_case(String(state["case_id"])).is_empty()


static func _valid_input(input: Dictionary) -> bool:
	for key in INPUT_KEYS:
		if not input.has(key):
			return false
	if typeof(input["touching"]) != TYPE_BOOL or typeof(input["eyes_closed"]) != TYPE_BOOL:
		return false
	if typeof(input["focus"]) != TYPE_VECTOR2:
		return false
	var focus: Vector2 = input["focus"]
	return is_finite(focus.x) and is_finite(focus.y)


static func _reject(state: Dictionary) -> Dictionary:
	return {"ok": false, "state": state}


static func _answer_reject(state: Dictionary) -> Dictionary:
	return {"ok": false, "correct": false, "state": state}
