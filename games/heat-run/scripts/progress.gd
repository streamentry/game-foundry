extends RefCounted
## Local, offline, versioned save for Heat Run. Any invalid file falls back to
## a fresh run with best 0 and the default settings. Writes are atomic.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://heat-run_v1.json"
const MAX_BEST: int = 1000000000


static func fresh(seed_value: int) -> Dictionary:
	return {"version": VERSION, "best": 0, "reduce_motion": false, "text_scale": 1.0,
		"game": Rules.new_game(seed_value, {})}


## Returns the parsed save, or {} when the raw value is not a valid save.
static func parse(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var data: Dictionary = raw
	if not Rules.whole_in(data.get("version", null), VERSION, VERSION):
		return {}
	if not Rules.whole_in(data.get("best", null), 0, MAX_BEST):
		return {}
	if typeof(data.get("reduce_motion", null)) != TYPE_BOOL:
		return {}
	var game: Dictionary = Rules.normalize(data.get("game", null))
	if game.is_empty() or int(game["score"]) > int(data["best"]):
		return {}
	return {"version": VERSION, "best": int(data["best"]),
		"reduce_motion": bool(data["reduce_motion"]), "text_scale": _text_scale_of(data), "game": game}


## Saves from before the text size setting have no key: they get 100%.
## An unknown value is reset to 100% rather than discarding the run.
static func _text_scale_of(data: Dictionary) -> float:
	var raw: Variant = data.get("text_scale", null)
	if typeof(raw) != TYPE_FLOAT and typeof(raw) != TYPE_INT:
		return 1.0
	var value: float = float(raw)
	return value if Catalog.valid_scale(value) else 1.0


static func validated(raw: Variant, seed_value: int) -> Dictionary:
	var parsed: Dictionary = parse(raw)
	return parsed if not parsed.is_empty() else fresh(seed_value)


static func load_saved(seed_value: int) -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh(seed_value)
	var file: FileAccess = FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return fresh(seed_value)
	var parser: JSON = JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return fresh(seed_value)
	return validated(parser.data, seed_value)


## Writes to a temp file, then renames over the save. Refuses invalid data.
static func save(data: Dictionary) -> bool:
	if parse(data).is_empty():
		return false
	var temp: String = FILE_PATH + ".tmp"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.close()
	var from_path: String = ProjectSettings.globalize_path(temp)
	var to_path: String = ProjectSettings.globalize_path(FILE_PATH)
	if DirAccess.rename_absolute(from_path, to_path) == OK:
		return true
	if FileAccess.file_exists(FILE_PATH):
		DirAccess.remove_absolute(to_path)
		return DirAccess.rename_absolute(from_path, to_path) == OK
	return false


static func delete_saved() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE_PATH + suffix))
