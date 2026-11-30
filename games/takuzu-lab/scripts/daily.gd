extends RefCounted
## Today's board and a forgiving streak (QA checklist P3, P5), shared by every game.
##
## Everyone gets the same board on the same local date, picked from the game's
## verified levels. Playing it never unlocks or skips the main journey. The streak
## counts days with a solved daily board and forgives gaps: missing one day keeps
## the streak; only two or more missed days in a row start a new one. There is no
## countdown, no guilt message and nothing to buy.

const PATH := "user://daily.json"
const GRACE_DAYS := 1   # missed days in a row that do not break the streak

static var _data := {}
static var _loaded := false


static func today() -> String:
	var d := Time.get_date_dict_from_system()
	return "%04d-%02d-%02d" % [d["year"], d["month"], d["day"]]


## Level index for a date. Stable across devices; consecutive days differ.
static func index_for(date_key: String, count: int) -> int:
	if count <= 0:
		return 0
	var day := _day_number(date_key)
	# A fixed stride coprime with typical counts walks the whole catalogue before repeating.
	var stride := 37 if count % 37 != 0 else 41
	return posmod(day * stride + 11, count)


static func level_key(date_key: String) -> String:
	return "daily-" + date_key


static func _load() -> void:
	if _loaded:
		return
	_loaded = true
	_data = {"solved": [], "streak": 0, "best": 0, "last": ""}
	if not FileAccess.file_exists(PATH):
		return
	var json := JSON.new()
	if json.parse(FileAccess.get_file_as_string(PATH)) != OK:
		return
	var raw: Variant = json.data
	if typeof(raw) != TYPE_DICTIONARY:
		return
	if raw.get("solved") is Array:
		for item in raw["solved"]:
			if item is String and _valid_date(item):
				_data["solved"].append(item)
	for key in ["streak", "best"]:
		if typeof(raw.get(key)) in [TYPE_INT, TYPE_FLOAT] and float(raw[key]) >= 0.0:
			_data[key] = int(raw[key])
	if raw.get("last") is String and _valid_date(raw["last"]):
		_data["last"] = raw["last"]


static func _save() -> void:
	var file := FileAccess.open(PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Daily progress could not be saved: %s" % FileAccess.get_open_error())
		return
	file.store_string(JSON.stringify(_data))


static func is_solved(date_key: String) -> bool:
	_load()
	return _data["solved"].has(date_key)


## Record a solved daily board. Returns the streak after recording.
static func record_solve(date_key: String) -> int:
	_load()
	if not _valid_date(date_key) or _data["solved"].has(date_key):
		return streak(date_key)
	var last: String = _data["last"]
	if last == "":
		_data["streak"] = 1
	else:
		var gap := _day_number(date_key) - _day_number(last)
		if gap <= 0:
			pass   # an older date solved late does not change the streak
		elif gap <= 1 + GRACE_DAYS:
			_data["streak"] = int(_data["streak"]) + 1
		else:
			_data["streak"] = 1
	if last == "" or _day_number(date_key) > _day_number(last):
		_data["last"] = date_key
	_data["solved"].append(date_key)
	if _data["solved"].size() > 400:
		_data["solved"] = _data["solved"].slice(-400)
	_data["best"] = maxi(int(_data["best"]), int(_data["streak"]))
	_save()
	return int(_data["streak"])


## Streak as seen on `date_key` (0 once the grace window has passed).
static func streak(date_key: String) -> int:
	_load()
	var last: String = _data["last"]
	if last == "":
		return 0
	if _day_number(date_key) - _day_number(last) > 1 + GRACE_DAYS:
		return 0
	return int(_data["streak"])


static func best() -> int:
	_load()
	return int(_data["best"])


## One calm line for the screen, e.g. "Today's board is solved. 3-day streak."
static func status_text(date_key: String) -> String:
	var s := streak(date_key)
	var tail := "" if s < 2 else " " + _t("%d-day streak.") % s
	if is_solved(date_key):
		return _t("Today's board is solved.") + tail
	return _t("A new board is ready today.") + tail


static func clear_all() -> void:
	_data = {"solved": [], "streak": 0, "best": 0, "last": ""}
	_loaded = true
	if FileAccess.file_exists(PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(PATH))


static func _valid_date(text: String) -> bool:
	var parts := text.split("-")
	return parts.size() == 3 and parts[0].length() == 4 and parts[0].is_valid_int() \
		and parts[1].is_valid_int() and parts[2].is_valid_int()


## Days since 1970-01-01 for a YYYY-MM-DD key.
static func _day_number(date_key: String) -> int:
	if not _valid_date(date_key):
		return 0
	var unix := Time.get_unix_time_from_datetime_string(date_key + "T12:00:00")
	return int(floor(unix / 86400.0))


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
