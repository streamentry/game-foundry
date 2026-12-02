extends SceneTree
## Heat Run save file: round trip, atomic write, and rejection of tampered data.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func write_raw(text: String) -> void:
	var file: FileAccess = FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func tampered(mutate: Callable) -> String:
	var parser: JSON = JSON.new()
	parser.parse(FileAccess.get_file_as_string(Progress.FILE_PATH))
	var data: Dictionary = (parser.data as Dictionary).duplicate(true)
	mutate.call(data)
	return JSON.stringify(data)


func _initialize() -> void:
	Progress.delete_saved()
	var fresh: Dictionary = Progress.load_saved(42)
	expect(int(fresh["game"]["moves"]) == 0 and int(fresh["best"]) == 0, "no file gives a fresh run")
	expect(not bool(fresh["reduce_motion"]), "default reduce motion is off")

	var game: Dictionary = Rules.new_game(42, {})
	for i in range(12):
		for dir in ["left", "up", "right", "down"]:
			var next: Dictionary = Rules.apply_move(game, {"dir": dir})
			if Rules.changed(game, next):
				game = next
				break
	expect(int(game["moves"]) > 0, "test run made moves")
	var data: Dictionary = {"version": 1, "best": int(game["score"]) + 5, "reduce_motion": true, "game": game}
	expect(Progress.save(data), "valid save writes")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "temp file is renamed away")
	var loaded: Dictionary = Progress.load_saved(42)
	expect(Rules.same(loaded["game"], game), "round trip keeps the whole game, rng and history")
	expect(int(loaded["best"]) == int(game["score"]) + 5, "best score survives")
	expect(bool(loaded["reduce_motion"]), "reduce motion survives")
	var undone: Dictionary = Rules.undo(loaded["game"])
	expect(int(undone["moves"]) == int(game["moves"]) - 1, "undo still works after reload")

	expect(not Progress.save({"version": 1, "best": 0, "reduce_motion": false, "game": "nope"}),
		"save refuses an invalid game")

	write_raw("this is not json {{{")
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "garbage text falls back to fresh")
	write_raw("[1, 2, 3]")
	expect(int(Progress.load_saved(42)["best"]) == 0, "wrong top-level type falls back to fresh")

	Progress.save(data)
	write_raw(tampered(func(d: Dictionary) -> void: d["best"] = "lots"))
	expect(int(Progress.load_saved(42)["best"]) == 0, "string best is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["version"] = 2))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "unknown save version is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["reduce_motion"] = "yes"))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "non-boolean setting is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["best"] = -1))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "negative best is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["best"] = 0))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "best below the run score is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["game"]["cells"] = [1, 2, 3]))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "short board is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["game"]["heat"] = 1.5))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "fractional heat is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["game"]["heat"] = 7))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "out of range heat is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["game"]["history"] = []))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "history that does not match moves is rejected")
	write_raw(tampered(func(d: Dictionary) -> void: d["game"]["over"] = true))
	expect(int(Progress.load_saved(42)["game"]["moves"]) == 0, "wrong game-over flag is rejected")

	Progress.save(data)
	var good: Dictionary = Progress.load_saved(42)
	expect(int(good["game"]["moves"]) == int(game["moves"]), "a valid save still loads after rejections")

	# Text size: saves from before the setting default to 100%, valid sizes round trip,
	# and an unknown size resets to 100% without discarding the run.
	Progress.save(data)
	expect(absf(float(Progress.load_saved(42)["text_scale"]) - 1.0) < 0.001, "a save without a text size loads at 100%")
	data["text_scale"] = 1.5
	Progress.save(data)
	expect(absf(float(Progress.load_saved(42)["text_scale"]) - 1.5) < 0.001, "a 150% text size survives a reload")
	write_raw(tampered(func(d: Dictionary) -> void: d["text_scale"] = 2.0))
	var odd: Dictionary = Progress.load_saved(42)
	expect(absf(float(odd["text_scale"]) - 1.0) < 0.001, "an unknown text size resets to 100%")
	expect(int(odd["game"]["moves"]) == int(game["moves"]), "an unknown text size keeps the run")
	write_raw(tampered(func(d: Dictionary) -> void: d["text_scale"] = "big"))
	expect(absf(float(Progress.load_saved(42)["text_scale"]) - 1.0) < 0.001, "a text size that is not a number resets to 100%")
	data.erase("text_scale")

	# First-run coach: a new run starts at step 0, old saves infer it, the step round-trips.
	expect(int(Progress.fresh(3)["coach_step"]) == 0, "a fresh run starts the coach at step 0")
	Progress.delete_saved()
	var old_empty: Dictionary = {"version": 1, "best": 0, "reduce_motion": false, "game": Rules.new_game(7, {})}
	expect(Progress.save(old_empty), "an old save with no coach key and no moves writes")
	expect(int(Progress.load_saved(7)["coach_step"]) == 0, "an old save with no moves loads at coach step 0")
	var old_moved: Dictionary = {"version": 1, "best": int(game["score"]), "reduce_motion": false, "game": game}
	expect(Progress.save(old_moved), "an old save of a run with moves writes")
	expect(int(Progress.load_saved(42)["coach_step"]) == 3, "an old save with moves loads at coach step 3")
	var coached: Dictionary = {"version": 1, "best": int(game["score"]), "reduce_motion": false, "coach_step": 2, "game": game}
	expect(Progress.save(coached), "a save with coach step 2 writes")
	expect(int(Progress.load_saved(42)["coach_step"]) == 2, "coach step 2 survives a reload")
	for bad in [5, 1.5, "x", -1]:
		var invalid: Dictionary = coached.duplicate(true)
		invalid["coach_step"] = bad
		expect(Progress.parse(invalid).is_empty(), "coach step %s is rejected" % str(bad))

	# Unreadable saves: garbage or tampered files are kept aside and reported; a missing file is not.
	Progress.delete_saved()
	expect(not Progress.load_saved(42).has("recovered"), "a missing save is a first run, not a recovery")
	write_raw("this is not json {{{")
	var broken: Dictionary = Progress.load_saved(42)
	expect(bool(broken.get("recovered", false)), "a save that cannot be parsed is reported as recovered")
	expect(int(broken["game"]["moves"]) == 0 and int(broken["best"]) == 0, "a recovered run is fresh")
	expect(FileAccess.file_exists(Progress.UNREADABLE_PATH), "the unreadable save is copied aside")
	expect(FileAccess.get_file_as_string(Progress.UNREADABLE_PATH) == "this is not json {{{", "the copy keeps the raw text")
	Progress.save(coached)
	write_raw(tampered(func(d: Dictionary) -> void: d["best"] = "lots"))
	expect(bool(Progress.load_saved(42).get("recovered", false)), "a save that fails validation is reported as recovered")
	var flagged: Dictionary = coached.duplicate(true)
	flagged["recovered"] = true
	expect(Progress.save(flagged), "a dict with recovered set still saves")
	expect(not FileAccess.get_file_as_string(Progress.FILE_PATH).contains("recovered"), "the recovered flag is not written to the file")
	var reloaded: Dictionary = Progress.load_saved(42)
	expect(int(reloaded["coach_step"]) == 2 and not reloaded.has("recovered"), "a save made with recovered set reloads cleanly")
	Progress.delete_saved()
	expect(not FileAccess.file_exists(Progress.UNREADABLE_PATH), "delete_saved removes the unreadable copy")

	Progress.delete_saved()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "cleanup removes the save")
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
