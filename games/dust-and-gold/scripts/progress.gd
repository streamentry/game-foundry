extends RefCounted
## Saves settings, banked points, the palette choice, garden progress and the attempt in
## progress to user://dust_and_gold.json. Corrupt or wrong-typed data falls back to fresh().
## Version 1 saves (one garden, no settings) keep their banked points and palette.

const Rules = preload("res://scripts/dust_rules.gd")
const Gardens = preload("res://scripts/gardens.gd")
const GardenRun = preload("res://scripts/garden_run.gd")
const VERSION: int = 2
const FILE_PATH: String = "user://dust_and_gold.json"
const LEGACY_PATH: String = "user://dust_and_gold_v1.json"
const TEXT_PERCENTS: Array = [100, 125, 150]


static func default_settings() -> Dictionary:
	return {"pace": 1, "text_percent": 100, "reduce_motion": false, "help_seen": false, "strong_contrast": false}


static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"total_banked": 0,
		"sweeps": 0,
		"palette": 0,
		"passed": 0,
		"failures": 0,
		"failed_garden": -1,
		"settings": default_settings(),
		"run": GardenRun.start(0),
	}


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var data: Dictionary = raw
	if not Rules.is_whole(data.get("version")):
		return fresh()
	var version: int = int(data["version"])
	if version == 1:
		return _from_version_one(data)
	if version != VERSION:
		return fresh()
	for key in ["total_banked", "sweeps", "palette", "passed", "failures", "failed_garden"]:
		if not Rules.is_whole(data.get(key)):
			return fresh()
	var total: int = int(data["total_banked"])
	var passed: int = int(data["passed"])
	var palette: int = int(data["palette"])
	var failed_garden: int = int(data["failed_garden"])
	if total < 0 or int(data["sweeps"]) < 0 or int(data["failures"]) < 0:
		return fresh()
	if passed < 0 or passed > Gardens.count() or failed_garden < -1 or failed_garden >= Gardens.count():
		return fresh()
	if palette < 0 or palette >= Rules.unlocked_palettes(total).size():
		return fresh()
	var run: Dictionary = _run_or_start(data.get("run"), passed)
	return {
		"version": VERSION,
		"total_banked": total,
		"sweeps": int(data["sweeps"]),
		"palette": palette,
		"passed": passed,
		"failures": int(data["failures"]),
		"failed_garden": failed_garden,
		"settings": _settings_or_default(data.get("settings")),
		"run": run,
	}


static func _from_version_one(data: Dictionary) -> Dictionary:
	var base: Dictionary = fresh()
	for key in ["total_banked", "sweeps", "palette"]:
		if not Rules.is_whole(data.get(key)) or int(data[key]) < 0:
			return base
	var total: int = int(data["total_banked"])
	var palette: int = int(data["palette"])
	if palette < 0 or palette >= Rules.unlocked_palettes(total).size():
		palette = 0
	base["total_banked"] = total
	base["sweeps"] = int(data["sweeps"])
	base["palette"] = palette
	return base


static func _run_or_start(raw: Variant, passed: int) -> Dictionary:
	if not GardenRun.valid_run(raw):
		return GardenRun.start(mini(passed, Gardens.count() - 1))
	var run: Dictionary = raw
	if int(run["garden"]) > mini(passed, Gardens.count() - 1):
		return GardenRun.start(mini(passed, Gardens.count() - 1))
	var rebuilt: Dictionary = {
		"garden": int(run["garden"]),
		"target": int(run["target"]),
		"budget": int(run["budget"]),
		"placed": int(run["placed"]),
		"run_banked": int(run["run_banked"]),
		"status": String(run["status"]),
		"board": Rules.canonical(run["board"]),
	}
	var last: Variant = _last_or_null(run.get("last"), int(run["placed"]))
	if last != null:
		rebuilt["last"] = last
	return rebuilt


## An undo step is kept only when it is intact; a damaged one is dropped, not the attempt.
static func _last_or_null(raw: Variant, placed: int) -> Variant:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var data: Dictionary = raw
	if not Rules.valid_board(data.get("board")) or not Rules.is_whole(data.get("placed")):
		return null
	var before: int = int(data["placed"])
	if before < 0 or before >= placed:
		return null
	return {"board": Rules.canonical(data["board"]), "placed": before}


static func _settings_or_default(raw: Variant) -> Dictionary:
	var base: Dictionary = default_settings()
	if typeof(raw) != TYPE_DICTIONARY:
		return base
	var data: Dictionary = raw
	var pace: Variant = data.get("pace")
	var percent: Variant = data.get("text_percent")
	var motion: Variant = data.get("reduce_motion")
	var seen: Variant = data.get("help_seen")
	var strong: Variant = data.get("strong_contrast")
	if Rules.is_whole(pace) and int(pace) >= 0 and int(pace) <= 1:
		base["pace"] = int(pace)
	if Rules.is_whole(percent) and TEXT_PERCENTS.has(int(percent)):
		base["text_percent"] = int(percent)
	if typeof(motion) == TYPE_BOOL:
		base["reduce_motion"] = motion
	if typeof(seen) == TYPE_BOOL:
		base["help_seen"] = seen
	if typeof(strong) == TYPE_BOOL:
		base["strong_contrast"] = strong
	return base


static func load_saved() -> Dictionary:
	var path: String = FILE_PATH
	if not FileAccess.file_exists(path):
		if not FileAccess.file_exists(LEGACY_PATH):
			return fresh()
		path = LEGACY_PATH
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return fresh()
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return fresh()
	return validated(parser.data)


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


## Adds a result's banked points, stores the attempt, and moves on after a pass.
static func after_run(data: Dictionary, run: Dictionary, banked: int) -> void:
	data["total_banked"] = int(data["total_banked"]) + maxi(banked, 0)
	data["run"] = run
	var garden: int = int(run["garden"])
	if String(run["status"]) == GardenRun.PASSED:
		data["passed"] = maxi(int(data["passed"]), garden + 1)
		data["failures"] = 0
		data["failed_garden"] = -1
		if garden + 1 < Gardens.count():
			data["run"] = GardenRun.start(garden + 1)
	elif String(run["status"]) == GardenRun.FAILED:
		if int(data["failed_garden"]) == garden:
			data["failures"] = int(data["failures"]) + 1
		else:
			data["failed_garden"] = garden
			data["failures"] = 1


static func unlocked_count(data: Dictionary) -> int:
	return mini(int(data["passed"]) + 1, Gardens.count())


## Failures on the garden being played now; zero when the last failure was another garden.
static func failures_here(data: Dictionary) -> int:
	if int(data["failed_garden"]) != int(data["run"]["garden"]):
		return 0
	return int(data["failures"])
