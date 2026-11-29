extends RefCounted
## Saves the furthest unlocked room index and the room being viewed.
## Corrupt or wrongly typed files fall back to a fresh start.

const RoomData = preload("res://scripts/room_data.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://gateless_gate_v1.json"


static func fresh() -> Dictionary:
	return {"version": VERSION, "unlocked": 0, "room": 0, "finished": false}


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) not in [TYPE_FLOAT, TYPE_INT]:
		return false
	var v: float = float(value)
	return is_finite(v) and floorf(v) == v and v >= low and v <= high


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var data: Dictionary = raw
	var last: int = RoomData.count() - 1
	if not _whole(data.get("version"), VERSION, VERSION):
		return fresh()
	if not _whole(data.get("unlocked"), 0, last) or not _whole(data.get("room"), 0, last):
		return fresh()
	if typeof(data.get("finished")) != TYPE_BOOL:
		return fresh()
	var unlocked: int = int(data["unlocked"])
	var room: int = int(data["room"])
	if room > unlocked:
		return fresh()
	return {
		"version": VERSION,
		"unlocked": unlocked,
		"room": room,
		"finished": bool(data["finished"]),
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


static func record_solved(data: Dictionary, index: int) -> void:
	var last: int = RoomData.count() - 1
	data["unlocked"] = maxi(int(data["unlocked"]), mini(index + 1, last))
	if index >= last:
		data["finished"] = true


static func set_room(data: Dictionary, index: int) -> void:
	data["room"] = clampi(index, 0, int(data["unlocked"]))
