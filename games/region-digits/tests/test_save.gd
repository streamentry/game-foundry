extends SceneTree
## The save file: round trip, damage, nonsense, old daily panels, backup and merge.
## Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Shelf = preload("res://scripts/shelf.gd")
const PATH := "user://save_test.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)



func _entry(key: String, done: bool) -> Dictionary:
	var p := Shelf.panel(key)
	var from: Array = p["solution"] if done else p["givens"]
	return {"values": "".join(PackedStringArray(from.map(func(d: int) -> String: return str(d)))), "notes": [], "hints": 2, "done": done}


func _initialize() -> void:
	var d := Save.fresh()
	Save.store(d, "0-3", _entry("0-3", true))
	Save.store(d, "5-29", _entry("5-29", false))
	d["at"] = "5-29"
	d["lang"] = "de"
	d["finished"] = 4
	expect(Save.write(PATH, d), "writes")
	expect(Save.write(PATH, d), "writes over itself")
	var back := Save.load_from(PATH)
	expect(back["at"] == "5-29" and back["lang"] == "de" and back["finished"] == 4 and not back["damaged"], "reads back")
	expect(Save.state_of(back, "0-3") == "done" and Save.state_of(back, "5-29") == "begun" and Save.state_of(back, "2-2") == "raw", "states")
	expect(Save.done_in(back, 0) == 1, "counts a drawer")
	Save.store(back, "0-3", _entry("0-3", false))
	expect(Save.state_of(back, "0-3") == "done", "a finished panel stays ticked when played again")

	for bad in ["", "{", "[]", "{\"game\":\"other\",\"version\":2,\"panels\":{}}", "{\"game\":\"region-digits\",\"version\":1,\"panels\":{}}",
			"{\"game\":\"region-digits\",\"version\":2,\"panels\":[]}", "null", "7"]:
		expect(Save.parse(bad).is_empty(), "not a save: %s" % bad)
	var odd := Save.parse("{\"game\":\"region-digits\",\"version\":2,\"at\":\"9-9\",\"finished\":-3,\"lang\":5,\"panels\":{\"0-0\":{\"values\":\"abc\"},\"8-1\":{\"values\":\"%s\"},\"0-1\":7,\"0-2\":{\"values\":\"%s\",\"notes\":[1,99,\"x\",null],\"hints\":1e99}}}" % ["0".repeat(25), "0".repeat(25)])
	expect(odd["at"] == "0-0" and odd["finished"] == 0 and odd["lang"] == "" and odd["panels"].keys() == ["0-2"], "nonsense is left out: %s" % str(odd))
	expect(odd["panels"]["0-2"]["notes"] == [1, 31, 0, 0], "odd notes are tamed")

	var f := FileAccess.open(PATH, FileAccess.WRITE)
	f.store_string("{\"game\": \"region-di")
	f.close()
	var fresh := Save.load_from(PATH)
	expect(fresh["damaged"] and fresh["panels"].is_empty(), "a damaged file gives a fresh shelf and says so")
	expect(FileAccess.file_exists(PATH + ".bad"), "the damaged file is kept")

	var many := Save.fresh()
	for k in 80:
		var key := "day-2027-%02d-%02d" % [k / 28 + 1, k % 28 + 1]
		Save.store(many, key, _entry(key, true))
	expect(many["panels"].size() == Save.KEEP_DAYS and many["panels"].has("day-2027-03-24") and not many["panels"].has("day-2027-01-01"), "only the newest daily panels are kept")

	var here := Save.fresh()
	Save.store(here, "0-1", _entry("0-1", true))
	here["finished"] = 9
	var other := Save.fresh()
	Save.store(other, "0-1", _entry("0-1", false))
	Save.store(other, "0-2", _entry("0-2", true))
	var both := Save.merge(here, Save.parse(Save.text_of(other)))
	expect(Save.state_of(both, "0-1") == "done" and Save.state_of(both, "0-2") == "done" and both["finished"] == 9, "a restored backup takes nothing away")
	var early := Save.fresh()
	Save.store(early, "0-4", _entry("0-4", false))
	var later := Save.fresh()
	var more := _entry("0-4", false)
	more["values"] = Shelf.panel("0-4")["solution"].reduce(func(t: String, x: int) -> String: return t + str(x), "").left(20) + "00000"
	Save.store(later, "0-4", more)
	expect(Save.merge(later, early)["panels"]["0-4"]["values"] == more["values"], "an old backup does not take newer digits away")
	expect(Save.merge(early, later)["panels"]["0-4"]["values"] == more["values"], "a further backup brings its digits")
	Save.store(early, "day-2027-01-02", _entry("day-2027-01-02", false))
	expect(Save.open_daily(early, "day-2027-01-03") == "day-2027-01-02" and Save.open_daily(early, "day-2027-01-02") == "", "yesterday's open panel can be found")
	for x in [PATH, PATH + ".bad"]:
		DirAccess.remove_absolute(ProjectSettings.globalize_path(x))
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)

