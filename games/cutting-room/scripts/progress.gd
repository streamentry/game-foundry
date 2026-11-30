extends RefCounted
## Local, offline, versioned progress. Strict validation on load (any bad field
## means a fresh start) and atomic temp-file-then-rename saves.

const Rules = preload("res://scripts/rules.gd")

const VERSION: int = 1
const FILE_PATH: String = "user://cutting-room_v1.json"
const MAX_POSTERS: int = 5
const MAX_NUMBER: int = 1000000000
## Text size choices (scale on every UI font). Older saves without the key use 1.0.
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]


static func fresh(seed_value: int) -> Dictionary:
	return {
		"version": VERSION, "best": 0, "posters": [], "reduce_motion": false,
		"text_scale": 1.0, "game": Rules.new_game(seed_value),
	}


## One of TEXT_SCALES. Anything else (missing, wrong type, unknown value) is 1.0.
static func valid_text_scale(raw: Variant) -> float:
	if typeof(raw) != TYPE_FLOAT and typeof(raw) != TYPE_INT:
		return 1.0
	for choice in TEXT_SCALES:
		if is_equal_approx(float(raw), float(choice)):
			return float(choice)
	return 1.0


static func _whole(value: Variant, low: int, high: int) -> bool:
	if typeof(value) != TYPE_INT and typeof(value) != TYPE_FLOAT:
		return false
	var n: float = float(value)
	return is_finite(n) and floorf(n) == n and n >= float(low) and n <= float(high)


static func _valid_board(raw: Variant) -> bool:
	if typeof(raw) != TYPE_ARRAY or (raw as Array).size() != Rules.CELLS:
		return false
	for id in raw:
		if typeof(id) != TYPE_STRING:
			return false
		if str(id) != "" and not Rules.is_tile(str(id)):
			return false
	return true


## Validates one game state. Snapshots (nested) carry no history of their own.
## Returns {} when anything is wrong.
static func _clean_state(raw: Variant, nested: bool) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	if not _valid_board(d.get("board")) or not _whole(d.get("score"), 0, MAX_NUMBER) \
			or not _whole(d.get("moves"), 0, MAX_NUMBER) or not _whole(d.get("rng"), 1, Rules.MASK) \
			or typeof(d.get("over")) != TYPE_BOOL:
		return {}
	var board: Array = []
	for id in d["board"]:
		board.append(str(id))
	if bool(d["over"]) == Rules.has_move(board):
		return {}
	var out: Dictionary = {
		"board": board, "score": int(d["score"]), "moves": int(d["moves"]),
		"rng": int(d["rng"]), "over": bool(d["over"]), "history": [], "changed": false,
	}
	if nested:
		return out
	if typeof(d.get("history")) != TYPE_ARRAY:
		return {}
	var history: Array = []
	for snap in d["history"]:
		var clean: Dictionary = _clean_state(snap, true)
		if clean.is_empty():
			return {}
		history.append(clean)
	out["history"] = history
	return out


static func _clean_poster(raw: Variant) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = raw
	if typeof(d.get("title")) != TYPE_STRING or str(d["title"]) == "" \
			or typeof(d.get("genre")) != TYPE_STRING or typeof(d.get("tagline")) != TYPE_STRING \
			or not _whole(d.get("stars"), 1, 5) or not _whole(d.get("score"), 0, MAX_NUMBER):
		return {}
	return {
		"title": str(d["title"]), "genre": str(d["genre"]), "tagline": str(d["tagline"]),
		"stars": int(d["stars"]), "score": int(d["score"]),
	}


static func validated(raw: Variant, seed_value: int) -> Dictionary:
	if typeof(raw) != TYPE_DICTIONARY:
		return fresh(seed_value)
	var d: Dictionary = raw
	if not _whole(d.get("version"), VERSION, VERSION) or not _whole(d.get("best"), 0, MAX_NUMBER) \
			or typeof(d.get("reduce_motion")) != TYPE_BOOL or typeof(d.get("posters")) != TYPE_ARRAY:
		return fresh(seed_value)
	var game: Dictionary = _clean_state(d.get("game"), false)
	if game.is_empty():
		return fresh(seed_value)
	var posters: Array = []
	for p in d["posters"]:
		var poster: Dictionary = _clean_poster(p)
		if poster.is_empty():
			return fresh(seed_value)
		posters.append(poster)
	if posters.size() > MAX_POSTERS:
		posters = posters.slice(posters.size() - MAX_POSTERS)
	return {
		"version": VERSION, "best": int(d["best"]), "posters": posters,
		"reduce_motion": bool(d["reduce_motion"]), "text_scale": valid_text_scale(d.get("text_scale")),
		"game": game,
	}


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


static func save(data: Dictionary) -> bool:
	var copy: Dictionary = data.duplicate(true)
	(copy["game"] as Dictionary).erase("changed")
	var temp: String = FILE_PATH + ".tmp"
	var file: FileAccess = FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(copy))
	file.flush()
	file.close()
	return _replace(temp)


static func _replace(temp: String) -> bool:
	var from_path: String = ProjectSettings.globalize_path(temp)
	var to_path: String = ProjectSettings.globalize_path(FILE_PATH)
	if DirAccess.rename_absolute(from_path, to_path) == OK:
		return true
	if FileAccess.file_exists(FILE_PATH):
		DirAccess.remove_absolute(to_path)
	return DirAccess.rename_absolute(from_path, to_path) == OK


## New data with the best score raised to the given score when higher.
static func with_best(data: Dictionary, score: int) -> Dictionary:
	var out: Dictionary = data.duplicate(true)
	out["best"] = maxi(int(out["best"]), score)
	return out


## New data with a finished run's poster appended (last MAX_POSTERS kept).
static func record_poster(data: Dictionary, poster: Dictionary) -> Dictionary:
	var out: Dictionary = with_best(data, int(poster["score"]))
	var posters: Array = (out["posters"] as Array).duplicate(true)
	posters.append({
		"title": str(poster["title"]), "genre": str(poster["genre"]),
		"tagline": str(poster["tagline"]), "stars": int(poster["stars"]),
		"score": int(poster["score"]),
	})
	if posters.size() > MAX_POSTERS:
		posters = posters.slice(posters.size() - MAX_POSTERS)
	out["posters"] = posters
	return out
