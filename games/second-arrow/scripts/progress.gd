extends RefCounted
## Local progress for The Second Arrow: chosen pace and run counts only.
## Corrupt or wrong-typed saved data falls back to fresh().

const VERSION: int = 1
const FILE_PATH: String = "user://second_arrow_v1.json"
const PACE_SLOW: String = "slow"
const PACE_NORMAL: String = "normal"


static func fresh() -> Dictionary:
	return {"version": VERSION, "pace": PACE_NORMAL, "runs": 0, "wins": 0}


static func _whole(value: Variant, low: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var number: float = float(value)
	return is_finite(number) and floorf(number) == number and number >= low


static func validated(raw: Variant) -> Dictionary:
	var fallback: Dictionary = fresh()
	if typeof(raw) != TYPE_DICTIONARY:
		return fallback
	var data: Dictionary = raw
	if not _whole(data.get("version"), VERSION) or int(data["version"]) != VERSION:
		return fallback
	if typeof(data.get("pace")) != TYPE_STRING or data["pace"] not in [PACE_SLOW, PACE_NORMAL]:
		return fallback
	if not _whole(data.get("runs"), 0) or not _whole(data.get("wins"), 0):
		return fallback
	var runs: int = int(data["runs"])
	var wins: int = int(data["wins"])
	if wins > runs:
		return fallback
	return {"version": VERSION, "pace": data["pace"], "runs": runs, "wins": wins}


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
	var checked: Dictionary = validated(data)
	var temporary: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(checked))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func with_pace(data: Dictionary, pace: String) -> Dictionary:
	var updated: Dictionary = validated(data)
	updated["pace"] = pace if pace in [PACE_SLOW, PACE_NORMAL] else PACE_NORMAL
	return updated


static func with_result(data: Dictionary, won: bool) -> Dictionary:
	var updated: Dictionary = validated(data)
	updated["runs"] = int(updated["runs"]) + 1
	if won:
		updated["wins"] = int(updated["wins"]) + 1
	return updated
