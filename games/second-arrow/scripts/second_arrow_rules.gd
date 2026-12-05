extends RefCounted
## The Second Arrow: pure rules for a calm ridge prototype.
## First Arrows always land. Second Arrows can be dissolved before they reach
## the centre. Public functions work on a private copy and return
## {"ok": bool, "state": Dictionary}. Invalid input returns the original state.
## No nodes, no Input, no OS time. Randomness comes from two integer LCG streams
## stored in the state:
##   "rng"       the wave schedule: First Arrow gaps, the label pool per wave,
##               the First Arrow labels and how many Second Arrows each landing
##               spawns. Its consumption never depends on the player's choices,
##               so the same seed always brings the same First Arrow timetable.
##   "arrow_rng" each Second Arrow's shape and path, and hit spawns.
## Every event is appended to state["events"], so a run can be compared trace
## by trace.

const VERSION: int = 2
const PACE_SLOW: String = "slow"
const PACE_NORMAL: String = "normal"
const STATUS_PLAYING: String = "playing"
const STATUS_LOST: String = "lost"
const STATUS_WON: String = "won"
const STANCE_NONE: String = "none"
const STANCE_ABSORB: String = "absorb"
const STANCE_DODGE: String = "dodge"
const SCHEDULE_STREAM: String = "rng"
const ARROW_STREAM: String = "arrow_rng"

const WAVES: int = 10
const STEADINESS_MAX: float = 20.0
const FIRST_DELAY: float = 2.0
const FIRST_PAIN: float = 1.0
const SECOND_COST: float = 3.0
const REGEN_PER_SECOND: float = 0.5
const RIM_RADIUS: float = 0.9
const HIT_RADIUS: float = 0.15
const SPAWN_JITTER: float = 0.12
const HIT_SPAWNS: int = 2
const ABSORB_SPAWNS_MIN: int = 1
const ABSORB_SPAWNS_MAX: int = 2
const UNTOUCHED_SPAWNS_MIN: int = 2
const UNTOUCHED_SPAWNS_MAX: int = 3
const DODGE_SPAWNS_MIN: int = 4
const DODGE_SPAWNS_MAX: int = 6
const MAX_ACTIVE: int = 40
const SUBSTEP: float = 0.05
const MAX_DT: float = 5.0

## Pace scales arrow speed and every wave gap. Slow stretches gaps by SLOW_SCALE.
const SLOW_SPEED: float = 0.065
const NORMAL_SPEED: float = 0.10
const SLOW_SCALE: float = 1.5
const SLOW_LEAD: float = 3.0
const NORMAL_LEAD: float = 2.0

## Wave gaps on Normal, in seconds. A quarter of gaps are close pairs, a quarter
## are long lulls, and the rest are steady. Slow multiplies each band by SLOW_SCALE.
const CLOSE_CHANCE: float = 0.25
const LULL_CHANCE: float = 0.25
const CLOSE_INTERVAL_MIN: float = 3.5
const CLOSE_INTERVAL_MAX: float = 4.5
const STEADY_INTERVAL_MIN: float = 5.0
const STEADY_INTERVAL_MAX: float = 7.0
const LULL_INTERVAL_MIN: float = 7.5
const LULL_INTERVAL_MAX: float = 9.0

## Second Arrow speed, as a multiplier on the pace speed.
const SPEED_MIN: float = 0.85
const SPEED_MAX: float = 1.15
const HOT_SPEED_MIN: float = 1.8
const HOT_SPEED_MAX: float = 2.2
## Some Second Arrows curve (a total sideways turn over the approach) or wobble
## (a small sine sway). Both only change the angle, never the distance to the centre.
const CURVE_CHANCE: float = 0.35
const CURVE_MAX: float = 0.3
const WOBBLE_CHANCE: float = 0.3
const WOBBLE_MAX: float = 0.1
const WOBBLE_RATE: float = 1.5

const FIRST_LABELS: Array = ["Cold", "Illness", "Loss", "Injury"]
const SECOND_LABELS: Array = [
	"Panic", "Blame", "Why me?", "Revenge", "Worry",
	"Regret", "Grudge", "Dread", "Shame", "Envy",
]
const WAVE_LABEL_POOL: int = 4
const MAX_WAVES: int = 30
## Losses of the same stage before the first hint, and before the plainer hint.
const HINT_LOSSES: int = 2
const PLAIN_HINT_LOSSES: int = 4

