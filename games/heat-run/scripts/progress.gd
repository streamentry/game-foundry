extends RefCounted
## Local, offline, versioned save for Heat Run. Any invalid file falls back to
## a fresh run with best 0 and the default settings. Writes are atomic.
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://heat-run_v1.json"
## Copy of a save that could not be read, kept so nothing is lost silently.
const UNREADABLE_PATH: String = "user://heat-run_v1.unreadable.json"
const MAX_BEST: int = 1000000000
## First-run coach steps 0..2 still teach; COACH_DONE means the coach is finished.
const COACH_DONE: int = 3


static func fresh(seed_value: int) -> Dictionary:
	return {"version": VERSION, "best": 0, "best_tier": 0, "reduce_motion": false, "text_scale": 1.0,
		"coach_step": 0, "game": Rules.new_game(seed_value, {})}


## Returns the parsed save, or {} when the raw value is not a valid save.
## Keys it does not know, such as "recovered", are dropped.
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
	var coach: int = _coach_step_of(data, game)
	if coach < 0:
		return {}
	var tier: int = _best_tier_of(data, game)
	if tier < 0:
		return {}
	return {"version": VERSION, "best": int(data["best"]), "best_tier": tier,
		"reduce_motion": bool(data["reduce_motion"]), "text_scale": _text_scale_of(data),
		"coach_step": coach, "game": game}


## Highest crime tier ever reached in a run. Saves from before the key default to
## the board's current highest tier. Returns -1 for an invalid value.
static func _best_tier_of(data: Dictionary, game: Dictionary) -> int:
	if not data.has("best_tier"):
		return Rules.max_tier(game["cells"])
	if not Rules.whole_in(data["best_tier"], 0, Rules.MAX_TIER):
		return -1
	return int(data["best_tier"])


## Saves from before the first-run coach have no key: a run that already has
## moves is past the coach, an empty run starts it. Returns -1 for an invalid value.
static func _coach_step_of(data: Dictionary, game: Dictionary) -> int:
	if not data.has("coach_step"):
		return COACH_DONE if int(game["moves"]) > 0 else 0
	if not Rules.whole_in(data["coach_step"], 0, COACH_DONE):
		return -1
	return int(data["coach_step"])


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


## A missing file is a first run. A file that exists but cannot be read, parsed
## or validated is copied aside and a fresh run is returned with "recovered" set.
static func load_saved(seed_value: int) -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh(seed_value)
	var file: FileAccess = FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return _recovered(seed_value)
	var text: String = file.get_as_text()
	file.close()
	var parser: JSON = JSON.new()
	var parsed: Dictionary = {}
	if parser.parse(text) == OK:
		parsed = parse(parser.data)
	if parsed.is_empty():
		_keep_unreadable_copy(text)
		return _recovered(seed_value)
	return parsed


static func _recovered(seed_value: int) -> Dictionary:
	var run: Dictionary = fresh(seed_value)
	run["recovered"] = true
	return run


static func _keep_unreadable_copy(text: String) -> void:
	var file: FileAccess = FileAccess.open(UNREADABLE_PATH, FileAccess.WRITE)
	if file == null:
		return
	file.store_string(text)
	file.close()


## Writes to a temp file, then renames over the save. Refuses invalid data.
static func save(data: Dictionary) -> bool:
	if parse(data).is_empty():
		return false
	var out: Dictionary = data.duplicate(true)
	out.erase("recovered")
	var temp: String = FILE_PATH + ".tmp"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(out))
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
	for path in [FILE_PATH, FILE_PATH + ".tmp", UNREADABLE_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))
