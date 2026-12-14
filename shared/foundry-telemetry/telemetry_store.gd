extends RefCounted
## Local state for telemetry: consent flag, random install id and the unsent queue, as one small
## JSON file in user://. Writes go to a temp file first so an app kill never leaves half a file.
## Nothing here is sent anywhere by itself.

var path := "user://foundry_telemetry.json"


func _init(file_path: String = "user://foundry_telemetry.json") -> void:
	path = file_path


func load_state() -> Dictionary:
	if not FileAccess.file_exists(path):
		return {}
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(path))
	return parsed if parsed is Dictionary else {}


func save_state(state: Dictionary) -> void:
	var tmp := path + ".tmp"
	var f := FileAccess.open(tmp, FileAccess.WRITE)
	if f == null:
		return # best effort: telemetry must never break the game
	f.store_string(JSON.stringify(state))
	f.close()
	DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp), ProjectSettings.globalize_path(path))


## Deletes everything telemetry has stored on this device.
func wipe() -> void:
	for p in [path, path + ".tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