## Win tiers: the share of STEADINESS_MAX left at the win.
const TIER_STEADY_SHARE: float = 0.85
const TIER_SETTLED_SHARE: float = 0.5

const LCG_MULTIPLIER: int = 1103515245
const LCG_INCREMENT: int = 12345
const LCG_MASK: int = 0x7fffffff
const LCG_SCALE: float = 2147483648.0
const ARROW_SALT: int = 0x5bd1e995


static func valid_pace(pace: Variant) -> bool:
	return typeof(pace) == TYPE_STRING and pace in [PACE_SLOW, PACE_NORMAL]


static func pace_speed(pace: String) -> float:
	return SLOW_SPEED if pace == PACE_SLOW else NORMAL_SPEED


static func pace_scale(pace: String) -> float:
	return SLOW_SCALE if pace == PACE_SLOW else 1.0


## Shortest and longest gap between two First Arrow telegraphs for this pace.
static func pace_interval_min(pace: String) -> float:
	return CLOSE_INTERVAL_MIN * pace_scale(pace)


static func pace_interval_max(pace: String) -> float:
	return LULL_INTERVAL_MAX * pace_scale(pace)


static func pace_lead(pace: String) -> float:
	return SLOW_LEAD if pace == PACE_SLOW else NORMAL_LEAD


## Inclusive {min, max} count of Second Arrows a First Arrow landing spawns.
static func landing_bounds(stance: String) -> Vector2i:
	match stance:
		STANCE_ABSORB:
			return Vector2i(ABSORB_SPAWNS_MIN, ABSORB_SPAWNS_MAX)
		STANCE_DODGE:
			return Vector2i(DODGE_SPAWNS_MIN, DODGE_SPAWNS_MAX)
		_:
			return Vector2i(UNTOUCHED_SPAWNS_MIN, UNTOUCHED_SPAWNS_MAX)


static func new_run(seed_value: int, pace: String) -> Dictionary:
	return new_run_with(seed_value, pace, default_config())


## A run with its own stage settings (see stages.gd). Missing or invalid config
## values fall back to the defaults; out-of-range numbers are clamped.
static func new_run_with(seed_value: int, pace: String, config: Variant) -> Dictionary:
	var chosen: String = pace if valid_pace(pace) else PACE_NORMAL
	var base: int = seed_value & LCG_MASK
	return {
		"version": VERSION,
		"seed": seed_value,
		"pace": chosen,
		"config": normalized_config(config),
		"rng": base,
		"arrow_rng": ((base ^ ARROW_SALT) * LCG_MULTIPLIER + LCG_INCREMENT) & LCG_MASK,
		"time": 0.0,
		"steadiness": STEADINESS_MAX,
		"started": 0,
		"landed": 0,
		"next_wave_at": FIRST_DELAY,
		"incoming": false,
		"incoming_at": 0.0,
		"incoming_label": 0,
		"pool": [0, 1, 2, 3],
		"stance": STANCE_NONE,
		"arrows": [],
		"events": [],
		"next_id": 1,
		"status": STATUS_PLAYING,
		"stats": {
			"absorbed": 0, "dodged": 0, "untouched": 0,
			"spawned": 0, "reached": 0, "dissolved": 0, "dropped": 0,
			"low": STEADINESS_MAX,
		},
	}


static func default_config() -> Dictionary:
	return {
		"waves": WAVES, "gap_scale": 1.0, "speed_scale": 1.0, "spawn_bonus": 0,
		"curve_chance": CURVE_CHANCE, "wobble_chance": WOBBLE_CHANCE,
	}


static func normalized_config(config: Variant) -> Dictionary:
	if typeof(config) != TYPE_DICTIONARY:
		return default_config()
	var data: Dictionary = config
	return {
		"waves": clampi(int(_number(data, "waves", float(WAVES))), 1, MAX_WAVES),
		"gap_scale": clampf(_number(data, "gap_scale", 1.0), 0.5, 2.0),
		"speed_scale": clampf(_number(data, "speed_scale", 1.0), 0.5, 2.0),
		"spawn_bonus": clampi(int(_number(data, "spawn_bonus", 0.0)), 0, 3),
		"curve_chance": clampf(_number(data, "curve_chance", CURVE_CHANCE), 0.0, 1.0),
		"wobble_chance": clampf(_number(data, "wobble_chance", WOBBLE_CHANCE), 0.0, 1.0),
	}


