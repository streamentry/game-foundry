extends RefCounted
## Saves settings, progress and the in-progress run to user:// JSON.
## Any wrong type, bad range or unknown version falls back to fresh().
## Version 1 (first prototype: pace, last, solved) migrates: its values are kept and
## the new fields take their defaults. A version 1 file is read only when no v2 file exists.

const Scenes = preload("res://scripts/karma_scenarios.gd")
const Rules = preload("res://scripts/karma_rules.gd")

const VERSION: int = 2
const FILE_PATH: String = "user://karma_ripples_v2.json"
const LEGACY_PATH: String = "user://karma_ripples_v1.json"
const PACES: Array = ["slow", "normal"]
const TEXT_SCALES: Array = [100, 125, 150]
const SLOW_SECONDS: float = 1.0
const NORMAL_SECONDS: float = 0.5
const MAX_FAILS: int = 99


static func fresh() -> Dictionary:
	return {
		"version": VERSION, "pace": "normal", "text_scale": 100, "reduce_motion": false,
		"intro_seen": false, "last": 0, "solved": _flags(false), "fails": _counts(),
		"run": {},
	}


static func _flags(value: bool) -> Array:
	var flags: Array = []
	for i in range(Scenes.COUNT):
		flags.append(value)
	return flags


static func _counts() -> Array:
	var counts: Array = []
	for i in range(Scenes.COUNT):
		counts.append(0)
	return counts


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func _bools(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != Scenes.COUNT:
		return false
	for flag in value:
		if typeof(flag) != TYPE_BOOL:
			return false
	return true


static func _counts_ok(value: Variant) -> bool:
	if typeof(value) != TYPE_ARRAY or (value as Array).size() != Scenes.COUNT:
		return false
	for n in value:
		if not _whole(n, 0, MAX_FAILS):
			return false
	return true


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var data: Dictionary = raw
	if _whole(data.get("version"), 1, 1):
		return _from_v1(data)
	if not _whole(data.get("version"), VERSION, VERSION):
		return fresh()
	if typeof(data.get("pace")) != TYPE_STRING or PACES.find(data["pace"]) == -1:
		return fresh()
	if not _whole(data.get("text_scale"), 100, 150) or TEXT_SCALES.find(int(data["text_scale"])) == -1:
		return fresh()
	if typeof(data.get("reduce_motion")) != TYPE_BOOL or typeof(data.get("intro_seen")) != TYPE_BOOL:
		return fresh()
	if not _whole(data.get("last"), 0, Scenes.COUNT - 1):
		return fresh()
	if not _bools(data.get("solved")) or not _counts_ok(data.get("fails")):
		return fresh()
	var run: Variant = validated_run(data.get("run"))
	if run == null:
		return fresh()
	return {
		"version": VERSION, "pace": data["pace"], "text_scale": int(data["text_scale"]),
		"reduce_motion": data["reduce_motion"], "intro_seen": data["intro_seen"],
		"last": int(data["last"]), "solved": (data["solved"] as Array).duplicate(),
		"fails": (data["fails"] as Array).duplicate(), "run": run,
	}


static func _from_v1(data: Dictionary) -> Dictionary:
	var base: Dictionary = fresh()
	if typeof(data.get("pace")) != TYPE_STRING or PACES.find(data["pace"]) == -1:
		return base
	if not _whole(data.get("last"), 0, 2):
		return base
	var old: Variant = data.get("solved")
	if typeof(old) != TYPE_ARRAY or (old as Array).size() != 3:
		return base
	for flag in old:
		if typeof(flag) != TYPE_BOOL:
			return base
	base["pace"] = data["pace"]
	base["last"] = int(data["last"])
	for i in range(3):
		base["solved"][i] = old[i]
	return base


## Empty dictionary when there is no run. null when the run is malformed.
static func validated_run(raw: Variant) -> Variant:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var run: Dictionary = raw
	if run.is_empty():
		return {}
	if not _whole(run.get("scene"), 0, Scenes.COUNT - 1):
		return null
	if typeof(run.get("placed")) != TYPE_BOOL or typeof(run.get("villager")) != TYPE_STRING:
		return null
	if typeof(run.get("kind")) != TYPE_STRING or Rules.KINDS.find(run["kind"]) == -1:
		return null
	if not _whole(run.get("intention_tick"), 0, Rules.LOOP_TICKS - 1):
		return null
	if not _whole(run.get("tick"), 0, Rules.LOOP_TICKS):
		return null
	return {
		"scene": int(run["scene"]), "placed": run["placed"], "villager": run["villager"],
		"kind": run["kind"], "intention_tick": int(run["intention_tick"]), "tick": int(run["tick"]),
	}


static func load_saved() -> Dictionary:
	for path in [FILE_PATH, LEGACY_PATH]:
		if not FileAccess.file_exists(path):
			continue
		var file := FileAccess.open(path, FileAccess.READ)
		if file == null:
			return fresh()
		var parser := JSON.new()
		if parser.parse(file.get_as_text()) != OK:
			return fresh()
		return validated(parser.data)
	return fresh()


static func save(data: Dictionary) -> bool:
	var temporary: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func mark_solved(data: Dictionary, index: int) -> void:
	if index >= 0 and index < Scenes.COUNT:
		data["solved"][index] = true


static func record_fail(data: Dictionary, index: int) -> void:
	if index >= 0 and index < Scenes.COUNT and not bool(data["solved"][index]):
		data["fails"][index] = mini(int(data["fails"][index]) + 1, MAX_FAILS)


## Scene 0 is always open; any other scene opens once the one before it is solved.
static func is_unlocked(data: Dictionary, index: int) -> bool:
	if index < 0 or index >= Scenes.COUNT:
		return false
	return index == 0 or bool(data["solved"][index - 1])


static func tick_seconds(pace: String) -> float:
	return SLOW_SECONDS if pace == "slow" else NORMAL_SECONDS


## Rebuilds a run from its saved intention and tick. Replay is deterministic.
static func replay(run: Dictionary) -> Dictionary:
	if run.is_empty():
		return {}
	var state: Dictionary = Rules.new_scenario(int(run["scene"]))
	if bool(run["placed"]):
		var placed: Dictionary = Rules.place_intention(state, str(run["villager"]),
			str(run["kind"]), int(run["intention_tick"]))
		if not bool(placed["ok"]):
			return state
		state = placed["state"]
	for _i in range(int(run["tick"])):
		state = Rules.step(state)
	return state
