extends RefCounted
## Saves Pneuma progress, settings and the course in flight to user://pneuma_v1.json.
## Version 1 saves migrate to version 2. Core progress that is corrupt or
## wrong-typed falls back to fresh(); settings, fail counts and the saved run
## fall back to their own defaults. Every helper returns a new Dictionary.

const Courses = preload("res://scripts/courses.gd")
const Rules = preload("res://scripts/breath_rules.gd")
const VERSION: int = 2
const FILE_PATH: String = "user://pneuma_v1.json"
const PACES: Array = ["normal", "slow"]
const TEXT_SCALES: Array = [100, 125, 150]
const MAX_FAILS: int = 999
const MAX_SEED: int = 1000000


static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"unlocked": 1,
		"level": 0,
		"pace": "normal",
		"text_scale": 100,
		"reduce_motion": false,
		"intro_seen": false,
		"fails": _zero_fails(),
		"run": null,
		"calm_best": _empty_records(),
		"haptics": true,
	}


static func _zero_fails() -> Array:
	var out: Array = []
	for i in range(Courses.COUNT):
		out.append(0)
	return out


## One calmest-flight record per course; -1 means no record yet.
static func _empty_records() -> Array:
	var out: Array = []
	for i in range(Courses.COUNT):
		out.append(-1)
	return out


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= float(low) and v <= float(high)


static func _number(value: Variant, low: float, high: float) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and v >= low and v <= high


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var data: Dictionary = raw
	if _whole(data.get("version"), 1, 1):
		return _from_v1(data)
	if not _whole(data.get("version"), VERSION, VERSION):
		return fresh()
	var core: Dictionary = _core(data)
	if core.is_empty():
		return fresh()
	var out: Dictionary = fresh()
	out["unlocked"] = core["unlocked"]
	out["level"] = core["level"]
	out["pace"] = core["pace"]
	out["text_scale"] = _text_scale(data.get("text_scale"))
	out["reduce_motion"] = data.get("reduce_motion") if typeof(data.get("reduce_motion")) == TYPE_BOOL else false
	out["intro_seen"] = data.get("intro_seen") if typeof(data.get("intro_seen")) == TYPE_BOOL else false
	out["fails"] = _fails(data.get("fails"))
	out["calm_best"] = _calm_best(data.get("calm_best"))
	out["haptics"] = data.get("haptics") if typeof(data.get("haptics")) == TYPE_BOOL else true
	out["run"] = _run(data.get("run"), core["level"], core["pace"])
	return out


## Version 1 kept only unlocked, level and pace. Everything else takes defaults.
static func _from_v1(data: Dictionary) -> Dictionary:
	var core: Dictionary = _core(data)
	if core.is_empty():
		return fresh()
	var out: Dictionary = fresh()
	out["unlocked"] = core["unlocked"]
	out["level"] = core["level"]
	out["pace"] = core["pace"]
	return out


static func _core(data: Dictionary) -> Dictionary:
	if not _whole(data.get("unlocked"), 1, Courses.COUNT):
		return {}
	if not _whole(data.get("level"), 0, Courses.COUNT - 1):
		return {}
	if typeof(data.get("pace")) != TYPE_STRING or not PACES.has(data["pace"]):
		return {}
	var level: int = int(data["level"])
	if level >= int(data["unlocked"]):
		return {}
	return {"unlocked": int(data["unlocked"]), "level": level, "pace": String(data["pace"])}


static func _text_scale(value: Variant) -> int:
	if _whole(value, 100, 150) and TEXT_SCALES.has(int(value)):
		return int(value)
	return 100


static func _fails(value: Variant) -> Array:
	var out: Array = _zero_fails()
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != Courses.COUNT:
		return out
	for i in range(Courses.COUNT):
		if _whole(value[i], 0, MAX_FAILS):
			out[i] = int(value[i])
	return out


## Each record is kept only when it is a whole percent from 0 to 100; anything else is -1.
static func _calm_best(value: Variant) -> Array:
	var out: Array = _empty_records()
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != Courses.COUNT:
		return out
	for i in range(Courses.COUNT):
		if _whole(value[i], -1, 100):
			out[i] = int(value[i])
	return out


