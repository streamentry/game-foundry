extends RefCounted
## One file with everything the player has done, written beside the old one and then swapped in. A
## file that cannot be read is set aside, never overwritten in silence. The backup is the same text.

const Shelf = preload("res://scripts/shelf.gd")
const PATH := "user://panels.json"
const VERSION := 2
const KEEP_DAYS := 60
const GAME := "region-digits"


static func fresh() -> Dictionary:
	return {"game": GAME, "version": VERSION, "lang": "", "still": false, "at": Shelf.key_of(0, 0), "panels": {},
		"finished": 0, "damaged": false}


static func load_from(path: String) -> Dictionary:
	if not FileAccess.file_exists(path):
		return fresh()
	var read := parse(FileAccess.get_file_as_string(path))
	if read.is_empty():
		DirAccess.copy_absolute(path, path + ".bad")
		var out := fresh()
		out["damaged"] = true
		return out
	return read


static func text_of(data: Dictionary) -> String:
	var out := data.duplicate()
	out.erase("damaged")
	return JSON.stringify(out)


static func write(path: String, data: Dictionary) -> bool:
	var file := FileAccess.open(path + ".new", FileAccess.WRITE)
	if file == null:
		return false
	var ok := file.store_string(text_of(data))
	file.close()
	if not ok:
		return false
	if DirAccess.rename_absolute(path + ".new", path) == OK:
		return true
	# Some systems do not rename over a file that is there.
	DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(path + ".new", path) == OK


## The saved game in `text`, with every part that makes no sense left out; {} when it is not one.
static func parse(text: String) -> Dictionary:
	var json := JSON.new()
	if text.length() > 2_000_000 or json.parse(text) != OK or typeof(json.data) != TYPE_DICTIONARY:
		return {}
	var raw: Dictionary = json.data
	if str(raw.get("game")) != GAME or _whole(raw.get("version")) != VERSION or typeof(raw.get("panels")) != TYPE_DICTIONARY:
		return {}
	var out := fresh()
	out["lang"] = raw["lang"] if typeof(raw.get("lang")) == TYPE_STRING else ""
	out["still"] = raw.get("still") == true
	out["finished"] = maxi(_whole(raw.get("finished")), 0)
	for key in raw["panels"]:
		var entry := _entry(str(key), raw["panels"][key])
		if not entry.is_empty():
			out["panels"][str(key)] = entry
	if typeof(raw.get("at")) == TYPE_STRING and Shelf.is_known(raw["at"]):
		out["at"] = raw["at"]
	return out


static func _entry(key: String, raw: Variant) -> Dictionary:
	if not Shelf.is_known(key) or typeof(raw) != TYPE_DICTIONARY or typeof(raw.get("values")) != TYPE_STRING:
		return {}
	var values: String = raw["values"]
	if values.length() < 25 or values.length() > 64 or not values.is_valid_int():
		return {}
	var notes: Array = []
	if typeof(raw.get("notes")) == TYPE_ARRAY:
		for n in raw["notes"]:
			notes.append(clampi(_whole(n), 0, 31))
	return {"values": values, "notes": notes, "hints": clampi(_whole(raw.get("hints")), 0, 9999), "done": raw.get("done") == true,
		"ever": raw.get("ever") == true or raw.get("done") == true}


static func _whole(v: Variant) -> int:
	return int(v) if (typeof(v) == TYPE_INT or typeof(v) == TYPE_FLOAT) and is_finite(float(v)) else -1


## Puts one panel into the save. `ever` stays true once it has been finished, also after starting over.
static func store(data: Dictionary, key: String, entry: Dictionary) -> void:
	var old: Dictionary = data["panels"].get(key, {})
	entry["ever"] = old.get("ever", false) or entry["done"]
	data["panels"][key] = entry
	var days: Array = data["panels"].keys().filter(func(k: String) -> bool: return Shelf.is_daily(k))
	days.sort()
	for k in days.slice(0, maxi(days.size() - KEEP_DAYS, 0)):
		if k != key:
			data["panels"].erase(k)


static func state_of(data: Dictionary, key: String) -> String:
	var e: Dictionary = data["panels"].get(key, {})
	if e.is_empty():
		return "raw"
	return "done" if e["ever"] else "begun"


static func done_in(data: Dictionary, drawer: int) -> int:
	var n := 0
	for k in Shelf.PER_DRAWER:
		if state_of(data, Shelf.key_of(drawer, k)) == "done":
			n += 1
	return n


## A restored backup joins what is here. Of two states of one panel the further one stays: finished
## before begun, then the one with more digits; at a tie what is here.
static func merge(here: Dictionary, backup: Dictionary) -> Dictionary:
	var out := backup.duplicate(true)
	for key in here["panels"]:
		if not out["panels"].has(key) or _far(here["panels"][key]) >= _far(out["panels"][key]):
			var ever: bool = here["panels"][key]["ever"] or out["panels"].get(key, {}).get("ever", false)
			out["panels"][key] = here["panels"][key].duplicate(true)
			out["panels"][key]["ever"] = ever
		elif here["panels"][key]["ever"]:
			out["panels"][key]["ever"] = true
	out["finished"] = maxi(int(here["finished"]), int(backup["finished"]))
	return out


static func _far(entry: Dictionary) -> int:
	return (1000 if entry["done"] else 0) + String(entry["values"]).length() - String(entry["values"]).count("0")


## The newest daily panel of an earlier day that was begun and not finished, or "".
static func open_daily(data: Dictionary, today: String) -> String:
	var days: Array = data["panels"].keys().filter(func(k: String) -> bool: return Shelf.is_daily(k) and k != today and not data["panels"][k]["ever"])
	days.sort()
	return "" if days.is_empty() else days[-1]
