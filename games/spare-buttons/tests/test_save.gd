extends SceneTree
## Saving, taking back, best scores and backup (scripts/save.gd, scripts/play.gd).
## Prints checks=N failures=M.

const Tray = preload("res://scripts/tray.gd")
const Save = preload("res://scripts/save.gd")
const Play = preload("res://scripts/play.gd")
const PATH := "user://test_tray.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## A tray one move from a line of five: the button at `from` belongs at `to`.
func almost(data: Dictionary) -> Array:
	var s := Tray.fresh(7, 5, 5)
	s["board"].fill(Tray.EMPTY)
	for c in 4:
		s["board"][c] = 1
	s["board"][3 * 7 + 4] = 1
	s["board"][6 * 7 + 6] = 2
	s["next"] = [[0, 42], [0, 43], [0, 44]]
	data["tray"] = s
	return [3 * 7 + 4, 4]


func _initialize() -> void:
	remove(PATH)
	remove(PATH + ".bad")
	var data := Save.load_from(PATH)
	expect(data["tray"]["board"].size() == 64, "a first run starts on the wide tray")
	expect(data["back"].is_empty() and data["finished"] == 0, "nothing behind it")

	# A move is kept for taking back, and survives a save and load.
	var m := almost(data)
	var before: Dictionary = data["tray"].duplicate(true)
	var r := Play.move(data, m[0], m[1])
	expect(r["ok"] and r["sewn"].size() == 5, "the line is sewn")
	expect(Save.write(PATH, data), "written")
	var again := Save.load_from(PATH)
	expect(JSON.stringify(again) == JSON.stringify(data), "read back as it was")
	expect(data["best"]["7"]["own"] == 10 and data["best"]["7"]["helped"] == 0, "an own best of ten")
	expect(Play.take_back(again), "takes it back")
	expect(again["tray"]["board"] == before["board"] and again["tray"]["next"] == before["next"] and again["tray"]["rng"] == before["rng"],
		"the exact tray, the same three coming buttons included")
	expect(again["tray"]["score"] == 0 and again["tray"]["undone"] == 1, "score goes back, the take-back is counted")
	expect(not Play.take_back(again), "nothing more to take back")

	# After a take-back the same line counts as helped, never as own.
	Play.move(again, m[0], m[1])
	expect(again["best"]["7"]["own"] == 10 and again["best"]["7"]["helped"] == 10, "helped best kept apart")

	# The history is limited.
	var long := Save.fresh()
	for i in 60:
		var h := _any_move(long["tray"])
		if h.is_empty():
			break
		Play.move(long, h[0], h[1])
	expect(long["back"].size() <= Play.BACK_LIMIT, "at most %d steps back" % Play.BACK_LIMIT)

	# A card and a full tray each count once towards the review request.
	var c := Save.fresh()
	var mm := almost(c)
	c["tray"]["sewn"] = 18
	var got := Play.move(c, mm[0], mm[1])
	expect(got["card"] == true and c["finished"] == 1, "a full card counts")
	Play.take_back(c)
	got = Play.move(c, mm[0], mm[1])
	expect(got["card"] == false and c["finished"] == 1, "the same card does not count again")
	var over := Save.fresh()
	_one_from_full(over)
	got = Play.move(over, 1, 0)
	expect(over["tray"]["over"] and got["ended"] == true and over["finished"] == 1, "a full tray counts")
	expect(Play.take_back(over) and over["tray"]["over"] == false, "a full tray can be taken back")
	got = Play.move(over, 1, 0)
	expect(got["ended"] == false and over["finished"] == 1, "and does not count twice")
	Play.new_tray(over, Tray.fresh(7, 5, 8))
	expect(over["back"].is_empty() and over["card_high"] == 0 and over["ended"] == false, "a new tray starts clean")

	# Damage: kept aside, never half read.
	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{\"version\": 1, \"tray\": {\"size\": 8}}")
	f.close()
	var healed := Save.load_from(PATH)
	expect(healed["tray"]["board"].size() == 64 and healed["damaged"] == true, "a fresh tray, and it says so")
	expect(FileAccess.file_exists(PATH + ".bad"), "the bad file is kept")
	for junk in ["", "[1,2]", "not json", "{\"version\": 99}", "{\"game\": 1}", "{\"game\": []}", "{\"game\": true}"]:
		expect(Save.parse(junk).is_empty(), "refused: %s" % junk)

	# A backup is the whole save, and only a real one is accepted.
	var text := Save.backup(data)
	var restored := Save.parse(text)
	expect(not restored.is_empty() and restored["tray"]["score"] == data["tray"]["score"] and restored["best"] == data["best"], "restores")
	expect(Save.parse(text.replace("spare-buttons", "someone-else")).is_empty(), "another game's file is refused")
	var tampered := JSON.parse_string(text) as Dictionary
	tampered["best"]["7"]["own"] = -4
	expect(Save.parse(JSON.stringify(tampered)).is_empty(), "a negative score is refused")

	remove(PATH)
	remove(PATH + ".bad")
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _any_move(s: Dictionary) -> Array:
	for from in s["board"].size():
		if int(s["board"][from]) != Tray.EMPTY:
			var reach := Tray.reachable(s, from)
			if not reach.is_empty():
				return [from, reach[0]]
	return []


func _one_from_full(data: Dictionary) -> void:
	var s := Tray.fresh(7, 5, 5)
	for row in 7:
		for col in 7:
			s["board"][row * 7 + col] = (col + 2 * row) % 5
	s["board"][0] = Tray.EMPTY
	s["next"] = [[0, 1]]
	data["tray"] = s
