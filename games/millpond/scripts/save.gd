extends RefCounted
## Saved data: validated on the way in, written atomically, and readable as a backup.
## Only the step list of the current game is stored; rules.gd rebuilds the board, the hands,
## a mill waiting for its take and the draw counts from it.

const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")
const Problems = preload("res://scripts/problems.gd")

const PATH := "user://millpond_v1.json"
const NAME := "Millpond"
const VERSION := 1
const MAX_BYTES := 200000
const MAX_STEPS := 4000


static func defaults() -> Dictionary:
	return {"level": "gentle", "two": false, "fly": true, "first": 0, "log": [], "game_no": 1,
		"counted": false, "coach": 0, "reduced_motion": false, "look": "auto", "lang": "",
		"finished": 0, "two_played": 0, "records": {}, "problem": -1, "problem_log": [], "solved": []}


static func _whole(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)) or float(v) != floorf(float(v)):
		return fallback
	return int(v) if float(v) >= lo and float(v) <= hi else fallback


## Every field checked; anything wrong falls back to its default.
static func clean(raw: Variant) -> Dictionary:
	var out := defaults()
	if not raw is Dictionary:
		return out
	out["level"] = raw["level"] if raw.get("level") is String and raw["level"] in AI.LEVELS else "gentle"
	out["first"] = _whole(raw.get("first"), 0, 1, 0)
	out["game_no"] = _whole(raw.get("game_no"), 1, 9999999, 1)
	out["coach"] = _whole(raw.get("coach"), 0, Palette.COACH_DONE, 0)
	out["finished"] = _whole(raw.get("finished"), 0, 9999999, 0)
	out["two_played"] = _whole(raw.get("two_played"), 0, 9999999, 0)
	for k in ["two", "counted", "reduced_motion"]:
		out[k] = raw.get(k) is bool and raw[k]
	out["fly"] = not (raw.get("fly") is bool) or raw["fly"]
	out["look"] = raw["look"] if raw.get("look") is String and raw["look"] in Palette.LOOKS else "auto"
	out["lang"] = raw["lang"] if raw.get("lang") is String and I18n.is_known(raw["lang"]) else ""
	# A problem in progress: its steps must be legal from its start; otherwise it starts again.
	out["problem"] = _whole(raw.get("problem"), -1, Problems.count() - 1, -1)
	var psteps: Variant = raw.get("problem_log")
	if out["problem"] >= 0 and psteps is Array and not Problems.replay(out["problem"], psteps).is_empty():
		out["problem_log"] = psteps.map(func(m: Variant) -> int: return int(m))
	var ids: Variant = raw.get("solved")
	if ids is Array:
		for v in ids:
			var n := _whole(v, 0, Problems.count() - 1, -1)
			if n >= 0 and not n in out["solved"]:
				out["solved"].append(n)
		out["solved"].sort()
	var moves: Variant = raw.get("log")
	var game: Dictionary = R.replay(out["first"], out["fly"], moves) if moves is Array and moves.size() <= MAX_STEPS else {}
	if not game.is_empty():
		out["log"] = moves.map(func(m: Variant) -> int: return int(m))
	# Only a finished game can have been counted.
	out["counted"] = out["counted"] and not game.is_empty() and R.is_over(game)
	var recs: Variant = raw.get("records")
	if recs is Dictionary:
		for level in AI.LEVELS:
			var r: Variant = recs.get(level)
			if r is Dictionary:
				var played := _whole(r.get("played"), 0, 9999999, 0)
				var won := _whole(r.get("won"), 0, played, 0)
				out["records"][level] = {"played": played, "won": won, "drawn": _whole(r.get("drawn"), 0, played - won, 0)}
	return out


static func _is_version(v: Variant) -> bool:
	return (v is int or v is float) and float(v) == float(VERSION)


static func write(data: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % error_string(FileAccess.get_open_error()))
		return false
	f.store_string(JSON.stringify({"version": VERSION, "state": data}))
	var ok := f.get_error() == OK
	f.close()
	return ok and DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK


static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return defaults()
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return defaults()
	return _unwrap(f.get_as_text())


static func _unwrap(text: String) -> Dictionary:
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary or not _is_version(json.data.get("version")):
		return defaults()
	return clean(json.data.get("state"))


## The backup is plain JSON a person can read. Sound, vibration and display settings are kept
## outside the game, so the backup carries them too.
static func backup(data: Dictionary) -> String:
	return JSON.stringify({"game": NAME, "version": VERSION, "state": data,
		"display": {"sound": Feedback.sound_on, "vibration": Feedback.haptics_on,
			"larger_text": Display.large_text, "high_contrast": Display.high_contrast}}, "  ")


## Applies the display settings of a backup made by backup(). Old backups without them change nothing.
## Call only with text that restore() accepted.
static func apply_display(text: String) -> void:
	var v: Variant = JSON.parse_string(text)
	var d: Variant = v.get("display") if v is Dictionary else null
	if not d is Dictionary:
		return
	Feedback.set_sound(bool_of(d.get("sound"), Feedback.sound_on))
	Feedback.set_haptics(bool_of(d.get("vibration"), Feedback.haptics_on))
	Display.set_large_text(bool_of(d.get("larger_text"), Display.large_text))
	Display.set_high_contrast(bool_of(d.get("high_contrast"), Display.high_contrast))


static func bool_of(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback


## {} when the text is not a Millpond backup, so nothing is replaced by mistake.
static func restore(text: String) -> Dictionary:
	if text.length() > MAX_BYTES:
		return {}
	var json := JSON.new()
	if json.parse(text) != OK or not json.data is Dictionary:
		return {}
	var game: Variant = json.data.get("game")
	if not game is String or game != NAME or not _is_version(json.data.get("version")) or not json.data.get("state") is Dictionary:
		return {}
	return clean(json.data["state"])
