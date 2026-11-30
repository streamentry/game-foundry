extends SceneTree
## Progress checks: round trip, atomic save, poster and best bookkeeping, and
## rejection of tampered or corrupt files (which fall back to a fresh start).
const Rules = preload("res://scripts/rules.gd")
const Poster = preload("res://scripts/poster.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp", ".bad"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func write_raw(text: String) -> void:
	var file: FileAccess = FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func read_json() -> Dictionary:
	var parsed: Variant = JSON.parse_string(FileAccess.get_file_as_string(Progress.FILE_PATH))
	return parsed as Dictionary


func _initialize() -> void:
	_cleanup()
	_check_fresh()
	_check_round_trip()
	_check_tampering()
	_check_montage_save()
	_check_posters_and_best()
	_check_text_scale()
	_check_load_result()
	_cleanup()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_fresh() -> void:
	var data: Dictionary = Progress.load_saved(99)
	expect(int(data["version"]) == Progress.VERSION, "fresh data has the current version")
	expect(int(data["game"]["moves"]) == 0 and int(data["best"]) == 0, "no file gives a fresh game")
	expect((data["posters"] as Array).is_empty(), "no file gives no posters")
	expect(not bool(data["reduce_motion"]), "reduce motion defaults off")
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "loading never creates a file")


func _check_round_trip() -> void:
	var data: Dictionary = Progress.fresh(2026)
	var game: Dictionary = data["game"]
	for direction in ["left", "up", "right", "down", "left", "up"]:
		var next: Dictionary = Rules.apply_move(game, str(direction))
		if bool(next["changed"]):
			game = next
	data["game"] = game
	data = Progress.with_best(data, int(game["score"]))
	data["reduce_motion"] = true
	expect(Progress.save(data), "a game state saves")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "atomic save leaves no temp file")
	var restored: Dictionary = Progress.load_saved(1)
	expect(restored["game"]["board"] == game["board"], "board resumes exactly")
	expect(int(restored["game"]["rng"]) == int(game["rng"]) and int(restored["game"]["moves"]) == int(game["moves"]), "rng and moves resume")
	expect(int(restored["game"]["score"]) == int(game["score"]), "score resumes")
	expect(bool(restored["reduce_motion"]), "reduce motion resumes")
	expect(int(restored["best"]) == int(game["score"]), "best score resumes")
	var undone: Dictionary = Rules.undo(restored["game"])
	expect(bool(undone["changed"]) == ((game["history"] as Array).size() > 0), "history survives a save")
	expect(not bool(restored["game"]["changed"]), "loaded state starts with changed false")


func _check_tampering() -> void:
	Progress.save(Progress.fresh(7))
	var raw: Dictionary = read_json()
	raw["game"]["board"][0] = "not_a_tile"
	write_raw(JSON.stringify(raw))
	expect(int(Progress.load_saved(7)["game"]["moves"]) == 0, "unknown tile id is rejected")
	Progress.save(Progress.fresh(7))
	raw = read_json()
	raw["game"]["score"] = 1.5
	write_raw(JSON.stringify(raw))
	expect(int(Progress.load_saved(7)["game"]["moves"]) == 0, "fractional score is rejected")
	Progress.save(Progress.fresh(7))
	raw = read_json()
	raw["version"] = 99
	write_raw(JSON.stringify(raw))
	expect((Progress.load_saved(7)["posters"] as Array).is_empty() and int(Progress.load_saved(7)["best"]) == 0, "unknown version resets")
	Progress.save(Progress.fresh(7))
	raw = read_json()
	raw["game"]["over"] = true
	write_raw(JSON.stringify(raw))
	expect(not bool(Progress.load_saved(7)["game"]["over"]), "a claimed game over that is not over is rejected")
	write_raw("{ this is not json")
	expect(int(Progress.load_saved(7)["game"]["moves"]) == 0, "corrupt JSON gives a fresh game")
	write_raw("[1, 2, 3]")
	expect(int(Progress.load_saved(7)["game"]["moves"]) == 0, "wrong top-level type gives a fresh game")
	Progress.save(Progress.fresh(7))
	raw = read_json()
	raw["game"]["board"] = ["setup"]
	write_raw(JSON.stringify(raw))
	expect(int(Progress.load_saved(7)["game"]["moves"]) == 0, "wrong board size is rejected")
	Progress.save(Progress.fresh(7))
	raw = read_json()
	raw["game"]["history"] = [{"board": ["bogus"]}]
	write_raw(JSON.stringify(raw))
	expect(int(Progress.load_saved(7)["game"]["moves"]) == 0, "tampered undo history is rejected")
	Progress.save(Progress.fresh(7))
	raw = read_json()
	raw["posters"] = [{"title": "X", "genre": "Action", "tagline": "t", "stars": 9, "score": 1}]
	write_raw(JSON.stringify(raw))
	expect(Progress.load_saved(7)["posters"].is_empty(), "poster with a star count out of range is rejected")


