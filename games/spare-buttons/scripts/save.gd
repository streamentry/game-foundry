extends RefCounted
## The saved game: one JSON file, checked field by field when read. Writing goes through a second
## file, so a phone that stops half way keeps the old one. A backup is the same text.

const Tray = preload("res://scripts/tray.gd")
const Play = preload("res://scripts/play.gd")

const PATH := "user://tray.json"
const VERSION := 1
const GAME := "spare-buttons"


static func fresh(seed_number: int = -1) -> Dictionary:
	var chosen := seed_number if seed_number >= 0 else int(Time.get_unix_time_from_system()) ^ Time.get_ticks_usec()
	return {"game": GAME, "version": VERSION, "tray": Tray.fresh(8, Tray.TRAYS[8], chosen), "back": [],
		"best": {"7": {"own": 0, "helped": 0}, "8": {"own": 0, "helped": 0}, "9": {"own": 0, "helped": 0}},
		"finished": 0, "card_high": 0, "ended": false, "moves_ever": 0,
		"lang": "", "still": false, "damaged": false}


static func load_from(path: String = PATH) -> Dictionary:
	if not FileAccess.file_exists(path):
		return fresh()
	var data := parse(FileAccess.get_file_as_string(path))
	if not data.is_empty():
		return data
	DirAccess.rename_absolute(ProjectSettings.globalize_path(path), ProjectSettings.globalize_path(path + ".bad"))
	var out := fresh()
	out["damaged"] = true
	return out


static func write(path: String, data: Dictionary) -> bool:
	var temp := path + ".new"
	var file := FileAccess.open(temp, FileAccess.WRITE)
	if file == null:
		return false
	var text := JSON.stringify(data)
	file.store_string(text)
	file.close()
	# A full phone can cut a write short: keep the old file then.
	if FileAccess.get_file_as_string(temp) != text:
		return false
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temp), ProjectSettings.globalize_path(path)) == OK


static func backup(data: Dictionary) -> String:
	return JSON.stringify(data)


## The save read from text, or {} when any part of it is wrong.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if text.length() > 600000 or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var d: Dictionary = json.data
	if typeof(d.get("game")) != TYPE_STRING or d["game"] != GAME or Tray._whole(d.get("version")) != VERSION:
		return {}
	var tray := Tray.restore(d.get("tray"))
	if tray.is_empty():
		return {}
	if typeof(d.get("back")) != TYPE_ARRAY or d["back"].size() > Play.BACK_LIMIT:
		return {}
	var back: Array = []
	for step in d["back"]:
		var t := Tray.restore(step)
		if t.is_empty() or t["size"] != tray["size"]:
			return {}
		back.append(t)
	var best := {}
	if typeof(d.get("best")) != TYPE_DICTIONARY:
		return {}
	for side in ["7", "8", "9"]:
		if typeof(d["best"].get(side)) != TYPE_DICTIONARY:
			return {}
		var own := Tray._whole(d["best"][side].get("own"))
		var helped := Tray._whole(d["best"][side].get("helped"))
		if own < 0 or helped < 0:
			return {}
		best[side] = {"own": own, "helped": helped}
	var counts := {}
	for key in ["finished", "card_high", "moves_ever"]:
		counts[key] = Tray._whole(d.get(key))
		if counts[key] < 0:
			return {}
	if typeof(d.get("ended")) != TYPE_BOOL or typeof(d.get("still")) != TYPE_BOOL or typeof(d.get("lang")) != TYPE_STRING \
			or typeof(d.get("damaged")) != TYPE_BOOL:
		return {}
	return {"game": GAME, "version": VERSION, "tray": tray, "back": back, "best": best,
		"finished": counts["finished"], "card_high": counts["card_high"], "ended": d["ended"],
		"moves_ever": counts["moves_ever"], "lang": d["lang"], "still": d["still"], "damaged": d["damaged"]}
