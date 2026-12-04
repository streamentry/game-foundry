extends SceneTree
## Save/load round trip, atomic write and rejection of tampered data.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const B = preload("res://tests/board_text.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _cleanup() -> void:
	for suffix in ["", ".tmp", Progress.BAD_SUFFIX]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_raw(text: String) -> void:
	var file: FileAccess = FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _bad_path() -> String:
	return Progress.FILE_PATH + Progress.BAD_SUFFIX


func _tampered(mutate: Callable) -> Dictionary:
	var data: Dictionary = Progress.fresh(3)
	data["game"] = Rules.apply_move(data["game"], "left")["state"]
	var copy: Dictionary = data.duplicate(true)
	mutate.call(copy)
	_write_raw(JSON.stringify(copy))
	return Progress.load_saved(3)


func _initialize() -> void:
	_cleanup()
	var first: Dictionary = Progress.load_saved(3)
	expect(int(first["best_score"]) == 0 and int(first["game"]["moves"]) == 0, "missing file gives a fresh run")
	var game: Dictionary = first["game"]
	var played: Dictionary = game
	for d in ["left", "down", "right", "up", "left", "down", "left"]:
		var res: Dictionary = Rules.apply_move(played, d)
		if res["changed"]:
			played = res["state"]
	var data: Dictionary = Progress.record(first, played)
	data["reduce_motion"] = true
	expect(Progress.save(data), "game saved atomically")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "no temp file left after save")
	var restored: Dictionary = Progress.load_saved(3)
	expect(JSON.stringify(restored["game"]) == JSON.stringify(played), "saved game restores exactly, RNG included")
	expect(bool(restored["reduce_motion"]), "reduce-motion preference survives a restart")
	expect(int(restored["best_score"]) == int(played["score"]), "best score saved from the run")
	expect(int(restored["best_tier"]) == int(played["max_tier"]), "best tier saved from the run")
	var lower: Dictionary = Progress.record(restored, Rules.new_game(8))
	expect(int(lower["best_score"]) == int(restored["best_score"]), "a worse run never lowers the best score")
	expect(int(lower["best_tier"]) == int(restored["best_tier"]), "a lower run never lowers the best tier")
	expect(Progress.validated(restored, 3)["game"]["rng"] == played["rng"], "RNG state is preserved for undo-safe reloads")

	_write_raw("{not json")
	expect(int(Progress.load_saved(3)["game"]["moves"]) == 0, "corrupt JSON resets to a fresh run")
	expect(int(_tampered(func(d): d["version"] = 2)["best_score"]) == 0, "unknown version resets")
	expect(int(_tampered(func(d): d["best_score"] = -5)["best_score"]) == 0, "negative best score resets")
	expect(int(_tampered(func(d): d["best_tier"] = 99)["best_tier"]) == 0, "out-of-range best tier resets")
	expect(int(_tampered(func(d): d["reduce_motion"] = "yes")["best_score"]) == 0, "non-boolean motion setting resets")
	expect(int(_tampered(func(d): d["game"]["grid"] = [1, 2])["game"]["moves"]) == 0, "bad grid resets")
	expect(int(_tampered(func(d): d["game"]["grid"][0] = {"kind": "rock", "tier": 1})["game"]["moves"]) == 0, "unknown tile kind resets")
	expect(int(_tampered(func(d): d["game"]["rng"] = 0)["game"]["moves"]) == 0, "zero RNG resets")
	expect(int(_tampered(func(d): d["game"]["moves"] = 1.5)["game"]["moves"]) == 0, "fractional moves reset")
	var arcology: Dictionary = B.state_with(B.grid(["10 . . .", ". . . .", ". . . .", ". . . ."]), 5)
	arcology["won"] = false
	expect(int(_tampered(func(d): d["game"] = arcology)["game"]["moves"]) == 0, "tier 10 without the win flag resets")
	var floats: Dictionary = Progress.load_saved(3)
	_write_raw(JSON.stringify(Progress.record(floats, played)))
	var from_floats: Dictionary = Progress.load_saved(3)
	expect(int(from_floats["game"]["moves"]) == int(played["moves"]), "whole-number floats from JSON are accepted")

	_cleanup()
	expect(str(Progress.load_status(3)["status"]) == "fresh", "missing file reports fresh")
	expect(not FileAccess.file_exists(_bad_path()), "a missing file keeps no .bad copy")
	_write_raw("{not json")
	var garbage: Dictionary = Progress.load_status(3)
	expect(str(garbage["status"]) == "unreadable", "garbage JSON reports unreadable")
	expect(int(garbage["data"]["game"]["moves"]) == 0, "unreadable save still gives a fresh run")
	expect(FileAccess.file_exists(_bad_path()), "unreadable save is copied to .bad")
	expect(FileAccess.get_file_as_bytes(_bad_path()) == "{not json".to_utf8_buffer(), ".bad copy has the original bytes")
	_write_raw(JSON.stringify({"version": 99}))
	expect(str(Progress.load_status(3)["status"]) == "unreadable", "wrong version reports unreadable")
	Progress.save(Progress.fresh(3))
	var whole: String = FileAccess.get_file_as_string(Progress.FILE_PATH)
	_write_raw(whole.substr(0, whole.length() / 2))
	var cut: Dictionary = Progress.load_status(3)
	expect(str(cut["status"]) == "unreadable", "truncated save reports unreadable")
	expect(FileAccess.get_file_as_string(_bad_path()) == whole.substr(0, whole.length() / 2), ".bad copy of a truncated save keeps its bytes")
	_cleanup()
	var good: Dictionary = Progress.fresh(3)
	good["best_score"] = 42
	expect(Progress.save(good), "good save written for status check")
	var kept: Dictionary = Progress.load_status(3)
	expect(str(kept["status"]) == "ok", "a good save reports ok")
	expect(int(kept["data"]["best_score"]) == 42, "a good save keeps its best score")
	expect(not FileAccess.file_exists(_bad_path()), "a good save leaves no .bad copy")
	_cleanup()
	print("Progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