static func _number(data: Dictionary, key: String, fallback: float) -> float:
	var value: Variant = data.get(key)
	if not _is_num(value):
		return fallback
	return float(value)


## Hint tiers after repeated losses of the same stage: 0 none, 1 a question,
## 2 a plainer nudge. The first hint waits for HINT_LOSSES losses.
static func hint_tier(losses: int) -> int:
	if losses >= PLAIN_HINT_LOSSES:
		return 2
	if losses >= HINT_LOSSES:
		return 1
	return 0


static func total_waves(state: Dictionary) -> int:
	return int((state["config"] as Dictionary)["waves"])


## A copy of the run that is safe to store: the event trace is dropped.
static func for_save(state: Dictionary) -> Dictionary:
	var copy: Dictionary = state.duplicate(true)
	copy["events"] = []
	return copy


## True when saved data has the shape and value ranges of a run this build can
## continue. Anything else is rejected, and the caller starts a fresh run.
static func is_saved_run(data: Variant) -> bool:
	if typeof(data) != TYPE_DICTIONARY:
		return false
	var d: Dictionary = data
	if not _is_num(d.get("version")) or int(d["version"]) != VERSION:
		return false
	if not valid_pace(d.get("pace")) or typeof(d.get("config")) != TYPE_DICTIONARY:
		return false
	if d.get("status") not in [STATUS_PLAYING, STATUS_LOST, STATUS_WON]:
		return false
	if d.get("stance") not in [STANCE_NONE, STANCE_ABSORB, STANCE_DODGE]:
		return false
	if typeof(d.get("incoming")) != TYPE_BOOL or typeof(d.get("arrows")) != TYPE_ARRAY:
		return false
	if typeof(d.get("events")) != TYPE_ARRAY or typeof(d.get("stats")) != TYPE_DICTIONARY:
		return false
	if typeof(d.get("pool")) != TYPE_ARRAY:
		return false
	for key in ["seed", "time", "steadiness", "started", "landed", "next_wave_at", "incoming_at",
			"incoming_label", "next_id", "rng", "arrow_rng"]:
		if not _is_num(d.get(key)):
			return false
	var steadiness: float = float(d["steadiness"])
	if steadiness < 0.0 or steadiness > STEADINESS_MAX:
		return false
	for arrow in d["arrows"]:
		if typeof(arrow) != TYPE_DICTIONARY:
			return false
		var a: Dictionary = arrow
		for key in ["id", "label", "r", "a", "base", "speed", "curve", "wob", "wph"]:
			if not _is_num(a.get(key)):
				return false
		if typeof(a.get("hot")) != TYPE_BOOL:
			return false
	return true


static func _is_num(value: Variant) -> bool:
	return (typeof(value) == TYPE_INT or typeof(value) == TYPE_FLOAT) and is_finite(float(value))


## Advances time by dt seconds, in fixed substeps. Long hitches are capped.
static func step(state: Dictionary, dt: float) -> Dictionary:
	if not is_playing(state) or is_nan(dt) or is_inf(dt) or dt < 0.0:
		return _result(false, state)
	var work: Dictionary = state.duplicate(true)
	var remaining: float = minf(dt, MAX_DT)
	while remaining > 0.0 and work["status"] == STATUS_PLAYING:
		var h: float = minf(SUBSTEP, remaining)
		_advance(work, h)
		remaining -= h
	return _result(true, work)


## ABSORB: accept the incoming First Arrow. It still lands; it spawns the fewest
## Second Arrows. Only valid while an arrow is telegraphing and no stance is set.
static func absorb(state: Dictionary) -> Dictionary:
	return _set_stance(state, STANCE_ABSORB)


## DODGE: brace or move away. The First Arrow still lands, and it spawns more,
## faster Second Arrows.
static func dodge(state: Dictionary) -> Dictionary:
	return _set_stance(state, STANCE_DODGE)


## DISSOLVE: clear one Second Arrow by id before it reaches the centre.
static func dissolve(state: Dictionary, arrow_id: int) -> Dictionary:
	if not is_playing(state):
		return _result(false, state)
	var index: int = _index_of(state["arrows"], arrow_id)
	if index < 0:
		return _result(false, state)
	var work: Dictionary = state.duplicate(true)
	(work["arrows"] as Array).remove_at(index)
	var stats: Dictionary = work["stats"]
	stats["dissolved"] = int(stats["dissolved"]) + 1
	_log(work, {"kind": "dissolve", "t": float(work["time"]), "id": arrow_id})
	_resolve(work)
	return _result(true, work)


