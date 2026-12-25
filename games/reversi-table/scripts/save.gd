extends RefCounted
## Save file for Reversi Table: user://playtest_v1.json as {"version": 1, "state": {...}}.
## Writes are atomic (tmp + rename). parse() validates every field: JSON numbers come back as
## floats, so each one is range-checked here. A damaged board or history starts a fresh game but
## keeps every valid setting and record; an empty or foreign file returns {}. Nothing in this file
## can crash the game.
## Backups are the same state wrapped as {"game": "Reversi Table", "version": 1, "state": {...}}.

const R = preload("res://scripts/rules.gd")
const I18n = preload("res://scripts/i18n.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const Display = preload("res://scripts/kit/display.gd")

const PATH := "user://playtest_v1.json"
const GAME := "Reversi Table"
const SAVE_HISTORY := 80
const MAX_BYTES := 262144
const MAX_COUNT := 9999999
const NEIGHBOURS := 3
const MODES := ["neighbour", "two"]

static func write(state: Dictionary) -> bool:
	var f := FileAccess.open(PATH + ".tmp", FileAccess.WRITE)
	if f == null:
		push_warning("Save failed: %s" % FileAccess.get_open_error())
		return false
	var stored := f.store_string(JSON.stringify({"version": 1, "state": state}))
	f.flush()
	var ok := stored and f.get_error() == OK
	f.close()
	if not ok:  # a full disk must not replace a good save with half a one
		push_warning("Save failed: the file could not be written")
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(PATH + ".tmp"), ProjectSettings.globalize_path(PATH)) == OK


## The saved state as a Dictionary (unvalidated; pass it to parse()).
static func read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var f := FileAccess.open(PATH, FileAccess.READ)
	if f == null or f.get_length() > MAX_BYTES:
		return {}
	var v: Variant = JSON.parse_string(f.get_as_text())
	if not (v is Dictionary and _is_version(v.get("version")) and v.get("state") is Dictionary):
		return {}
	return v["state"]


static func _is_version(v: Variant) -> bool:
	return (v is int or v is float) and float(v) == 1.0


## A backup's text for a state (pass the raw state, as write() stores it). One line: every board
## of the game is in it, and a line per square would be thousands of lines on the clipboard.
static func backup(state: Dictionary) -> String:
	return JSON.stringify({"game": GAME, "version": 1, "state": state,
		"display": {"sound": Feedback.sound_on, "vibration": Feedback.haptics_on,
			"larger_text": Display.large_text, "high_contrast": Display.high_contrast}})


## Sound, vibration and display settings are kept outside the save; a backup carries them too.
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


## The validated state in a backup made by backup(), or {} for anything else.
static func restore(text: String) -> Dictionary:
	if text.to_utf8_buffer().size() > MAX_BYTES:
		return {}
	var v: Variant = JSON.parse_string(text)
	if not (v is Dictionary and v.get("game") is String and v["game"] == GAME and _is_version(v.get("version")) and v.get("state") is Dictionary):
		return {}
	return parse(v["state"])


## The result for a state with nothing saved: a fresh game and default settings.
static func defaults() -> Dictionary:
	return {
		"board": R.start(),
		"side": R.INK,
		"history": [{"board": R.start(), "side": R.INK, "last": -1}],
		"mode": "neighbour",
		"next_mode": "neighbour",
		"level": 0,
		"next_level": 0,
		"coach_step": 0,
		"legal_dots": true,
		"flip_arrows": true,
		"reduced_motion": false,
		"lang": "",
		"records": {},
		"finished": 0,
		"two_played": 0,
		"counted": false,
	}


## An integer inside [lo, hi], or the fallback for anything else (including out of range).
static func int_in(v: Variant, lo: int, hi: int, fallback: int) -> int:
	if (v is int or v is float) and v == int(v) and int(v) >= lo and int(v) <= hi:
		return int(v)
	return fallback

static func bool_of(v: Variant, fallback: bool) -> bool:
	return v if v is bool else fallback


