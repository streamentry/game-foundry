extends RefCounted
## Pure rules for Empty Boat. No Node, Input, scene or OS-time access.
## Time moves only through step(). Stretch geometry is read (never written) from stretches.gd.
## Cargo adds hitbox radius and mass; shedding is the only way to get smaller.
## Letting go needs stillness: calm fluster, a drift window without steering and a
## cooldown between drops. Refused drops say why and leave the state untouched.

const Stretches = preload("res://scripts/stretches.gd")

const WORLD_WIDTH: float = 100.0
const HULL_RADIUS: float = 1.0
const HULL_MASS: float = 1.0
const STEER_SPEED: float = 18.0
const STEER_RATE: float = 8.0
const SCROLL_SPEED: Dictionary = {"slow": 14.0, "normal": 20.0}
const IMPULSE_PER_MASS: float = 0.08
const HIT_FLUSTER: float = 3.0
const FLUSTER_PER_MASS: float = 3.4
const FLUSTER_DECAY: float = 3.0
const FLUSTER_MAX: float = 100.0
const CALM_FLUSTER: float = 20.0
const DRIFT_WINDOW: Dictionary = {"slow": 1.2, "normal": 1.5}
const DROP_COOLDOWN: Dictionary = {"slow": 2.5, "normal": 3.0}
const LOCK_PER_MASS: float = 0.1
const LOCK_MAX: float = 2.0
const AI_CLOCK_SPEED: float = 20.0
const BUMP_FLASH: float = 1.0
const MAX_DT: float = 0.5
const PACES: Array = ["normal", "slow"]
const ITEMS: Array = ["title", "trophy", "armour", "grudge", "reputation"]
const ITEM_DATA: Dictionary = {
	"title": {"label": "Title", "mass": 3.0, "radius": 2.8},
	"trophy": {"label": "Trophy", "mass": 2.0, "radius": 2.8},
	"armour": {"label": "Armour", "mass": 4.0, "radius": 4.2},
	"grudge": {"label": "Grudge", "mass": 2.0, "radius": 2.1},
	"reputation": {"label": "Reputation", "mass": 3.0, "radius": 2.8},
}
const RUN_NUMBERS: Array = ["dist", "elapsed", "x", "vx", "lock", "fluster", "peak", "bumped", "quiet", "cooldown"]


static func pace_or_normal(pace: String) -> String:
	return pace if PACES.has(pace) else "normal"


## A fresh run on one stretch. The same index and pace always play the same way.
static func new_run(index: int, pace: String) -> Dictionary:
	var cfg: Dictionary = Stretches.config(index)
	var struck: Array = []
	for boat in cfg["boats"]:
		struck.append(false)
	return {
		"index": int(cfg["index"]),
		"pace": pace_or_normal(pace),
		"status": "running",
		"dist": 0.0,
		"elapsed": 0.0,
		"x": WORLD_WIDTH * 0.5,
		"vx": 0.0,
		"lock": 0.0,
		"fluster": 0.0,
		"peak": 0.0,
		"bumped": 0.0,
		"quiet": 0.0,
		"cooldown": 0.0,
		"hits": 0,
		"cargo": ITEMS.duplicate(),
		"shed": [],
		"struck": struck,
	}


