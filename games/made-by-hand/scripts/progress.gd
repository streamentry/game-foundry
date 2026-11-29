extends RefCounted
## Local, offline, versioned save in one JSON file. Writes go to a temp file that
## is renamed over the save, so a crash never leaves a half-written file. Loads
## are validated strictly: a tampered game becomes a fresh game, never a crash.
const Rules = preload("res://scripts/rules.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://made-by-hand_v1.json"
const TELLS: Array = ["subtle", "clear", "labeled"]
## Text size choices in percent. Index 0 (100) is the default.
const TEXT_PERCENTS: Array = [100, 125, 150]


## A random non-zero seed for a new run.
static func new_seed() -> int:
	return (randi() & 0x7FFFFFFF) | 1


static func fresh_data(seed: int) -> Dictionary:
	return {
		"version": VERSION,
		"game": Rules.new_game(seed),
		"best": 0,
		"tell": "subtle",
		"reduce_motion": false,
		"text_percent": 100,
	}


## Pure validation of parsed JSON. Each field is checked on its own: a bad game
## is replaced by a fresh one, a bad best, tell or motion flag by its default.
## A file with a different version is discarded entirely.
static func validated(raw: Variant, seed: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh_data(seed)
	var data: Dictionary = Rules.normalize(raw)
	if not data.has("version") or typeof(data["version"]) != TYPE_INT or int(data["version"]) != VERSION:
		return fresh_data(seed)
	var result: Dictionary = fresh_data(seed)
	if Rules.valid_state(data.get("game", null), true):
		result["game"] = data["game"]
	var best: Variant = data.get("best", null)
	if typeof(best) == TYPE_INT and int(best) >= 0:
		result["best"] = best
	var tell: Variant = data.get("tell", null)
	if typeof(tell) == TYPE_STRING and TELLS.has(tell):
		result["tell"] = tell
	var reduce: Variant = data.get("reduce_motion", null)
	if typeof(reduce) == TYPE_BOOL:
		result["reduce_motion"] = reduce
	# Saves from before the Text size setting have no key and keep 100%.
	var percent: Variant = data.get("text_percent", null)
	if typeof(percent) == TYPE_INT and TEXT_PERCENTS.has(int(percent)):
		result["text_percent"] = int(percent)
	return result


static func load_saved(seed: int) -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh_data(seed)
	var file: FileAccess = FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return fresh_data(seed)
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	if parser.parse(text) != OK:
		return fresh_data(seed)
	return validated(parser.data, seed)


static func save(data: Dictionary) -> bool:
	var temp: String = FILE_PATH + ".tmp"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	var source: String = ProjectSettings.globalize_path(temp)
	var target: String = ProjectSettings.globalize_path(FILE_PATH)
	if DirAccess.rename_absolute(source, target) == OK:
		return true
	# Some platforms refuse to rename over an existing file: remove and retry once.
	DirAccess.remove_absolute(target)
	return DirAccess.rename_absolute(source, target) == OK