## Version 1 saves keep working: a board with Montage tiles loads, a misspelt id does not.
func _check_montage_save() -> void:
	var data: Dictionary = Progress.fresh(8)
	var board: Array = data["game"]["board"]
	board[0] = "montage"
	board[1] = "montage"
	board[2] = "setup"
	board[3] = "hero"
	data["game"]["board"] = board
	data["game"]["over"] = not Rules.has_move(board)
	expect(Progress.save(data), "a board with Montage tiles saves")
	expect(int(Progress.load_saved(8)["version"]) == Progress.VERSION, "a Montage save keeps version 1")
	expect((Progress.load_saved(8)["game"]["board"] as Array).slice(0, 4) == ["montage", "montage", "setup", "hero"],
		"Montage tiles resume exactly")
	Progress.save(data)
	var raw: Dictionary = read_json()
	raw["game"]["board"][0] = "montag"
	write_raw(JSON.stringify(raw))
	expect(int(Progress.load_saved(8)["game"]["moves"]) == 0, "a misspelt Montage id is rejected")
	_cleanup()


func _check_posters_and_best() -> void:
	var data: Dictionary = Progress.fresh(3)
	var game: Dictionary = data["game"]
	for i in range(7):
		var poster: Dictionary = Poster.make({"board": game["board"], "score": 100 * (i + 1)})
		data = Progress.record_poster(data, poster)
	var posters: Array = data["posters"]
	expect(posters.size() == Progress.MAX_POSTERS, "only the last five posters are kept")
	expect(int(posters[0]["score"]) == 300 and int(posters[4]["score"]) == 700, "the oldest posters are dropped first")
	expect(int(data["best"]) == 700, "best is the highest run score")
	data = Progress.with_best(data, 50)
	expect(int(data["best"]) == 700, "best never drops")
	expect(Progress.save(data), "posters save")
	var restored: Dictionary = Progress.load_saved(3)
	expect((restored["posters"] as Array).size() == 5 and int(restored["best"]) == 700, "posters and best survive a reload")
	_cleanup()


## Text size: old saves without the key read as 100%; only the three choices
## survive; anything else falls back to 100% without losing the rest of the save.
func _check_text_scale() -> void:
	expect(float(Progress.fresh(1)["text_scale"]) == 1.0, "fresh saves use 100% text")
	expect(Progress.valid_text_scale(1.25) == 1.25 and Progress.valid_text_scale(1.5) == 1.5, "125% and 150% are kept")
	expect(Progress.valid_text_scale(1) == 1.0, "an integer 1 means 100%")
	expect(Progress.valid_text_scale(2.0) == 1.0 and Progress.valid_text_scale(-1.0) == 1.0, "unknown sizes fall back to 100%")
	expect(Progress.valid_text_scale("1.5") == 1.0 and Progress.valid_text_scale(null) == 1.0, "wrong types fall back to 100%")
	var data: Dictionary = Progress.fresh(4)
	data["text_scale"] = 1.5
	expect(Progress.save(data), "a 150% save writes")
	expect(Progress.load_saved(4)["text_scale"] == 1.5, "150% survives a reload")
	var raw: Dictionary = read_json()
	raw.erase("text_scale")
	write_raw(JSON.stringify(raw))
	var old: Dictionary = Progress.load_saved(4)
	expect(float(old["text_scale"]) == 1.0 and int(old["game"]["moves"]) == 0, "an old save without text size loads at 100%")
	raw["text_scale"] = 3.0
	write_raw(JSON.stringify(raw))
	expect(float(Progress.load_saved(4)["text_scale"]) == 1.0, "a tampered text size loads at 100%")
	_cleanup()


## load_result: reset is true only for a file that exists but cannot be used,
## and an unusable file is kept as FILE_PATH + ".bad" with its exact bytes.
func _check_load_result() -> void:
	_cleanup()
	var missing: Dictionary = Progress.load_result(11)
	expect(not bool(missing["reset"]), "no file is not a reset")
	expect(int(missing["data"]["game"]["moves"]) == 0, "no file gives a fresh game from load_result")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".bad"), "no file leaves no .bad copy")
	Progress.save(Progress.fresh(11))
	var valid: Dictionary = Progress.load_result(11)
	expect(not bool(valid["reset"]), "a valid saved file is not a reset")
	expect(valid["data"] == Progress.load_saved(11), "a valid file loads the same data as load_saved")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".bad"), "a valid file leaves no .bad copy")
	var corrupt: String = "{ not json at all"
	write_raw(corrupt)
	var broken: Dictionary = Progress.load_result(12)
	expect(bool(broken["reset"]), "corrupt JSON is a reset")
	expect(int(broken["data"]["game"]["moves"]) == 0 and int(broken["data"]["best"]) == 0, "a reset gives fresh data")
	expect(FileAccess.file_exists(Progress.FILE_PATH + ".bad"), "corrupt JSON is kept as a .bad copy")
	expect(FileAccess.get_file_as_string(Progress.FILE_PATH + ".bad") == corrupt, "the .bad copy has the exact corrupt text")
	expect(FileAccess.get_file_as_string(Progress.FILE_PATH) == corrupt, "the original file is not deleted by a reset")
	Progress.save(Progress.fresh(13))
	var raw: Dictionary = read_json()
	raw["game"]["score"] = 1.5
	write_raw(JSON.stringify(raw))
	var tampered: Dictionary = Progress.load_result(13)
	expect(bool(tampered["reset"]), "a tampered field is a reset")
	expect(int(tampered["data"]["game"]["moves"]) == 0, "a tampered field gives fresh data")
	expect(FileAccess.get_file_as_string(Progress.FILE_PATH + ".bad") == JSON.stringify(raw), "the .bad copy keeps the tampered bytes")
	write_raw("[1, 2, 3]")
	expect(bool(Progress.load_result(14)["reset"]), "a wrong top-level type is a reset")
	_cleanup()