## Rebuilds a saved, running run. Any malformed field returns {} so the caller starts fresh.
static func restore(raw: Dictionary) -> Dictionary:
	if not _whole(raw.get("index"), 0, Stretches.COUNT - 1) or typeof(raw.get("pace")) != TYPE_STRING:
		return {}
	if not PACES.has(raw["pace"]) or raw.get("status") != "running":
		return {}
	var base: Dictionary = new_run(int(raw["index"]), String(raw["pace"]))
	var cfg: Dictionary = Stretches.config(int(raw["index"]))
	var bounds: Dictionary = {
		"dist": [0.0, float(cfg["length"])], "elapsed": [0.0, 1.0e7], "x": [0.0, WORLD_WIDTH],
		"vx": [-1000.0, 1000.0], "lock": [0.0, LOCK_MAX], "fluster": [0.0, FLUSTER_MAX],
		"peak": [0.0, FLUSTER_MAX], "bumped": [0.0, BUMP_FLASH], "quiet": [0.0, 1.0e7], "cooldown": [0.0, 60.0],
	}
	for key in RUN_NUMBERS:
		var range_pair: Array = bounds[key]
		if not _number(raw.get(key), range_pair[0], range_pair[1]):
			return {}
		base[key] = float(raw[key])
	if not _whole(raw.get("hits"), 0, 1000000):
		return {}
	base["hits"] = int(raw["hits"])
	var cargo: Variant = raw.get("cargo")
	if typeof(cargo) != TYPE_ARRAY:
		return {}
	var kept: Array = []
	for item in cargo:
		if typeof(item) != TYPE_STRING or not ITEMS.has(item) or kept.has(item):
			return {}
		kept.append(item)
	var shed: Array = []
	for item in ITEMS:
		if not kept.has(item):
			shed.append(item)
	var struck_raw: Variant = raw.get("struck")
	if typeof(struck_raw) != TYPE_ARRAY or (struck_raw as Array).size() != (cfg["boats"] as Array).size():
		return {}
	var struck: Array = []
	for flag in struck_raw:
		if typeof(flag) != TYPE_BOOL:
			return {}
		struck.append(flag)
	base["cargo"] = kept
	base["shed"] = shed
	base["struck"] = struck
	return base


## The state rounded to nine decimals, so a JSON save reloads to exactly the same numbers.
static func snapshot(state: Dictionary) -> Dictionary:
	var out: Dictionary = state.duplicate(true)
	for key in RUN_NUMBERS:
		out[key] = snappedf(float(state[key]), 0.000000001)
	return out


static func stretch(state: Dictionary) -> Dictionary:
	return Stretches.config(int(state["index"]))


static func boats(state: Dictionary) -> Array:
	return stretch(state)["boats"]


static func length(state: Dictionary) -> float:
	return float(stretch(state)["length"])


static func bank_at(state: Dictionary, y: float) -> Vector2:
	return Stretches.bank(stretch(state), y)


## Lateral position of an AI boat at the current elapsed time, kept inside the banks at its row.
static func ai_x(state: Dictionary, boat: Dictionary) -> float:
	var clock: float = float(state["dist"]) / AI_CLOCK_SPEED
	var raw: float = float(boat["cx"]) + float(boat["amp"]) * sin(float(boat["freq"]) * clock + float(boat["phase"]))
	var edge: Vector2 = bank_at(state, float(boat["y"]))
	var r: float = float(boat["r"])
	return clampf(raw, edge.x + r, edge.y - r)


static func carried_count(state: Dictionary) -> int:
	return (state["cargo"] as Array).size()


static func total_mass(state: Dictionary) -> float:
	var mass: float = HULL_MASS
	for item in state["cargo"]:
		mass += float(ITEM_DATA[item]["mass"])
	return mass


static func hitbox_radius(state: Dictionary) -> float:
	var radius: float = HULL_RADIUS
	for item in state["cargo"]:
		radius += float(ITEM_DATA[item]["radius"])
	return radius


## Seconds the player must leave the controls alone before a drop is allowed.
static func drift_window(state: Dictionary) -> float:
	return float(DRIFT_WINDOW[state["pace"]])


## Seconds between one drop and the next allowed drop.
static func drop_cooldown(state: Dictionary) -> float:
	return float(DROP_COOLDOWN[state["pace"]])


## Why the boat is not ready to let go right now, or "" when it is.
static func stillness_block(state: Dictionary) -> String:
	if is_over(state):
		return "run over"
	if float(state["cooldown"]) > 0.0:
		return "wait"
	if float(state["quiet"]) < drift_window(state):
		return "still steering"
	if float(state["fluster"]) > CALM_FLUSTER:
		return "too flustered"
	return ""


## Why one carried item cannot be dropped right now, or "" when it can.
static func drop_block_reason(state: Dictionary, item: String) -> String:
	if not (state["cargo"] as Array).has(item):
		return "not carried"
	return stillness_block(state)


