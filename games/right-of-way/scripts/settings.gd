extends RefCounted
## Display preferences kept next to the save: reduced motion and text size.
## Strict on load: a missing, odd or unsupported value falls back to the default
## (motion on, 100% text). The file keeps the original "reduced_motion" key.

const FILE_PATH: String = "user://settings.json"
## The three text sizes the Text size control offers.
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]


## Returns {reduce_motion: bool, text_scale: float}.
static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return validated(null)
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return validated(null)
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return validated(null)
	return validated(parser.data)


## Pure validation of already-parsed data, so tests can cover every bad case.
static func validated(raw: Variant) -> Dictionary:
	var out: Dictionary = {"reduce_motion": false, "text_scale": 1.0}
	if typeof(raw) != TYPE_DICTIONARY:
		return out
	var data: Dictionary = raw
	out["reduce_motion"] = typeof(data.get("reduced_motion")) == TYPE_BOOL and bool(data["reduced_motion"])
	out["text_scale"] = valid_scale(data.get("text_scale"))
	return out


## Only the offered sizes survive; anything else (missing, text, odd numbers) is 100%.
static func valid_scale(raw: Variant) -> float:
	if typeof(raw) not in [TYPE_INT, TYPE_FLOAT]:
		return 1.0
	for option in TEXT_SCALES:
		if is_equal_approx(float(raw), float(option)):
			return float(option)
	return 1.0


static func save(reduce_motion: bool, text_scale: float) -> bool:
	var file := FileAccess.open(FILE_PATH, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"reduced_motion": reduce_motion, "text_scale": valid_scale(text_scale)}))
	file.close()
	return true
