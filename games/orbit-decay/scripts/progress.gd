extends RefCounted
## Local, offline save: versioned JSON, atomic temp-and-rename write, strict validation.
## Corrupt or tampered data never crashes: a bad game becomes a fresh game, a bad best becomes 0.
const Rules = preload("res://scripts/rules.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://orbit-decay_v1.json"
const MAX_BEST: int = 1000000000
## Text size choices (100%, 125%, 150%). Anything else loads as 100%.
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]


static func fresh(seed_value: int = -1) -> Dictionary:
	var seed_used: int = seed_value if seed_value >= 0 else randi() & Rules.SEED_MASK
	return {"version": VERSION, "best": 0, "reduce_motion": false, "high_contrast": false, "text_scale": 1.0,
		"game": Rules.new_game(seed_used)}


## Returns the text scale if it is one of TEXT_SCALES, else 1.0 (old saves have no key).
static func valid_text_scale(value: Variant) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return 1.0
	for choice in TEXT_SCALES:
		if is_equal_approx(float(value), float(choice)):
			return float(choice)
	return 1.0


static func validated(raw: Variant) -> Dictionary:
	var result: Dictionary = _validated_with_flag(raw)
	result.erase("recovered")
	return result


## Same as validated(), plus "recovered": true when the save was unusable and a new game had to be made.
## A bad best or setting alone is repaired quietly and does not count as recovered.
static func _validated_with_flag(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return _flagged(fresh(), true)
	var d: Dictionary = raw
	if not Rules._whole(d.get("version"), VERSION, VERSION):
		return _flagged(fresh(), true)
	var best: int = 0
	if Rules._whole(d.get("best"), 0, MAX_BEST):
		best = int(d["best"])
	var motion: bool = typeof(d.get("reduce_motion")) == TYPE_BOOL and bool(d["reduce_motion"])
	## Old saves have no high_contrast key: they load with it off and are not counted as recovered.
	var contrast: bool = typeof(d.get("high_contrast")) == TYPE_BOOL and bool(d["high_contrast"])
	var game: Dictionary = Rules.from_json(d.get("game"))
	var recovered: bool = game.is_empty()
	if recovered:
		game = Rules.new_game(randi() & Rules.SEED_MASK)
	var scale: float = valid_text_scale(d.get("text_scale"))
	return {"version": VERSION, "best": best, "reduce_motion": motion, "high_contrast": contrast,
		"text_scale": scale, "game": game, "recovered": recovered}


static func load_saved() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return _flagged(fresh(), false)
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return _flagged(fresh(), true)
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return _flagged(fresh(), true)
	return _validated_with_flag(parser.data)


static func _flagged(data: Dictionary, recovered: bool) -> Dictionary:
	var out: Dictionary = data.duplicate()
	out["recovered"] = recovered
	return out


static func save(data: Dictionary) -> bool:
	var temp: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(FILE_PATH)) == OK


static func remove_files() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(FILE_PATH + suffix))
