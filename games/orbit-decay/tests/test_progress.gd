extends SceneTree
## Save/load round trip, atomic write, and rejection of tampered data.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	Progress.remove_files()
	var data: Dictionary = Progress.fresh(4242)
	expect(Rules.is_valid(data["game"]) and int(data["best"]) == 0, "fresh save is a valid new game")
	var game: Dictionary = data["game"]
	var dirs: Array = ["left", "up", "right", "down"]
	for i in 25:
		var next: Dictionary = Rules.apply_move(game, String(dirs[i % 4]))
		if bool(next["last_changed"]):
			game = next
	data["game"] = game
	data["best"] = int(game["score"]) + 10
	data["reduce_motion"] = true
	expect(Progress.save(data), "save writes the file")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "atomic write leaves no temp file")
	var loaded: Dictionary = Progress.load_saved()
	var same_board: bool = loaded["game"]["cells"] == game["cells"] and loaded["game"]["rng"] == game["rng"]
	expect(same_board and int(loaded["game"]["score"]) == int(game["score"]), "game state round trips exactly")
	expect(int(loaded["game"]["fuel"]) == int(game["fuel"]), "fuel round trips")
	expect(int(loaded["best"]) == int(data["best"]) and bool(loaded["reduce_motion"]), "best and reduce motion survive")
	# Tampered cell value: game resets, best survives.
	var bad: Dictionary = data.duplicate(true)
	bad["game"]["cells"][0] = 99
	var v1: Dictionary = Progress.validated(bad)
	expect(int(v1["game"]["moves"]) == 0 and Rules.is_valid(v1["game"]), "tampered board becomes a fresh game")
	expect(int(v1["best"]) == int(data["best"]), "best kept when only the game is corrupt")
	bad = data.duplicate(true)
	bad["game"]["rng"] = 0
	expect(Rules.from_json(bad["game"]).is_empty(), "zero rng rejected")
	bad = data.duplicate(true)
	bad["game"]["moves"] = 1.5
	expect(Rules.from_json(bad["game"]).is_empty(), "fractional move count rejected")
	bad = data.duplicate(true)
	bad["version"] = 9
	var v2: Dictionary = Progress.validated(bad)
	expect(int(v2["best"]) == 0 and int(v2["game"]["moves"]) == 0, "unknown save version resets everything")
	bad = data.duplicate(true)
	bad["best"] = -5
	expect(int(Progress.validated(bad)["best"]) == 0, "negative best becomes zero")
	expect(int(Progress.validated("junk")["best"]) == 0, "non-dictionary input gives a fresh save")
	# Corrupt file on disk: falls back to a fresh save without crashing.
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string("{not json")
	file.close()
	var broken: Dictionary = Progress.load_saved()
	expect(Rules.is_valid(broken["game"]) and int(broken["best"]) == 0, "unparseable file falls back to fresh")
	# Text size: validated on load; saves from before the setting default to 100%.
	var sized: Dictionary = data.duplicate(true)
	sized["text_scale"] = 1.5
	expect(is_equal_approx(float(Progress.validated(sized)["text_scale"]), 1.5), "150% text size survives a load")
	sized["text_scale"] = 2.0
	expect(is_equal_approx(float(Progress.validated(sized)["text_scale"]), 1.0), "unsupported text size falls back to 100%")
	sized["text_scale"] = "big"
	expect(is_equal_approx(float(Progress.validated(sized)["text_scale"]), 1.0), "text size of the wrong type falls back to 100%")
	var old_save: Dictionary = data.duplicate(true)
	old_save.erase("text_scale")
	expect(is_equal_approx(float(Progress.validated(old_save)["text_scale"]), 1.0), "old save without text size loads at 100%")
	# A save from before the fuel tank keeps its board and gets a full tank.
	var no_fuel: Dictionary = data.duplicate(true)
	no_fuel["game"].erase("fuel")
	var nf: Dictionary = Progress.validated(no_fuel)["game"]
	expect(Rules.is_valid(nf) and nf["cells"] == game["cells"] and int(nf["fuel"]) == Rules.FUEL_MAX,
		"old save without fuel keeps its board and gets a full tank")
	Progress.remove_files()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
