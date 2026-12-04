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


func _write_text(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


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
	# Recovery flag: true only when a save exists but cannot be used.
	Progress.remove_files()
	expect(not bool(Progress.load_saved()["recovered"]), "missing file is not recovered")
	var garbage := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	garbage.store_string("{not json")
	garbage.close()
	var unparsed: Dictionary = Progress.load_saved()
	expect(bool(unparsed["recovered"]) and Rules.is_valid(unparsed["game"]), "unparseable file is recovered with a valid game")
	_write_text(JSON.stringify({"version": 99}))
	expect(bool(Progress.load_saved()["recovered"]), "unknown version is recovered")
	Progress.save(Progress.fresh(5))
	expect(not bool(Progress.load_saved()["recovered"]), "good save is not recovered")
	var bad_game: Dictionary = Progress.fresh(5)
	bad_game["game"] = {"junk": true}
	_write_text(JSON.stringify(bad_game))
	var broken_game: Dictionary = Progress.load_saved()
	expect(bool(broken_game["recovered"]) and Rules.is_valid(broken_game["game"]), "save with a bad game is recovered")
	var bad_best: Dictionary = Progress.fresh(5)
	bad_best["best"] = -5
	_write_text(JSON.stringify(bad_best))
	expect(not bool(Progress.load_saved()["recovered"]), "bad best alone is not recovered")
	# High contrast: saved as a bool, missing from old saves, and wrong types load as off.
	var contrast_save: Dictionary = Progress.fresh(7)
	contrast_save["high_contrast"] = true
	expect(Progress.save(contrast_save), "high contrast save writes the file")
	var contrast_loaded: Dictionary = Progress.load_saved()
	expect(bool(contrast_loaded["high_contrast"]), "high contrast true survives a round trip")
	expect(not bool(contrast_loaded["recovered"]), "a high contrast save is not recovered")
	var old_contrast: Dictionary = Progress.fresh(7)
	old_contrast.erase("high_contrast")
	_write_text(JSON.stringify(old_contrast))
	var old_loaded: Dictionary = Progress.load_saved()
	expect(not bool(old_loaded["high_contrast"]) and not bool(old_loaded["recovered"]),
		"a save without high contrast loads off and is not recovered")
	var typed_contrast: Dictionary = Progress.fresh(7)
	typed_contrast["high_contrast"] = "yes"
	expect(not bool(Progress.validated(typed_contrast)["high_contrast"]), "a non-bool high contrast loads off")
	Progress.remove_files()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
