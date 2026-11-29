extends RefCounted
## Display settings (reduce motion and text size), stored beside the save.
## Missing or invalid fields fall back to safe defaults: motion on, 100% text.

const FILE_PATH: String = "user://stomplands_settings.json"
const SCALES: Array = [1.0, 1.25, 1.5]


static func defaults() -> Dictionary:
	return {"reduced_motion": false, "text_scale": 1.0}


static func validated(raw: Variant) -> Dictionary:
	var out: Dictionary = defaults()
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	var motion_raw: Variant = data.get("reduced_motion", false)
	out["reduced_motion"] = typeof(motion_raw) == TYPE_BOOL and bool(motion_raw)
	var scale_raw: Variant = data.get("text_scale", 1.0)
	if typeof(scale_raw) in [TYPE_INT, TYPE_FLOAT] and SCALES.has(float(scale_raw)):
		out["text_scale"] = float(scale_raw)
	return out


static func load_settings() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return defaults()
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return defaults()
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return defaults()
	return validated(parser.data)


static func save_settings(settings: Dictionary) -> bool:
	var file := FileAccess.open(FILE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(validated(settings)))
	file.close()
	return true