static func can_let_go(state: Dictionary) -> bool:
	return carried_count(state) > 0 and stillness_block(state) == ""


## Progress toward the drift window, 0 to 1, for the stillness bar.
static func stillness_ratio(state: Dictionary) -> float:
	return clampf(float(state["quiet"]) / drift_window(state), 0.0, 1.0)


## One line for the player explaining the current refusal or readiness.
static func letting_go_hint(state: Dictionary) -> String:
	if carried_count(state) == 0:
		return "Nothing left to let go."
	match stillness_block(state):
		"run over":
			return "The run is over."
		"wait":
			return "Wait %.1f s before the next drop." % float(state["cooldown"])
		"still steering":
			return "Steering. Release for %.1f s." % (drift_window(state) - float(state["quiet"]))
		"too flustered":
			return "Too flustered. Fluster %d or less." % int(CALM_FLUSTER)
	return "Calm. A drop is ready."


## Drops one carried item for the rest of the run. Refused drops return ok=false,
## a reason, and the same state object.
static func shed(state: Dictionary, item: String) -> Dictionary:
	var reason: String = drop_block_reason(state, item)
	if reason != "":
		return {"ok": false, "reason": reason, "state": state}
	var next: Dictionary = state.duplicate(true)
	(next["cargo"] as Array).erase(item)
	(next["shed"] as Array).append(item)
	next["cooldown"] = drop_cooldown(state)
	return {"ok": true, "reason": "", "state": next}


## Advances the run by dt seconds. steer is -1 (left), 0 or 1 (right).
## Invalid dt, steer or a finished run returns ok=false and the original state.
static func step(state: Dictionary, dt: float, steer: int) -> Dictionary:
	if not _valid_step(state, dt, steer):
		return {"ok": false, "state": state}
	var next: Dictionary = state.duplicate(true)
	var locked: bool = float(state["lock"]) > 0.0
	_advance_river(next, dt)
	_track_stillness(next, dt, steer)
	_steer_boat(next, dt, steer, locked)
	_collide(next)
	_settle(next)
	return {"ok": true, "state": next}


static func is_over(state: Dictionary) -> bool:
	return state["status"] != "running"


static func is_won(state: Dictionary) -> bool:
	return state["status"] == "won"


static func progress_ratio(state: Dictionary) -> float:
	return clampf(float(state["dist"]) / length(state), 0.0, 1.0)


static func fluster_ratio(state: Dictionary) -> float:
	return clampf(float(state["fluster"]) / FLUSTER_MAX, 0.0, 1.0)


## How far the run stayed from losing: 100 minus the highest Fluster reached.
static func margin(state: Dictionary) -> float:
	return FLUSTER_MAX - float(state["peak"])


## One short line from the captain, chosen from cargo and the latest bump.
static func captain_line(state: Dictionary) -> String:
	if is_won(state):
		return "Captain: 'Ashore. Nobody needs to hear about the bump.'"
	if is_over(state):
		return "Captain: 'Enough. Everyone off the boat.'"
	var count: int = carried_count(state)
	var bumped: bool = float(state["bumped"]) > 0.0
	if bumped and count >= 4:
		return "Captain: 'Careful! The title is delicate!'"
	if bumped and count >= 1:
		return "Captain: 'Ouch. That one was my reputation.'"
	if bumped:
		return "Captain: *shrugs* 'Bump. Still floating.'"
	if count >= 4:
		return "Captain: 'Plenty aboard. Mind the trophy.'"
	if count >= 1:
		return "Captain: 'Keep steady, and keep the bow up.'"
	return "Captain: 'Nothing left to carry. Lovely.'"


static func _valid_step(state: Dictionary, dt: float, steer: int) -> bool:
	if state["status"] != "running":
		return false
	if not is_finite(dt) or dt <= 0.0 or dt > MAX_DT:
		return false
	return [-1, 0, 1].has(steer)


