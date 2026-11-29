extends RefCounted
## Pneuma pure rules. A paper kite is flown with two inputs: hold (rise) and
## release (glide and sink). No Node, Input or OS-time dependency.
## Time advances only through step(), and step() never mutates its argument.
## Every dynamic (motion, turbulence decay, gusts) runs on world time, which is
## real time scaled by pace. Slow therefore stretches the same flight exactly.

const Courses = preload("res://scripts/courses.gd")
const Kinematics = preload("res://scripts/kinematics.gd")
const Generated = preload("res://scripts/course_gen.gd")

const CEILING: float = 100.0
const KITE_RADIUS: float = 2.0
const BASE_FORWARD: float = Kinematics.FORWARD_SPEED
const RISE_SPEED: float = Kinematics.RISE_SPEED
const SINK_SPEED: float = Kinematics.SINK_SPEED
const TURB_STEP: float = 0.15      # turbulence added by each hold/release switch
const TURB_TAU: float = 1.5        # seconds for turbulence to decay by a factor of e
const BUFFET_AMP: float = 6.0      # peak buffet offset at full turbulence
const MAX_DT: float = 0.1
const BREATH_PERIOD: float = 3.0   # guide ring cycle at Normal pace, in real seconds
const BREATH_IN_SHARE: float = 1.0 / 3.0
const PACE_SCALE: Dictionary = {"normal": 1.0, "slow": 0.75}
const PACES: Array = ["normal", "slow"]


static func new_course(level: int) -> Dictionary:
	return Courses.make(level)


static func new_flight(course: Dictionary, pace: String = "normal", wind_seed: int = 1) -> Dictionary:
	if not Courses.valid(course) or not PACE_SCALE.has(pace):
		return {}
	return {
		"course": course.duplicate(true),
		"pace": pace,
		"wind_seed": wind_seed,
		"t": 0.0,
		"world_t": 0.0,
		"x": 0.0,
		"base_y": 50.0,
		"y": 50.0,
		"vy": 0.0,
		"holding": false,
		"switches": 0,
		"turbulence": 0.0,
		"gates_passed": 0,
		"status": "flying",
		"reason": "",
	}


## Returns {"ok": bool, "state": Dictionary}. Invalid input gives ok=false and
## hands back the untouched state.
static func step(state: Dictionary, dt: float, holding: bool) -> Dictionary:
	if not _can_step(state, dt):
		return {"ok": false, "state": state}
	var after: Dictionary = state.duplicate(true)
	var world_dt: float = dt * float(PACE_SCALE[state["pace"]])
	after["t"] = float(state["t"]) + dt
	after["world_t"] = float(state["world_t"]) + world_dt
	_update_turbulence(after, world_dt, holding)
	_move(after, world_dt, holding)
	_judge(after)
	return {"ok": true, "state": after}


static func turbulence(state: Dictionary) -> float:
	return float(state.get("turbulence", 0.0))


static func passed_gates(state: Dictionary) -> int:
	return int(state.get("gates_passed", 0))


static func crashed(state: Dictionary) -> bool:
	return state.get("status", "") == "crashed"


static func finished(state: Dictionary) -> bool:
	return state.get("status", "") == "finished"


static func next_gate(state: Dictionary) -> Dictionary:
	var gates: Array = state["course"]["gates"]
	var index: int = passed_gates(state)
	if index < gates.size():
		return gates[index]
	return {}


## Crosswind push at a course position, in world units per second.
static func wind_at(course: Dictionary, x: float) -> float:
	return Generated.wind_drift(course.get("winds", []), x)


## Kite height as a share of the ceiling, 0 to 1, for the lift indicator.
static func lift_share(state: Dictionary) -> float:
	return clampf(float(state.get("y", 0.0)) / CEILING, 0.0, 1.0)


## Visual guide only, never required: 0 to 1, grows during the first third of
## each cycle and eases down through the rest. It runs on world time, so Slow
## stretches it with the rest of the flight.
static func breath_level(state: Dictionary) -> float:
	var phase: float = fmod(float(state["world_t"]), BREATH_PERIOD) / BREATH_PERIOD
	if phase < BREATH_IN_SHARE:
		return phase / BREATH_IN_SHARE
	return 1.0 - (phase - BREATH_IN_SHARE) / (1.0 - BREATH_IN_SHARE)


static func _can_step(state: Dictionary, dt: float) -> bool:
	if not state.has("status") or state["status"] != "flying":
		return false
	return dt > 0.0 and dt <= MAX_DT


static func _update_turbulence(s: Dictionary, dt: float, holding: bool) -> void:
	var level: float = float(s["turbulence"]) * exp(-dt / TURB_TAU)
	if holding != bool(s["holding"]):
		level += TURB_STEP
		s["switches"] = int(s["switches"]) + 1
	s["turbulence"] = clampf(level, 0.0, 1.0)
	s["holding"] = holding


static func _move(s: Dictionary, world_dt: float, holding: bool) -> void:
	var drift: float = wind_at(s["course"], float(s["x"]))
	var moved: Dictionary = Kinematics.vertical(float(s["vy"]), float(s["base_y"]), holding, world_dt, drift)
	s["vy"] = moved["vy"]
	s["base_y"] = moved["base_y"]
	s["x"] = float(s["x"]) + BASE_FORWARD * world_dt
	s["y"] = float(s["base_y"]) + buffet_offset(s)


## Deterministic gusts: amplitude grows with the square of turbulence, so calm
## air barely moves the kite and a panicked rhythm shoves it hard.
static func buffet_offset(s: Dictionary) -> float:
	var turb: float = float(s["turbulence"])
	var phase: float = float(s["wind_seed"]) * 0.618
	var clock: float = float(s["world_t"])
	var wobble: float = 0.6 * sin(2.3 * clock + phase) + 0.4 * sin(5.1 * clock + 1.7 * phase)
	return turb * turb * BUFFET_AMP * wobble


static func _judge(s: Dictionary) -> void:
	var y: float = float(s["y"])
	if y - KITE_RADIUS < 0.0:
		_end(s, "crashed", "Touched the ground.")
		return
	if y + KITE_RADIUS > CEILING:
		_end(s, "crashed", "Hit the ceiling.")
		return
	var gates: Array = s["course"]["gates"]
	var index: int = int(s["gates_passed"])
	while index < gates.size() and float(s["x"]) >= float(gates[index]["x"]):
		var gate: Dictionary = gates[index]
		var half_gap: float = float(gate["h"]) * 0.5 - KITE_RADIUS
		if absf(y - float(gate["cy"])) > half_gap:
			_end(s, "crashed", "Missed gate %d." % (index + 1))
			return
		index += 1
		s["gates_passed"] = index
	if float(s["x"]) >= float(s["course"]["length"]):
		_end(s, "finished", "")


static func _end(s: Dictionary, status: String, reason: String) -> void:
	s["status"] = status
	s["reason"] = reason
