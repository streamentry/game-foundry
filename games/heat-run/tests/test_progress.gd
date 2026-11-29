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

	Progress.delete_saved()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "cleanup removes the save")
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