## Scroll, lateral motion, lock and Fluster run on stretch time; stillness and cooldown
## are real seconds the player reads on screen, and the bump flash is cosmetic.
static func _advance_river(state: Dictionary, dt: float) -> void:
	var speed: float = float(SCROLL_SPEED[state["pace"]])
	var span: float = dt * _pace_ratio(state)
	state["elapsed"] = float(state["elapsed"]) + dt
	state["dist"] = float(state["dist"]) + speed * dt
	state["lock"] = maxf(0.0, float(state["lock"]) - span)
	state["bumped"] = maxf(0.0, float(state["bumped"]) - dt)
	state["cooldown"] = maxf(0.0, float(state["cooldown"]) - dt)
	state["fluster"] = maxf(0.0, float(state["fluster"]) - FLUSTER_DECAY * span)


## Slow scrolls at 0.7 of Normal, so stretch time runs slower per real second by this ratio.
static func _pace_ratio(state: Dictionary) -> float:
	return float(SCROLL_SPEED[state["pace"]]) / float(SCROLL_SPEED["normal"])


## Any steer input restarts the drift window; a quiet frame adds to it.
static func _track_stillness(state: Dictionary, dt: float, steer: int) -> void:
	state["quiet"] = 0.0 if steer != 0 else float(state["quiet"]) + dt


## Lateral motion runs on stretch time (distance travelled), so pace only changes the clock.
static func _steer_boat(state: Dictionary, dt: float, steer: int, locked: bool) -> void:
	var span: float = dt * _pace_ratio(state)
	var target: float = 0.0 if locked else float(steer) * STEER_SPEED
	var rate: float = 2.0 if locked else STEER_RATE * sqrt(HULL_MASS / total_mass(state))
	var vx: float = lerpf(float(state["vx"]), target, minf(1.0, rate * span))
	var radius: float = hitbox_radius(state)
	var edge: Vector2 = bank_at(state, float(state["dist"]))
	var x: float = float(state["x"]) + vx * span
	var low: float = edge.x + radius
	var high: float = edge.y - radius
	if x <= low or x >= high:
		x = clampf(x, low, high)
		vx = 0.0
	state["vx"] = vx
	state["x"] = x


## Each AI boat can bump the player once per pass. Heavier cargo bumps harder.
static func _collide(state: Dictionary) -> void:
	var mass: float = total_mass(state)
	var radius: float = hitbox_radius(state)
	var x: float = float(state["x"])
	var dist: float = float(state["dist"])
	var list: Array = boats(state)
	var struck: Array = state["struck"]
	for i in range(list.size()):
		if struck[i]:
			continue
		var boat: Dictionary = list[i]
		var by: float = float(boat["y"]) - dist
		var bx: float = ai_x(state, boat)
		if Vector2(bx - x, by).length() < radius + float(boat["r"]):
			struck[i] = true
			_bump(state, 1.0 if x >= bx else -1.0, mass)


## Fluster one bump adds: the flat hit cost plus cargo mass, scaled by the stretch's bump_scale.
static func bump_cost(state: Dictionary, mass: float) -> float:
	return HIT_FLUSTER + FLUSTER_PER_MASS * mass * float(stretch(state)["bump_scale"])


static func _bump(state: Dictionary, direction: float, mass: float) -> void:
	state["vx"] = float(state["vx"]) + direction * IMPULSE_PER_MASS * mass
	state["fluster"] = float(state["fluster"]) + bump_cost(state, mass)
	state["peak"] = maxf(float(state["peak"]), float(state["fluster"]))
	state["lock"] = minf(LOCK_MAX, maxf(float(state["lock"]), LOCK_PER_MASS * mass))
	state["bumped"] = BUMP_FLASH
	state["hits"] = int(state["hits"]) + 1


static func _settle(state: Dictionary) -> void:
	if float(state["fluster"]) >= FLUSTER_MAX:
		state["fluster"] = FLUSTER_MAX
		state["peak"] = minf(float(state["peak"]), FLUSTER_MAX)
		state["status"] = "lost"
	elif float(state["dist"]) >= length(state):
		state["dist"] = length(state)
		state["status"] = "won"


static func _number(value: Variant, low: float, high: float) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and v >= low and v <= high


static func _whole(value: Variant, low: int, high: int) -> bool:
	if not _number(value, float(low), float(high)):
		return false
	return floorf(float(value)) == float(value)
