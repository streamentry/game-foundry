extends SceneTree
## Ripples progress: round trip, corrupt JSON and wrong types fall back to fresh().

const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _write_raw(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	_cleanup()
	var base: Dictionary = Progress.fresh()
	expect(base["pace"] == "normal" and int(base["last"]) == 0, "fresh has normal pace and first scene")
	expect((base["solved"] as Array).size() == 3, "fresh tracks three scenes")
	expect(Progress.validated(base) == base, "fresh validates to itself")
	expect(Progress.load_saved() == Progress.fresh(), "missing file loads fresh")

	var saved: Dictionary = Progress.fresh()
	saved["pace"] = "slow"
	saved["last"] = 2
	Progress.mark_solved(saved, 1)
	expect(Progress.save(saved), "save writes the progress file")
	var loaded: Dictionary = Progress.load_saved()
	expect(loaded["pace"] == "slow" and int(loaded["last"]) == 2, "round trip keeps pace and last scene")
	expect(loaded["solved"] == [false, true, false], "round trip keeps solved flags")

	_write_raw("{ not json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")

	var wrong: Array = [
		"just a string",
		{"version": "1", "pace": "slow", "last": 0, "solved": [false, false, false]},
		{"version": 1, "pace": "fast", "last": 0, "solved": [false, false, false]},
		{"version": 1, "pace": "slow", "last": 7, "solved": [false, false, false]},
		{"version": 1, "pace": "slow", "last": 0.5, "solved": [false, false, false]},
		{"version": 1, "pace": "slow", "last": 0, "solved": [false, false]},
		{"version": 1, "pace": "slow", "last": 0, "solved": [false, "yes", false]},
		{"version": 1, "pace": "slow", "last": 0},
	]
	for raw in wrong:
		_write_raw(JSON.stringify(raw))
		expect(Progress.load_saved() == Progress.fresh(), "wrong type falls back: %s" % JSON.stringify(raw))

	Progress.mark_solved(saved, 9)
	expect((saved["solved"] as Array).size() == 3 and saved["solved"][1] == true,
		"mark_solved ignores out-of-range scenes")
	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "test cleans up the save file")
	print("Ripples progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
