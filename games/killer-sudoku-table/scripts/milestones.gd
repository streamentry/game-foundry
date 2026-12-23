extends RefCounted
const SafeFile = preload("res://scripts/safe_file.gd")
## Milestones and badges (QA checklist P2, P4), shared by every game.
##
## Counts distinct boards solved on this device and awards a named badge at
## 10, 25, 50, 100, 150 and 200 boards (those within the game) and every board. Badges are never lost and never sold.

const PATH := "user://milestones.json"
const STEPS := [10, 25, 50, 100, 150, 200]
const NAMES := {10: "First Ten", 25: "Quarter Hundred", 50: "Half Hundred",
	100: "Full Hundred", 150: "Hundred and Fifty", 200: "Two Hundred"}

static var _solved := {}
static var _loaded := false
## The Every Board badge, once earned, stays: the game had 60 boards before it had 180.
static var _every := false
const FIRST_TOTAL := 60


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_solved = {}
	_every = false
	if not FileAccess.file_exists(PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
		return
	var raw: Variant = json.data
	if typeof(raw) == TYPE_DICTIONARY and raw.get("solved") is Array:
		for key in raw["solved"]:
			_solved[str(key)] = true
		# Files from before the other modes have no "every" key.
		_every = raw["every"] == true if raw.has("every") else _solved.size() >= FIRST_TOTAL


static func _save() -> void:
	if not SafeFile.write_text(PATH, JSON.stringify({"solved": _solved.keys(), "every": _every})):
		push_warning("Milestones could not be saved.")


static func solved_count() -> int:
	_load()
	return _solved.size()


## Record a solved board (any stable key, e.g. the level index). Returns the
## celebration line for a newly reached milestone, or "".
## `total` is the game's board count; solving every board earns "Every Board".
static func record(level_key: String, total: int) -> String:
	_load()
	if _solved.has(level_key):
		return ""
	_solved[level_key] = true
	var n := _solved.size()
	var had_every := _every
	_every = _every or (total > 0 and n >= total)
	_save()
	if total > 0 and n == total and not had_every:
		return _t("Every board solved. You earned the Every Board badge.")
	if NAMES.has(n) and n <= total:
		return _t("%d boards solved. You earned the %s badge.") % [n, _t(NAMES[n])]
	return ""


## Badges earned so far, e.g. "Badges: First Ten, Quarter Hundred" or "".
static func badges_text(total: int) -> String:
	var n := solved_count()
	var earned: Array[String] = []
	for step in STEPS:
		if n >= step and (total <= 0 or step <= total):
			earned.append(_t(NAMES[step]))
	if _every or (total > 0 and n >= total):
		earned.append(_t("Every Board"))
	return "" if earned.is_empty() else _t("Badges: %s") % ", ".join(earned)


## Next goal line, e.g. "7 more boards to the First Ten badge."
static func next_text(total: int) -> String:
	_load()
	var n := solved_count()
	for step in STEPS:
		if n < step and step <= total:
			var left: int = step - n
			return (_t("%d more board to the %s badge.") if left == 1 else _t("%d more boards to the %s badge.")) % [left, _t(NAMES[step])]
	if total > 0 and n < total and not _every:
		var rest := total - n
		return (_t("%d more board to the Every Board badge.") if rest == 1 else _t("%d more boards to the Every Board badge.")) % rest
	return ""


## For a player whose finished boards were saved before badges were.
static func keep_every() -> void:
	_every = true
	_save()


static func clear_all() -> void:
	_solved = {}
	_every = false
	_loaded = true
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