static func is_playing(state: Dictionary) -> bool:
	return _is_state(state) and state["status"] == STATUS_PLAYING


static func is_over(state: Dictionary) -> bool:
	return _is_state(state) and state["status"] != STATUS_PLAYING


static func is_won(state: Dictionary) -> bool:
	return _is_state(state) and state["status"] == STATUS_WON


static func is_lost(state: Dictionary) -> bool:
	return _is_state(state) and state["status"] == STATUS_LOST


## Win tier from the steadiness left at the win: 0 when the run is not won,
## otherwise 1, 2 or 3 (see TIER_STEADY_SHARE and TIER_SETTLED_SHARE). Pure and
## deterministic; it only describes the finished run.
static func win_tier(state: Dictionary) -> int:
	if not is_won(state):
		return 0
	var share: float = clampf(float(state["steadiness"]) / STEADINESS_MAX, 0.0, 1.0)
	if share >= TIER_STEADY_SHARE:
		return 3
	if share >= TIER_SETTLED_SHARE:
		return 2
	return 1


## Id of the Second Arrow closest to the centre, or -1 when none are active.
static func nearest_arrow_id(state: Dictionary) -> int:
	var best_id: int = -1
	var best_r: float = INF
	for arrow in state["arrows"]:
		var radius: float = float(arrow["r"])
		if radius < best_r:
			best_r = radius
			best_id = int(arrow["id"])
	return best_id


## Board offset in unit radii: the centre is Vector2.ZERO, the rim is RIM_RADIUS.
static func arrow_offset(arrow: Dictionary) -> Vector2:
	return Vector2.from_angle(float(arrow["a"])) * float(arrow["r"])


static func is_hot(arrow: Dictionary) -> bool:
	return bool(arrow["hot"])


static func first_label(index: int) -> String:
	return str(FIRST_LABELS[clampi(index, 0, FIRST_LABELS.size() - 1)])


static func second_label(index: int) -> String:
	return str(SECOND_LABELS[clampi(index, 0, SECOND_LABELS.size() - 1)])


static func seconds_until_landing(state: Dictionary) -> float:
	if not _is_state(state) or not state["incoming"]:
		return 0.0
	return maxf(0.0, float(state["incoming_at"]) - float(state["time"]))


static func _is_state(state: Variant) -> bool:
	if typeof(state) != TYPE_DICTIONARY:
		return false
	var data: Dictionary = state
	return data.get("version") == VERSION and data.has("arrows") \
		and data.has("status") and data.has("rng") and data.has("stats") \
		and data.has("events")


static func _result(ok: bool, state: Dictionary) -> Dictionary:
	return {"ok": ok, "state": state}


static func _set_stance(state: Dictionary, stance: String) -> Dictionary:
	if not is_playing(state) or not state["incoming"] or state["stance"] != STANCE_NONE:
		return _result(false, state)
	var work: Dictionary = state.duplicate(true)
	work["stance"] = stance
	return _result(true, work)


static func _index_of(arrows: Array, arrow_id: int) -> int:
	for i in range(arrows.size()):
		if int(arrows[i]["id"]) == arrow_id:
			return i
	return -1


## Internal helpers below mutate the private work copy made by a public function.
static func _cfg(work: Dictionary, key: String) -> Variant:
	return (work["config"] as Dictionary)[key]


static func _waves(work: Dictionary) -> int:
	return int(_cfg(work, "waves"))


## Landing spawn bounds for this run: the stance bounds plus the stage's Normal bonus.
## The bonus applies on Normal only, so Slow keeps the same stage winnable.
static func _landing(work: Dictionary, stance: String) -> Vector2i:
	var base: Vector2i = landing_bounds(stance)
	var bonus: int = int(_cfg(work, "spawn_bonus")) if work["pace"] == PACE_NORMAL else 0
	return Vector2i(base.x + bonus, base.y + bonus)


## Second Arrow drift per second. Slow is fixed; Normal scales with the stage.
static func _drift(work: Dictionary) -> float:
	if work["pace"] == PACE_NORMAL:
		return NORMAL_SPEED * float(_cfg(work, "speed_scale"))
	return SLOW_SPEED

