extends RefCounted
## Local, offline save: versioned JSON, atomic temp-and-rename write, strict validation.
## Corrupt or tampered data never crashes: a bad game becomes a fresh game, a bad best becomes 0.
const Rules = preload("res://scripts/rules.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://orbit-decay_v1.json"
const MAX_BEST: int = 1000000000


static func fresh(seed_value: int = -1) -> Dictionary:
	var seed_used: int = seed_value if seed_value >= 0 else randi() & Rules.SEED_MASK
	return {"version": VERSION, "best": 0, "reduce_motion": false, "game": Rules.new_game(seed_used)}


static func validated(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh()
	var d: Dictionary = raw
	if not Rules._whole(d.get("version"), VERSION, VERSION):
		return fresh()
	var best: int = 0
	if Rules._whole(d.get("best"), 0, MAX_BEST):
		best = int(d["best"])
	var motion: bool = typeof(d.get("reduce_motion")) == TYPE_BOOL and bool(d["reduce_motion"])
	var game: Dictionary = Rules.from_json(d.get("game"))
	if game.is_empty():
		game = Rules.new_game(randi() & Rules.SEED_MASK)
	return {"version": VERSION, "best": best, "reduce_motion": motion, "game": game}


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
