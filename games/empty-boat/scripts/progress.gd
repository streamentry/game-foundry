extends RefCounted
## Saves settings, progress and the in-progress run to user:// JSON.
## Each field falls back to its default when missing or wrong-typed. Version 1 saves migrate.

const Stretches = preload("res://scripts/stretches.gd")
const Rules = preload("res://scripts/river_rules.gd")
const VERSION: int = 2
const FILE_PATH: String = "user://empty-boat_v2.json"
const OLD_PATH: String = "user://empty-boat_v1.json"
const TEXT_PERCENTS: Array = [100, 125, 150]
const MAX_COUNT: int = 1000000


static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"pace": "normal",
		"stretch": 0,
		"unlocked": 1,
		"cleared": [],
		"losses": {},
		"best_peak": {},
		"runs": 0,
		"wins": 0,
		"text_percent": 100,
		"reduce_motion": false,
		"onboarded": false,
		"run": null,
	}


## Returns a clean dictionary. Anything missing or wrong-typed takes its default.
static func validated(raw: Variant) -> Dictionary:
	var base: Dictionary = fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return base
	var data: Dictionary = raw
	if Rules.PACES.has(data.get("pace")):
		base["pace"] = String(data["pace"])
	if _whole(data.get("stretch"), 0, Stretches.COUNT - 1):
		base["stretch"] = int(data["stretch"])
	base["cleared"] = _cleared(data.get("cleared"))
	base["losses"] = _losses(data.get("losses"))
	base["best_peak"] = _best_peak(data.get("best_peak"))
	var unlocked: int = 1
	if _whole(data.get("unlocked"), 1, Stretches.COUNT):
		unlocked = int(data["unlocked"])
	for index in base["cleared"]:
		unlocked = maxi(unlocked, int(index) + 2)
	base["unlocked"] = mini(unlocked, Stretches.COUNT)
	if _whole(data.get("runs"), 0, MAX_COUNT):
		base["runs"] = int(data["runs"])
	if _whole(data.get("wins"), 0, MAX_COUNT):
		base["wins"] = int(data["wins"])
	if _whole(data.get("text_percent"), 100, 150) and TEXT_PERCENTS.has(int(data["text_percent"])):
		base["text_percent"] = int(data["text_percent"])
	if typeof(data.get("reduce_motion")) == TYPE_BOOL:
		base["reduce_motion"] = data["reduce_motion"]
	if typeof(data.get("onboarded")) == TYPE_BOOL:
		base["onboarded"] = data["onboarded"]
	if typeof(data.get("run")) == TYPE_DICTIONARY:
		base["run"] = (data["run"] as Dictionary).duplicate(true)
	return base


static func load_saved() -> Dictionary:
	if FileAccess.file_exists(FILE_PATH):
		return _read(FILE_PATH)
	if FileAccess.file_exists(OLD_PATH):
		return _read(OLD_PATH)
	return fresh()


static func save(data: Dictionary) -> bool:
	var temporary: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(validated(data), "", false, true))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func _read(path: String) -> Dictionary:
	var file := FileAccess.open(path, FileAccess.READ)
	if file == null:
		return fresh()
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return fresh()
	return validated(parser.data)


static func _cleared(value: Variant) -> Array:
	var out: Array = []
	if typeof(value) != TYPE_ARRAY:
		return out
	for item in value:
		if _whole(item, 0, Stretches.COUNT - 1) and not out.has(int(item)):
			out.append(int(item))
	out.sort()
	return out


static func _losses(value: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(value) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = value
	for key in data.keys():
		if typeof(key) != TYPE_STRING or not str(int(key)) == key:
			continue
		if _whole(key.to_int(), 0, Stretches.COUNT - 1) and _whole(data[key], 0, MAX_COUNT):
			out[key] = int(data[key])
	return out


## Lowest peak Fluster (0..100) reached on each cleared stretch.
static func _best_peak(value: Variant) -> Dictionary:
	var out: Dictionary = {}
	if typeof(value) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = value
	for key in data.keys():
		if typeof(key) != TYPE_STRING or not str(int(key)) == key:
			continue
		if _whole(key.to_int(), 0, Stretches.COUNT - 1) and _whole(data[key], 0, 100):
			out[key] = int(data[key])
	return out


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= float(low) and v <= float(high)
