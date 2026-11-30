extends RefCounted
## Local, offline, versioned progress: best score, pace setting, reduce-motion
## preference, high-contrast preference, text size and the current run. Strict
## validation: anything unexpected resets the whole document to a fresh one and
## load_result() says so, so the screen can explain it. No network, no account.
const Rules = preload("res://scripts/rules.gd")
const VERSION: int = 1
const FILE_PATH: String = "user://attention-span_v1.json"
const TEXT_SCALES: Array = [1.0, 1.25, 1.5]


static func fresh() -> Dictionary:
	return {"version": VERSION, "best": 0, "pace": Rules.DEFAULT_PACE,
		"reduced_motion": false, "high_contrast": false, "text_scale": 1.0, "game": null}


## Saves from before the Text size control have no key: they get 100%.
## Any other value is also reset to 100% without discarding the rest of the save.
static func text_scale_from(v: Variant) -> float:
	if typeof(v) != TYPE_INT and typeof(v) != TYPE_FLOAT:
		return 1.0
	for allowed in TEXT_SCALES:
		if is_equal_approx(float(v), float(allowed)):
			return float(allowed)
	return 1.0


## Saves from before the High contrast control have no key: they get the standard palette.
static func high_contrast_from(v: Variant) -> bool:
	return typeof(v) == TYPE_BOOL and bool(v)


## JSON numbers arrive as floats. Accept only whole numbers and return an int,
## or null when the value is not a whole number.
static func _as_int(v: Variant) -> Variant:
	if typeof(v) == TYPE_INT:
		return v
	if typeof(v) == TYPE_FLOAT and is_finite(v) and floorf(v) == v:
		return int(v)
	return null


## Returns a normalised game, null when there is no run, or {"invalid": true}.
static func _game(raw: Variant) -> Variant:
	if raw == null:
		return null
	if typeof(raw) != TYPE_DICTIONARY:
		return {"invalid": true}
	var g: Dictionary = raw
	var board_raw: Variant = g.get("board", null)
	if typeof(board_raw) != TYPE_ARRAY:
		return {"invalid": true}
	var board: Array = []
	for c in board_raw:
		if c == null:
			board.append(null)
			continue
		if typeof(c) != TYPE_DICTIONARY:
			return {"invalid": true}
		var cd: Dictionary = c
		var tier: Variant = _as_int(cd.get("tier", null))
		var timer: Variant = _as_int(cd.get("timer", null))
		if tier == null or timer == null:
			return {"invalid": true}
		board.append({"kind": cd.get("kind", null), "tier": tier, "timer": timer})
	var rng: Variant = _as_int(g.get("rng", null))
	var score: Variant = _as_int(g.get("score", null))
	var moves: Variant = _as_int(g.get("moves", null))
	if rng == null or score == null or moves == null:
		return {"invalid": true}
	var out: Dictionary = {"rng": rng, "pace": g.get("pace", null), "board": board,
		"score": score, "moves": moves, "over": g.get("over", null)}
	if not Rules.valid_state(out):
		return {"invalid": true}
	return out


## Returns the normalised document, or null when anything in it is invalid.
static func parse_doc(raw: Variant) -> Variant:
	if typeof(raw) != TYPE_DICTIONARY:
		return null
	var d: Dictionary = raw
	if _as_int(d.get("version", null)) != VERSION:
		return null
	var best: Variant = _as_int(d.get("best", null))
	if best == null or int(best) < 0:
		return null
	var pace: Variant = d.get("pace", null)
	if typeof(pace) != TYPE_STRING or not Rules.PACES.has(pace):
		return null
	var reduced: Variant = d.get("reduced_motion", null)
	if typeof(reduced) != TYPE_BOOL:
		return null
	var game: Variant = _game(d.get("game", null))
	if typeof(game) == TYPE_DICTIONARY and (game as Dictionary).has("invalid"):
		return null
	return {"version": VERSION, "best": int(best), "pace": str(pace),
		"reduced_motion": bool(reduced), "high_contrast": high_contrast_from(d.get("high_contrast", null)),
		"text_scale": text_scale_from(d.get("text_scale", null)), "game": game}


static func validated(raw: Variant) -> Dictionary:
	var doc: Variant = parse_doc(raw)
	return fresh() if doc == null else doc


## Loads the document and reports whether an existing save was thrown away.
## A missing file is a first launch, not a reset.
static func load_result() -> Dictionary:
	if not FileAccess.file_exists(FILE_PATH):
		return {"doc": fresh(), "reset": false}
	var file := FileAccess.open(FILE_PATH, FileAccess.READ)
	if file == null:
		return {"doc": fresh(), "reset": true}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK:
		return {"doc": fresh(), "reset": true}
	var doc: Variant = parse_doc(parser.data)
	if doc == null:
		return {"doc": fresh(), "reset": true}
	return {"doc": doc, "reset": false}


static func load_saved() -> Dictionary:
	return load_result()["doc"]


## Atomic write: temp file first, then rename over the real file.
static func save(doc: Dictionary) -> bool:
	var temp: String = FILE_PATH + ".tmp"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify(doc))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),
		ProjectSettings.globalize_path(FILE_PATH)) == OK
