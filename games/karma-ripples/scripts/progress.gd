extends RefCounted
## Saves the pace setting, last scene and which scenes were untangled.
## Corrupt or wrong-typed data falls back to fresh() (pattern from one-path).

const Scenes = preload("res://scripts/karma_scenarios.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://karma_ripples_v1.json"
const PACES: Array = ["slow", "normal"]


static func fresh() -> Dictionary:
	return {"version": VERSION, "pace": "normal", "last": 0, "solved": _none()}


static func _none() -> Array:
	var flags: Array = []
	for i in range(Scenes.COUNT):
		flags.append(false)
	return flags


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func validated(raw: Variant) -> Dictionary:
	var fallback: Dictionary = fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return fallback
	var data: Dictionary = raw
	if not _whole(data.get("version"), VERSION, VERSION):
		return fallback
	if typeof(data.get("pace")) != TYPE_STRING or PACES.find(data["pace"]) == -1:
		return fallback
	if not _whole(data.get("last"), 0, Scenes.COUNT - 1):
		return fallback
	if typeof(data.get("solved")) != TYPE_ARRAY or data["solved"].size() != Scenes.COUNT:
		return fallback
	var solved: Array = []
	for flag in data["solved"]:
		if typeof(flag) != TYPE_BOOL:
			return fallback
		solved.append(flag)
	return {"version": VERSION, "pace": data["pace"], "last": int(data["last"]), "solved": solved}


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
