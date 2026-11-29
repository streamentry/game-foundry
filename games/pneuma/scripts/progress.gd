extends RefCounted
## Saves unlocked Pneuma courses and the chosen pace to user://pneuma_v1.json.
## Every helper returns a new Dictionary; corrupt or wrong-typed data falls back to fresh().

const Courses = preload("res://scripts/courses.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://pneuma_v1.json"
const PACES: Array = ["normal", "slow"]


static func fresh() -> Dictionary:
	return {"version": VERSION, "unlocked": 1, "level": 0, "pace": "normal"}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= float(low) and v <= float(high)


static func validated(raw: Variant) -> Dictionary:
	var fallback: Dictionary = fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return fallback
	var data: Dictionary = raw
	if not _whole(data.get("version"), VERSION, VERSION):
		return fallback
	if not _whole(data.get("unlocked"), 1, Courses.COUNT):
		return fallback
	if not _whole(data.get("level"), 0, Courses.COUNT - 1):
		return fallback
	if typeof(data.get("pace")) != TYPE_STRING or not PACES.has(data["pace"]):
		return fallback
	var level: int = int(data["level"])
	var unlocked: int = int(data["unlocked"])
	if level >= unlocked:
		return fallback
	return {"version": VERSION, "unlocked": unlocked, "level": level, "pace": String(data["pace"])}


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
	file.store_string(JSON.stringify(validated(data)))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func set_level(data: Dictionary, index: int) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	if index >= 0 and index < int(out["unlocked"]):
		out["level"] = index
	return out


static func set_pace(data: Dictionary, pace: String) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	if PACES.has(pace):
		out["pace"] = pace
	return out


## Clearing a course opens the one after it, never beyond the last course.
static func record_clear(data: Dictionary, level: int) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["unlocked"] = maxi(int(out["unlocked"]), mini(Courses.COUNT, level + 2))
	return out
