extends RefCounted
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


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_solved = {}
	if not FileAccess.file_exists(PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
		return
	var raw: Variant = json.data
	if typeof(raw) == TYPE_DICTIONARY and raw.get("solved") is Array:
		for key in raw["solved"]:
			_solved[str(key)] = true


static func _save() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Milestones could not be saved: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify({"solved": _solved.keys()}))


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
	_save()
	var n := _solved.size()
	if total > 0 and n == total:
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
	if total > 0 and n >= total:
		earned.append(_t("Every Board"))
	return "" if earned.is_empty() else _t("Badges: %s") % ", ".join(earned)


## Next goal line, e.g. "7 more boards to the First Ten badge."
static func next_text(total: int) -> String:
	var n := solved_count()
	for step in STEPS:
		if n < step and step <= total:
			var left: int = step - n
			return (_t("%d more board to the %s badge.") if left == 1 else _t("%d more boards to the %s badge.")) % [left, _t(NAMES[step])]
	if total > 0 and n < total:
		var rest := total - n
		return (_t("%d more board to the Every Board badge.") if rest == 1 else _t("%d more boards to the Every Board badge.")) % rest
	return ""


static func clear_all() -> void:
	_solved = {}
	_loaded = true
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