## A run is kept only when it is for the selected course and every number is in range.
static func _run(value: Variant, level: int, pace: String) -> Variant:
	if value == null or typeof(value) != TYPE_DICTIONARY:
		return null
	var r: Dictionary = value
	var course: Dictionary = Rules.new_course(level)
	if course.is_empty() or r.get("level") != level or r.get("pace") != pace:
		return null
	var gates: int = course["gates"].size()
	var ok: bool = _whole(r.get("seed"), 1, MAX_SEED) and _number(r.get("world_t"), 0.0, 1.0e5) \
		and _number(r.get("t"), 0.0, 1.0e5) and _number(r.get("x"), 0.0, float(course["length"])) \
		and _number(r.get("base_y"), Rules.KITE_RADIUS, Rules.CEILING - Rules.KITE_RADIUS) \
		and _number(r.get("vy"), -30.0, 30.0) and _whole(r.get("switches"), 0, 100000) \
		and _number(r.get("turbulence"), 0.0, 1.0) and _whole(r.get("gates_passed"), 0, gates - 1)
	if not ok:
		return null
	return {
		"level": level, "pace": pace, "seed": int(r["seed"]), "world_t": float(r["world_t"]),
		"t": float(r["t"]), "x": float(r["x"]), "base_y": float(r["base_y"]), "vy": float(r["vy"]),
		"switches": int(r["switches"]), "turbulence": float(r["turbulence"]),
		"gates_passed": int(r["gates_passed"]),
	}


## Rebuilds a paused flight from a saved run; {} when it cannot be used.
static func restore_flight(run: Variant) -> Dictionary:
	if run == null or typeof(run) != TYPE_DICTIONARY:
		return {}
	var course: Dictionary = Rules.new_course(int(run["level"]))
	var flight: Dictionary = Rules.new_flight(course, String(run["pace"]), int(run["seed"]))
	if flight.is_empty():
		return {}
	flight["t"] = float(run["t"])
	flight["world_t"] = float(run["world_t"])
	flight["x"] = float(run["x"])
	flight["base_y"] = float(run["base_y"])
	flight["vy"] = float(run["vy"])
	flight["switches"] = int(run["switches"])
	flight["turbulence"] = float(run["turbulence"])
	flight["gates_passed"] = int(run["gates_passed"])
	flight["holding"] = false
	flight["y"] = float(run["base_y"]) + Rules.buffet_offset(flight)
	return flight


## Snapshot of a flight still in progress, stored with the save.
static func run_from_flight(flight: Dictionary) -> Variant:
	if flight.is_empty() or flight.get("status") != "flying" or float(flight["t"]) <= 0.0:
		return null
	return {
		"level": int(flight["course"]["level"]), "pace": String(flight["pace"]),
		"seed": int(flight["wind_seed"]), "world_t": float(flight["world_t"]), "t": float(flight["t"]),
		"x": float(flight["x"]), "base_y": float(flight["base_y"]), "vy": float(flight["vy"]),
		"switches": int(flight["switches"]), "turbulence": float(flight["turbulence"]),
		"gates_passed": int(flight["gates_passed"]),
	}


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh()
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return fresh()
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return fresh()
	return validated(parser.data)


static func save(data: Dictionary) -> bool:
	var clean: Dictionary = validated(data)
	var temporary: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(clean))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func set_level(data: Dictionary, index: int) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	if index >= 0 and index < int(out["unlocked"]):
		out["level"] = index
		out["run"] = null
	return out


static func set_pace(data: Dictionary, pace: String) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	if PACES.has(pace):
		out["pace"] = pace
		out["run"] = null
	return out


static func set_text_scale(data: Dictionary, percent: int) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	if TEXT_SCALES.has(percent):
		out["text_scale"] = percent
	return out


static func set_reduce_motion(data: Dictionary, on: bool) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["reduce_motion"] = on
	return out


static func set_haptics(data: Dictionary, on: bool) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["haptics"] = on
	return out


static func mark_intro_seen(data: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["intro_seen"] = true
	return out


static func set_run(data: Dictionary, run: Variant) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["run"] = run
	return out


## A lost run adds one to that course's count. Capped so the save stays small.
static func record_crash(data: Dictionary, level: int) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["run"] = null
	if level >= 0 and level < Courses.COUNT:
		out["fails"][level] = mini(MAX_FAILS, int(out["fails"][level]) + 1)
	return out


## Clearing a course opens the one after it, never beyond the last course.
## A calmest-flight peak (0..100) is kept only when it beats the saved record.
static func record_clear(data: Dictionary, level: int, peak_percent: int = -1) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["unlocked"] = maxi(int(out["unlocked"]), mini(Courses.COUNT, level + 2))
	if level >= 0 and level < Courses.COUNT:
		out["fails"][level] = 0
	out["run"] = null
	if peak_percent >= 0 and peak_percent <= 100 and level >= 0 and level < Courses.COUNT:
		var records: Array = out.get("calm_best", _empty_records()).duplicate()
		if records.size() == Courses.COUNT:
			var old: int = int(records[level])
			if old < 0 or peak_percent < old:
				records[level] = peak_percent
				out["calm_best"] = records
	return out


static func text_scale_factor(data: Dictionary) -> float:
	return float(data["text_scale"]) / 100.0
