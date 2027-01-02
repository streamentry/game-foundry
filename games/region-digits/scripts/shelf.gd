extends RefCounted
## The shipped panels: six drawers of 30, and one for each day of the year. data/boards.json is made
## and checked by tools/build_boards.py. A line is w|h|piece of each square|inlaid digits|answer|woods.

const Grid = preload("res://scripts/suguru/grid.gd")
const PATH := "res://data/boards.json"
const DRAWERS := 6
const PER_DRAWER := 30
const DAYS := 366
## The wood each drawer is named after; the same order as the tiles of assets/veneers.jpg.
const WOODS: Array[String] = ["Maple", "Cherry", "Pear", "Oak", "Walnut", "Ash"]
const DAILY := "day"

static var _lines: Dictionary = {}


static func _load() -> void:
	if _lines.is_empty():
		_lines = JSON.parse_string(FileAccess.get_file_as_string(PATH))


## Keys: "<drawer>-<number>" from "0-0" to "5-29", or "day-YYYY-MM-DD".
static func key_of(drawer: int, number: int) -> String:
	return "%d-%d" % [drawer, number]


static func is_daily(key: String) -> bool:
	return key.begins_with(DAILY + "-")


static func is_known(key: String) -> bool:
	if is_daily(key):
		return _day_index(key.trim_prefix(DAILY + "-")) >= 0
	var parts := key.split("-")
	return parts.size() == 2 and parts[0].is_valid_int() and parts[1].is_valid_int() \
		and int(parts[0]) in range(DRAWERS) and int(parts[1]) in range(PER_DRAWER) and key == key_of(int(parts[0]), int(parts[1]))


## Day of the year from 0, or -1 for a date that does not exist. 29 February has its own panel.
static func _day_index(date: String) -> int:
	var p := date.split("-")
	if p.size() != 3 or date.length() != 10 or not (p[0].is_valid_int() and p[1].is_valid_int() and p[2].is_valid_int()):
		return -1
	var m := int(p[1])
	var d := int(p[2])
	var lengths := [31, 29, 31, 30, 31, 30, 31, 31, 30, 31, 30, 31]
	if m < 1 or m > 12 or d < 1 or d > lengths[m - 1]:
		return -1
	var out := d - 1
	for k in m - 1:
		out += int(lengths[k])
	return out


static func drawer_of(key: String) -> int:
	return -1 if is_daily(key) else int(key.split("-")[0])


static func number_of(key: String) -> int:
	return -1 if is_daily(key) else int(key.split("-")[1])


## The panel after this one on the shelf; "" after the last. A daily panel leads back to `fallback`.
static func after(key: String) -> String:
	if is_daily(key):
		return ""
	var n := drawer_of(key) * PER_DRAWER + number_of(key) + 1
	return "" if n >= DRAWERS * PER_DRAWER else key_of(n / PER_DRAWER, n % PER_DRAWER)


static func panel(key: String) -> Dictionary:
	_load()
	if not is_known(key):
		return {}
	var line: String = _lines["daily"][_day_index(key.trim_prefix(DAILY + "-"))] if is_daily(key) \
		else _lines["drawers"][drawer_of(key)][number_of(key)]
	return from_line(key, line)


static func from_line(key: String, line: String) -> Dictionary:
	var p := line.split("|")
	if p.size() != 6:
		return {}
	var w := int(p[0])
	var h := int(p[1])
	var regions: Array = []
	var pieces: Array = []
	for i in w * h:
		var r := p[2].unicode_at(i) - 97
		regions.append(r)
		while pieces.size() <= r:
			pieces.append([])
		pieces[r].append(i)
	var sizes: Array = []
	var touch: Array = []
	var peers: Array = []
	for i in w * h:
		sizes.append(pieces[regions[i]].size())
		touch.append(Grid.neighbors(w, h, i))
		var seen: Array = touch[i].duplicate()
		for j in pieces[regions[i]]:
			if j != i and not seen.has(j):
				seen.append(j)
		peers.append(seen)
	return {"id": key, "w": w, "h": h, "regions": regions, "pieces": pieces, "sizes": sizes, "touch": touch,
		"peers": peers, "givens": digits(p[3]), "solution": digits(p[4]), "woods": digits(p[5])}


static func digits(text: String) -> Array:
	var out: Array = []
	for i in text.length():
		out.append(text.unicode_at(i) - 48)
	return out
