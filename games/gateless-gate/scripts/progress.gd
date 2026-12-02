extends RefCounted
## Saves progress, settings and the in-progress room. Corrupt, wrongly typed or
## unknown-version data falls back to defaults, field by field where it can.
## Version 1 saves (progress only) are migrated.

const RoomData = preload("res://scripts/room_data.gd")
const RunLog = preload("res://scripts/run_log.gd")
const VERSION: int = 2
const FILE_PATH: String = "user://gateless_gate_v2.json"
const LEGACY_PATH: String = "user://gateless_gate_v1.json"
const TEXT_SIZES: Array = [100, 125, 150]
const MILESTONES: Array = [8, 16, 24]


static func fresh() -> Dictionary:
	return {
		"version": VERSION,
		"unlocked": 0,
		"room": 0,
		"finished": false,
		"intro_seen": false,
		"settings": default_settings(),
		"run": {"room": 0, "log": []},
	}


static func default_settings() -> Dictionary:
	return {"gentle": false, "text": 100, "reduce_motion": false}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var data: Dictionary = raw
	var version: Variant = data.get("version")
	if _whole(version, 1, 1):
		return _migrate_v1(data)
	if not _whole(version, VERSION, VERSION):
		return fresh()
	var out: Dictionary = fresh()
	var progress: Dictionary = _progress_part(data)
	if progress.is_empty():
		return fresh()
	out["unlocked"] = progress["unlocked"]
	out["room"] = progress["room"]
	out["finished"] = progress["finished"]
	out["intro_seen"] = typeof(data.get("intro_seen")) == TYPE_BOOL and bool(data["intro_seen"])
	out["settings"] = _settings_part(data.get("settings"))
	out["run"] = _run_part(data.get("run"), int(out["room"]))
	return out


static func _migrate_v1(data: Dictionary) -> Dictionary:
	var out: Dictionary = fresh()
	var progress: Dictionary = _progress_part(data)
	if progress.is_empty():
		return fresh()
	out["unlocked"] = progress["unlocked"]
	out["room"] = progress["room"]
	out["finished"] = progress["finished"]
	return out


static func _progress_part(data: Dictionary) -> Dictionary:
	var last: int = RoomData.count() - 1
	if not _whole(data.get("unlocked"), 0, last) or not _whole(data.get("room"), 0, last):
		return {}
	if typeof(data.get("finished")) != TYPE_BOOL:
		return {}
	var unlocked: int = int(data["unlocked"])
	var room: int = int(data["room"])
	if room > unlocked:
		return {}
	return {"unlocked": unlocked, "room": room, "finished": bool(data["finished"])}


static func _settings_part(raw: Variant) -> Dictionary:
	var out: Dictionary = default_settings()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	if typeof(data.get("gentle")) == TYPE_BOOL:
		out["gentle"] = bool(data["gentle"])
	if _whole(data.get("text"), 100, 150) and TEXT_SIZES.has(int(data["text"])):
		out["text"] = int(data["text"])
	if typeof(data.get("reduce_motion")) == TYPE_BOOL:
		out["reduce_motion"] = bool(data["reduce_motion"])
	return out


static func _run_part(raw: Variant, room: int) -> Dictionary:
	var empty: Dictionary = {"room": room, "log": []}
	if typeof(raw) != TYPE_DICTIONARY:
		return empty
	var data: Dictionary = raw
	if not _whole(data.get("room"), 0, RoomData.count() - 1) or int(data["room"]) != room:
		return empty
	if typeof(data.get("log")) != TYPE_ARRAY:
		return empty
	var log: Array = data["log"]
	if log.size() > RunLog.MAX_ENTRIES:
		return empty
	for entry in log:
		if not RunLog.valid_entry(entry):
			return empty
	return {"room": room, "log": log.duplicate(true)}


static func load_saved() -> Dictionary:
	for path in [FILE_PATH, LEGACY_PATH]:
		if FileAccess.file_exists(path):
			var file := FileAccess.open(path, FileAccess.READ)
			if file == null:
				continue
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


static func record_solved(data: Dictionary, index: int) -> void:
	var last: int = RoomData.count() - 1
	data["unlocked"] = maxi(int(data["unlocked"]), mini(index + 1, last))
	if index >= last:
		data["finished"] = true


static func set_room(data: Dictionary, index: int) -> void:
	data["room"] = clampi(index, 0, int(data["unlocked"]))


static func text_scale(data: Dictionary) -> float:
	return float(int(data["settings"]["text"])) / 100.0


## Rooms are passed in order, so the count is the unlock index, plus the last
## room when the gate is finished.
static func passed_count(data: Dictionary) -> int:
	var passed: int = int(data["unlocked"]) + (1 if bool(data["finished"]) else 0)
	return clampi(passed, 0, RoomData.count())


static func is_passed(data: Dictionary, index: int) -> bool:
	return index < passed_count(data)


## The largest milestone reached by a change from before to after rooms passed,
## or 0 when no milestone was crossed.
static func milestone(before: int, after: int) -> int:
	var reached: int = 0
	for value in MILESTONES:
		var mark: int = int(value)
		if before < mark and mark <= after:
			reached = maxi(reached, mark)
	return reached
