extends RefCounted
## Save and load for Stillness Detective. Only the case itself is saved:
## the seed, pace, found clues and whether the question is solved. Holds in
## progress restart from zero after launch.

const Rules = preload("res://scripts/case_rules.gd")
const Content = preload("res://scripts/case_content.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://stillness_detective_v1.json"
const MAX_SEED: int = 2147483647


static func fresh() -> Dictionary:
	return {"version": VERSION, "seed": 1, "pace": "standard", "revealed": [], "solved": false}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= low and v <= high


## Returns the list of clue ids if every entry is a known, unique string; else null.
static func _clean_ids(value: Variant) -> Variant:
	if typeof(value) != TYPE_ARRAY:
		return null
	var clean: Array = []
	for id in value:
		if typeof(id) != TYPE_STRING or not Content.CLUE_IDS.has(id) or clean.has(id):
			return null
		clean.append(id)
	return clean


static func validated(raw: Variant) -> Dictionary:
	var fallback: Dictionary = fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return fallback
	var data: Dictionary = raw
	if not _whole(data.get("version"), VERSION, VERSION):
		return fallback
	if not _whole(data.get("seed"), 0, MAX_SEED):
		return fallback
	if typeof(data.get("pace")) != TYPE_STRING or Rules.normalize_pace(String(data["pace"])) == "":
		return fallback
	if typeof(data.get("solved")) != TYPE_BOOL:
		return fallback
	var clean: Variant = _clean_ids(data.get("revealed"))
	if clean == null:
		return fallback
	var found: Array = clean
	if data["solved"] and found.size() != Content.CLUE_IDS.size():
		return fallback
	return {
		"version": VERSION,
		"seed": int(data["seed"]),
		"pace": Rules.normalize_pace(String(data["pace"])),
		"revealed": found,
		"solved": bool(data["solved"]),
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
	var temporary: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func from_case(state: Dictionary) -> Dictionary:
	return {
		"version": VERSION,
		"seed": int(state["seed"]),
		"pace": String(state["pace"]),
		"revealed": (state["revealed"] as Array).duplicate(),
		"solved": bool(state["solved"]),
	}


static func to_case(data: Dictionary) -> Dictionary:
	return Rules.restore_case(int(data["seed"]), String(data["pace"]),
		data["revealed"], bool(data["solved"]))