static func _advance(work: Dictionary, h: float) -> void:
	work["time"] = float(work["time"]) + h
	if not work["incoming"] and int(work["started"]) < _waves(work) \
			and float(work["time"]) >= float(work["next_wave_at"]):
		_telegraph(work)
	if work["incoming"] and float(work["time"]) >= float(work["incoming_at"]):
		_land(work)
	_move_arrows(work, h)
	_regen(work, h)
	_resolve(work)


static func _telegraph(work: Dictionary) -> void:
	var pace: String = work["pace"]
	work["started"] = int(work["started"]) + 1
	work["incoming"] = true
	work["incoming_at"] = float(work["next_wave_at"]) + pace_lead(pace)
	work["incoming_label"] = _pick(work, SCHEDULE_STREAM, FIRST_LABELS.size())
	work["stance"] = STANCE_NONE
	_log(work, {"kind": "telegraph", "t": float(work["time"]),
		"due": float(work["next_wave_at"]), "label": int(work["incoming_label"])})


static func _land(work: Dictionary) -> void:
	var stance: String = work["stance"]
	var stats: Dictionary = work["stats"]
	var bounds: Vector2i = _landing(work, stance)
	var spawns: int = bounds.x + _pick(work, SCHEDULE_STREAM, bounds.y - bounds.x + 1)
	match stance:
		STANCE_ABSORB:
			stats["absorbed"] = int(stats["absorbed"]) + 1
		STANCE_DODGE:
			stats["dodged"] = int(stats["dodged"]) + 1
		_:
			stats["untouched"] = int(stats["untouched"]) + 1
	work["landed"] = int(work["landed"]) + 1
	work["steadiness"] = float(work["steadiness"]) - FIRST_PAIN
	work["incoming"] = false
	work["stance"] = STANCE_NONE
	work["next_wave_at"] = float(work["next_wave_at"]) + _interval(work)
	work["pool"] = _draw_pool(work)
	_log(work, {"kind": "land", "t": float(work["time"]), "stance": stance, "spawns": spawns})
	for i in range(spawns):
		_spawn(work, stance == STANCE_DODGE)


## Gap to the next First Arrow telegraph: close pair, steady or long lull.
static func _interval(work: Dictionary) -> float:
	var pace: String = work["pace"]
	var band: float = _roll_from(work, SCHEDULE_STREAM)
	var low: float = STEADY_INTERVAL_MIN
	var high: float = STEADY_INTERVAL_MAX
	if band < CLOSE_CHANCE:
		low = CLOSE_INTERVAL_MIN
		high = CLOSE_INTERVAL_MAX
	elif band >= 1.0 - LULL_CHANCE:
		low = LULL_INTERVAL_MIN
		high = LULL_INTERVAL_MAX
	return lerpf(low, high, _roll_from(work, SCHEDULE_STREAM)) * pace_scale(pace) * float(_cfg(work, "gap_scale"))


## Four distinct second-arrow labels for this wave, drawn from the larger pool.
static func _draw_pool(work: Dictionary) -> Array:
	var pool: Array = []
	while pool.size() < WAVE_LABEL_POOL:
		var pick: int = _pick(work, SCHEDULE_STREAM, SECOND_LABELS.size())
		if not pool.has(pick):
			pool.append(pick)
	return pool


static func _spawn(work: Dictionary, hot: bool) -> void:
	var arrows: Array = work["arrows"]
	var stats: Dictionary = work["stats"]
	if arrows.size() >= MAX_ACTIVE:
		stats["dropped"] = int(stats["dropped"]) + 1
		_log(work, {"kind": "drop", "t": float(work["time"])})
		return
	var arrow: Dictionary = _new_arrow(work, hot)
	arrows.append(arrow)
	work["next_id"] = int(work["next_id"]) + 1
	stats["spawned"] = int(stats["spawned"]) + 1
	_log(work, {"kind": "spawn", "t": float(work["time"]), "id": int(arrow["id"]),
		"label": int(arrow["label"]), "hot": hot, "speed": float(arrow["speed"]),
		"base": float(arrow["base"]), "curve": float(arrow["curve"]), "wob": float(arrow["wob"])})


