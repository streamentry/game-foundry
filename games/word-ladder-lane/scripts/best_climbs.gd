extends RefCounted
const SafeFile = preload("res://scripts/safe_file.gd")
## The fewest steps climbed for each journey ladder, kept on this device. A damaged or
## tampered file loses only the entries that cannot be read.

const PATH := "user://best_climbs.json"
const COUNT := 200
const MAX_STEPS := 12

static var _best: Dictionary = {}
static var _loaded := false


## True when `steps` is a new or better climb for ladder `index` (zero-based).
static func record(index: int, steps: int) -> bool:
	_load()
	if index < 0 or index >= COUNT or steps < 1 or steps > MAX_STEPS:
		return false
	var before := steps_for(index)
	if before > 0 and before <= steps:
		return false
	_best[index] = steps
	_save()
	return true


## The fewest steps climbed on ladder `index`, or 0 when none.
static func steps_for(index: int) -> int:
	_load()
	return int(_best.get(index, 0))


static func clear_all() -> void:
	_best = {}
	_loaded = true
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## Forgets the copy in memory; the next call reads the file again.
static func reload() -> void:
	_loaded = false


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_best = {}
	if not FileAccess.file_exists(PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
		return
	var raw: Variant = json.data
	if typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("best")) != TYPE_DICTIONARY:
		return
	for key in raw["best"]:
		var index := _index_of(key)
		var steps := _steps_of(raw["best"][key])
		if index >= 0 and steps > 0:
			_best[index] = steps


static func _save() -> void:
	var out := {}
	for index in _best:
		out[str(index)] = _best[index]
	if not SafeFile.write_text(PATH, JSON.stringify({"best": out})):
		push_warning("Best climbs could not be saved.")


## A key is a ladder index only when it is written as a plain whole number 0..COUNT-1.
static func _index_of(key: Variant) -> int:
	var text := str(key)
	if not text.is_valid_int() or str(text.to_int()) != text:
		return -1
	var index := text.to_int()
	return index if index >= 0 and index < COUNT else -1


## A value is a step count only when it is a whole number 1..MAX_STEPS.
static func _steps_of(value: Variant) -> int:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return 0
	var number := float(value)
	if number != floor(number) or number < 1.0 or number > MAX_STEPS:
		return 0
	return int(number)
