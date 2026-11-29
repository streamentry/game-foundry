extends SceneTree
## Save/load round trip and tamper rejection. Prints "Progress: N checks, M failures".
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func write_text(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func base_save() -> Dictionary:
	var game: Dictionary = Rules.new_game(9)
	game = Rules.apply_move(game, "left")
	game.erase("changed")
	return {"version": 1, "best": 50, "game": game}


func expect_fresh(label: String, expected_best: int, mutate: Callable) -> void:
	var raw: Dictionary = base_save()
	mutate.call(raw)
	write_text(JSON.stringify(raw))
	var loaded: Dictionary = Progress.load_saved()
	var game: Dictionary = loaded["game"]
	expect(int(game["moves"]) == 0 and int(game["score"]) == 0 and (game["cells"] as Array).size() == 25
		and int(loaded["best"]) == expected_best, "tampered save (%s) falls back to a fresh game" % label)


func _initialize() -> void:
	cleanup()
	var none: Dictionary = Progress.load_saved()
	expect(int(none["best"]) == 0 and (none["game"]["cells"] as Array).size() == 25, "no save file gives a fresh game")
	var game: Dictionary = Rules.new_game(77)
	for dir in ["left", "up", "right", "down", "left", "up"]:
		game = Rules.apply_move(game, dir)
	expect(Progress.save(321, game), "save succeeds")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "atomic save leaves no temp file behind")
	var back: Dictionary = Progress.load_saved()
	var expected: Dictionary = game.duplicate(true)
	expected["changed"] = false
	expect(int(back["best"]) == 321, "best score round-trips")
	expect(back["game"] == expected, "the current game round-trips exactly, rng included")
	var raw_text: String = FileAccess.get_file_as_string(Progress.FILE_PATH)
	expect(raw_text.contains("\"version\""), "save file carries a version field")

	expect_fresh("top-level version 2", 0, func(d: Dictionary) -> void: d["version"] = 2)
	expect_fresh("cells too short", 50, func(d: Dictionary) -> void: (d["game"]["cells"] as Array).pop_back())
	expect_fresh("cell holds a transient hatch marker", 50, func(d: Dictionary) -> void: (d["game"]["cells"] as Array)[0] = 7)
	expect_fresh("rng of zero", 50, func(d: Dictionary) -> void: d["game"]["rng"] = 0)
	expect_fresh("negative score", 50, func(d: Dictionary) -> void: d["game"]["score"] = -1)
	expect_fresh("fractional moves", 50, func(d: Dictionary) -> void: d["game"]["moves"] = 1.5)
	expect_fresh("giant out of bounds", 50, func(d: Dictionary) -> void:
		d["game"]["hatch_move"] = 1
		d["game"]["giants"] = [{"r": 4, "c": 0, "power": 3, "wild": false}])
	expect_fresh("overlapping giants", 50, func(d: Dictionary) -> void:
		d["game"]["hatch_move"] = 1
		d["game"]["giants"] = [{"r": 0, "c": 0, "power": 3, "wild": true}, {"r": 1, "c": 1, "power": 3, "wild": true}])
	expect_fresh("two player giants", 50, func(d: Dictionary) -> void:
		d["game"]["hatch_move"] = 1
		d["game"]["giants"] = [{"r": 0, "c": 0, "power": 3, "wild": false}, {"r": 2, "c": 2, "power": 3, "wild": false}])
	expect_fresh("giant standing on a building", 50, func(d: Dictionary) -> void:
		d["game"]["hatch_move"] = 1
		(d["game"]["cells"] as Array)[0] = 1
		d["game"]["giants"] = [{"r": 0, "c": 0, "power": 3, "wild": false}])
	expect_fresh("giant without a hatch", 50, func(d: Dictionary) -> void:
		d["game"]["giants"] = [{"r": 0, "c": 0, "power": 3, "wild": false}])
	expect_fresh("hatch later than the move count", 50, func(d: Dictionary) -> void: d["game"]["hatch_move"] = 9)
	expect_fresh("wild_due not a boolean", 50, func(d: Dictionary) -> void: d["game"]["wild_due"] = "yes")
	expect_fresh("missing game", 50, func(d: Dictionary) -> void: d.erase("game"))

	write_text("{not json")
	expect(int(Progress.load_saved()["best"]) == 0, "unparseable file falls back safely")
	var negative_best: Dictionary = base_save()
	negative_best["best"] = -5
	write_text(JSON.stringify(negative_best))
	var kept: Dictionary = Progress.load_saved()
	expect(int(kept["best"]) == 0 and int(kept["game"]["moves"]) == 1, "an invalid best resets to 0 and keeps a valid game")

	cleanup()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