static func _new_arrow(work: Dictionary, hot: bool) -> Dictionary:
	var pool: Array = work["pool"]
	var arrow: Dictionary = {"id": int(work["next_id"]), "hot": hot}
	arrow["label"] = int(pool[_pick(work, ARROW_STREAM, pool.size())])
	arrow["r"] = RIM_RADIUS - SPAWN_JITTER * _roll_from(work, ARROW_STREAM)
	arrow["base"] = _roll_from(work, ARROW_STREAM) * TAU
	arrow["speed"] = _speed(work, hot)
	var turn_roll: float = _roll_from(work, ARROW_STREAM)
	var turn_sign: float = _roll_from(work, ARROW_STREAM) * 2.0 - 1.0
	arrow["curve"] = turn_sign * CURVE_MAX if turn_roll < float(_cfg(work, "curve_chance")) else 0.0
	var wobble_roll: float = _roll_from(work, ARROW_STREAM)
	var wobble_amp: float = _roll_from(work, ARROW_STREAM) * WOBBLE_MAX
	arrow["wob"] = wobble_amp if wobble_roll < float(_cfg(work, "wobble_chance")) else 0.0
	arrow["wph"] = _roll_from(work, ARROW_STREAM) * TAU
	_aim(arrow, float(work["time"]))
	return arrow


static func _speed(work: Dictionary, hot: bool) -> float:
	if hot:
		return lerpf(HOT_SPEED_MIN, HOT_SPEED_MAX, _roll_from(work, ARROW_STREAM))
	return lerpf(SPEED_MIN, SPEED_MAX, _roll_from(work, ARROW_STREAM))


## Sets the angle from the base bearing, the curve (grows with progress inward)
## and a small wobble sway over time.
static func _aim(arrow: Dictionary, time: float) -> void:
	var progress: float = clampf((RIM_RADIUS - float(arrow["r"])) / (RIM_RADIUS - HIT_RADIUS), 0.0, 1.0)
	var sway: float = float(arrow["wob"]) * sin(float(arrow["wph"]) + WOBBLE_RATE * time)
	arrow["a"] = float(arrow["base"]) + float(arrow["curve"]) * progress + sway


## Drifts Second Arrows inward. An arrow that reaches the centre costs steadiness
## and spawns more arrows at the rim (the spiral).
static func _move_arrows(work: Dictionary, h: float) -> void:
	var speed: float = _drift(work)
	var arrows: Array = work["arrows"]
	var time: float = float(work["time"])
	var survivors: Array = []
	var arrivals: Array = []
	for arrow in arrows:
		var moved: float = float(arrow["r"]) - speed * float(arrow["speed"]) * h
		if moved <= HIT_RADIUS:
			arrivals.append(bool(arrow["hot"]))
			var stats: Dictionary = work["stats"]
			stats["reached"] = int(stats["reached"]) + 1
			work["steadiness"] = float(work["steadiness"]) - SECOND_COST
			_log(work, {"kind": "reach", "t": time, "id": int(arrow["id"])})
		else:
			arrow["r"] = moved
			_aim(arrow, time)
			survivors.append(arrow)
	work["arrows"] = survivors
	for hot in arrivals:
		for i in range(HIT_SPAWNS):
			_spawn(work, hot)


static func _regen(work: Dictionary, h: float) -> void:
	if (work["arrows"] as Array).is_empty():
		work["steadiness"] = minf(STEADINESS_MAX, float(work["steadiness"]) + REGEN_PER_SECOND * h)


static func _resolve(work: Dictionary) -> void:
	var steadiness: float = clampf(float(work["steadiness"]), 0.0, STEADINESS_MAX)
	work["steadiness"] = steadiness
	var stats: Dictionary = work["stats"]
	stats["low"] = minf(float(stats["low"]), steadiness)
	var before: String = work["status"]
	if steadiness <= 0.0:
		work["status"] = STATUS_LOST
	elif int(work["landed"]) >= _waves(work) and not work["incoming"] \
			and (work["arrows"] as Array).is_empty():
		work["status"] = STATUS_WON
	if work["status"] != before:
		_log(work, {"kind": "end", "t": float(work["time"]), "status": work["status"]})


static func _log(work: Dictionary, event: Dictionary) -> void:
	(work["events"] as Array).append(event)


## Deterministic integer LCG on one named stream; returns a float in [0, 1).
static func _roll_from(work: Dictionary, stream: String) -> float:
	var value: int = (int(work[stream]) * LCG_MULTIPLIER + LCG_INCREMENT) & LCG_MASK
	work[stream] = value
	return float(value) / LCG_SCALE


static func _pick(work: Dictionary, stream: String, count: int) -> int:
	return mini(int(_roll_from(work, stream) * count), count - 1)