## Sixty-four cells, each -1, 0 or 1. Returns [] for anything else.
static func cells(v: Variant) -> Array:
	if not v is Array or (v as Array).size() != 64:
		return []
	var out: Array = []
	for x in v:
		out.append(int_in(x, -1, 1, 9))
		if out[out.size() - 1] == 9:
			return []
	return out


## Each entry: {board, side, last}. Returns [] unless every entry is well formed.
static func valid_history(v: Variant) -> Array:
	if not v is Array or (v as Array).is_empty() or (v as Array).size() > SAVE_HISTORY + 1:
		return []
	var out: Array = []
	for e in v:
		if not e is Dictionary:
			return []
		var b := cells(e.get("board"))
		var side := int_in(e.get("side"), -1, 1, 9)
		var last := int_in(e.get("last"), -1, 63, -2)
		if b.is_empty() or side == 9 or last == -2:
			return []
		out.append({"board": b, "side": side, "last": last})
	return out


## Validated game state. An empty state gives {}; anything else gives a complete result, with a
## fresh game when the board or history is unusable and every valid setting, record and count kept.
static func parse(s: Dictionary) -> Dictionary:
	if s.is_empty():
		return {}
	var out := defaults()
	var hist := valid_history(s.get("history"))
	if not hist.is_empty():
		var last: Dictionary = hist[hist.size() - 1]
		var board: Array = last["board"]
		if cells(s.get("board")) == board and int_in(s.get("side_to_move"), -1, 1, 9) == last["side"]:
			out["board"] = board
			out["side"] = int(last["side"])
			out["history"] = hist
	var settings: Dictionary = s["settings"] if s.get("settings") is Dictionary else {}
	out["mode"] = _mode(s.get("mode"))
	out["next_mode"] = _mode(s.get("next_mode"))
	out["level"] = int_in(s.get("level"), 0, 2, 0)
	out["next_level"] = int_in(s.get("next_level"), 0, 2, 0)
	out["coach_step"] = int_in(s.get("coach_step"), 0, 3, 0)
	out["legal_dots"] = bool_of(settings.get("legal_dots"), true)
	out["flip_arrows"] = bool_of(settings.get("flip_arrows"), true)
	out["reduced_motion"] = bool_of(settings.get("reduced_motion"), false)
	out["lang"] = _lang(s.get("lang"))
	out["records"] = _records(s.get("records"))
	out["finished"] = clamped(s.get("finished"), MAX_COUNT)
	out["two_played"] = clamped(s.get("two_played"), MAX_COUNT)
	# Only a finished game on the board can already be counted.
	out["counted"] = bool_of(s.get("counted"), false) and R.is_over(out["board"])
	return out


static func _mode(v: Variant) -> String:
	return v if v is String and MODES.has(v) else "neighbour"


static func _lang(v: Variant) -> String:
	if v is String and I18n.is_known(v):
		return v
	return ""


## A whole count clamped to [0, hi]; 0 for anything that is not a number.
static func clamped(v: Variant, hi: int) -> int:
	if not (v is int or v is float) or is_nan(float(v)):
		return 0
	return int(clampf(float(v), 0.0, float(hi)))


## Per-neighbour records for levels 0 to 2. Clamped so won <= played and drawn <= played - won.
static func _records(v: Variant) -> Dictionary:
	var out := {}
	if not v is Dictionary:
		return out
	for n in NEIGHBOURS:
		var r: Variant = v.get(str(n))
		if not r is Dictionary:
			continue
		var played := clamped(r.get("played"), MAX_COUNT)
		var won := clamped(r.get("won"), played)
		out[str(n)] = {"played": played, "won": won, "drawn": clamped(r.get("drawn"), played - won)}
	return out


## The records with one more finished game against neighbour `level`; `result` is ink, bone or draw.
static func with_game(records: Dictionary, level: int, result: String) -> Dictionary:
	var r: Dictionary = records.get(str(level), {"played": 0, "won": 0, "drawn": 0}).duplicate()
	r["played"] += 1
	r["won"] += 1 if result == "ink" else 0
	r["drawn"] += 1 if result == "draw" else 0
	return records.merged({str(level): r}, true)
