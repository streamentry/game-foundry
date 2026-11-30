extends RefCounted
## Local, offline, versioned progress. Any invalid file resets to a fresh save.
const Rules = preload("res://scripts/rules.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://monsoon-arcology_v1.json"
const MAX_BEST_SCORE: int = 1000000000
## Text size choices for the "Text size" control. Saves without the key use 1.0.
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]


## A fresh save: new run from `seed_value`, zero bests, motion as the device default.
static func fresh(seed_value: int) -> Dictionary:
	return {
		"version": VERSION,
		"best_score": 0,
		"best_tier": 0,
		"reduce_motion": false,
		"text_scale": 1.0,
		"game": Rules.new_game(seed_value),
	}


## Strict validation of untrusted data. Anything malformed yields fresh(seed_value).
static func validated(raw: Variant, seed_value: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh(seed_value)
	var d: Dictionary = raw
	if not _whole(d.get("version"), VERSION, VERSION):
		return fresh(seed_value)
	if not _whole(d.get("best_score"), 0, MAX_BEST_SCORE) or not _whole(d.get("best_tier"), 0, Rules.MAX_TIER):
		return fresh(seed_value)
	if typeof(d.get("reduce_motion")) != TYPE_BOOL:
		return fresh(seed_value)
	var game: Dictionary = Rules.canonical(d.get("game"))
	if game.is_empty():
		return fresh(seed_value)
	return {
		"version": VERSION,
		"best_score": int(d["best_score"]),
		"best_tier": int(d["best_tier"]),
		"reduce_motion": bool(d["reduce_motion"]),
		"text_scale": _text_scale_or_default(d.get("text_scale")),
		"game": game,
	}


## Missing or unknown text sizes fall back to 100 percent without discarding the save.
static func _text_scale_or_default(value: Variant) -> float:
	if typeof(value) != TYPE_FLOAT and typeof(value) != TYPE_INT:
		return 1.0
	return nearest_text_scale(float(value)) if TEXT_SCALES.has(float(value)) else 1.0


## The closest allowed text size to `value`.
static func nearest_text_scale(value: float) -> float:
	var best: float = 1.0
	for choice in TEXT_SCALES:
		if absf(float(choice) - value) < absf(best - value):
			best = float(choice)
	return best


## The next size in the cycle 100 -> 125 -> 150 -> 100.
static func next_text_scale(current: float) -> float:
	var index: int = TEXT_SCALES.find(nearest_text_scale(current))
	return float(TEXT_SCALES[(index + 1) % TEXT_SCALES.size()])


static func load_saved(seed_value: int) -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return fresh(seed_value)
	var file: FileAccess = FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return fresh(seed_value)
	var parser: JSON = JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return fresh(seed_value)
	return validated(parser.data, seed_value)


## Atomic write: temp file first, then rename over the real file.
static func save(data: Dictionary) -> bool:
	var temp_path: String = FILE_PATH + ".tmp"
	var file: FileAccess = FileAccess.open(temp_path, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(data))
	file.flush()
	file.close()
	var temp_global: String = ProjectSettings.globalize_path(temp_path)
	var final_global: String = ProjectSettings.globalize_path(FILE_PATH)
	if DirAccess.rename_absolute(temp_global, final_global) == OK:
		return true
	DirAccess.remove_absolute(final_global)
	return DirAccess.rename_absolute(temp_global, final_global) == OK


## Returns a copy of `data` with the current game and raised best values.
static func record(data: Dictionary, game: Dictionary) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["game"] = game.duplicate(true)
	out["best_score"] = maxi(int(data["best_score"]), int(game["score"]))
	out["best_tier"] = maxi(int(data["best_tier"]), int(game["max_tier"]))
	return out


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var n: float = float(value)
	return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)
