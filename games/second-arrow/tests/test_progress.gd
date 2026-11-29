extends SceneTree
## Save and load checks for The Second Arrow.

const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _write_raw(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _initialize() -> void:
	_cleanup()
	var state: Dictionary = Progress.fresh()
	expect(state["pace"] == Progress.PACE_NORMAL and state["runs"] == 0, "fresh defaults")
	expect(Progress.load_saved() == Progress.fresh(), "missing file loads fresh")

	var chosen: Dictionary = Progress.with_pace(state, Progress.PACE_SLOW)
	expect(chosen["pace"] == Progress.PACE_SLOW, "slow pace is stored")
	expect(Progress.with_pace(state, "turbo")["pace"] == Progress.PACE_NORMAL, "unknown pace becomes normal")
	var finished: Dictionary = Progress.with_result(chosen, true)
	finished = Progress.with_result(finished, false)
	expect(finished["runs"] == 2 and finished["wins"] == 1, "run and win counts accumulate")
	expect(Progress.save(finished), "save succeeds")
	expect(FileAccess.file_exists(Progress.FILE_PATH), "save file exists")
	expect(Progress.load_saved() == finished, "round trip restores exactly")

	_write_raw("{ this is not json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")
	_write_raw("[1, 2, 3]")
	expect(Progress.load_saved() == Progress.fresh(), "wrong top-level type falls back")
	_write_raw(JSON.stringify({"version": 1, "pace": "turbo", "runs": 0, "wins": 0}))
	expect(Progress.load_saved() == Progress.fresh(), "unknown pace falls back")
	_write_raw(JSON.stringify({"version": 1, "pace": "slow", "runs": "many", "wins": 0}))
	expect(Progress.load_saved() == Progress.fresh(), "string counts fall back")
	_write_raw(JSON.stringify({"version": 1, "pace": "slow", "runs": 1.5, "wins": 0}))
	expect(Progress.load_saved() == Progress.fresh(), "fractional counts fall back")
	_write_raw(JSON.stringify({"version": 1, "pace": "slow", "runs": 1, "wins": 4}))
	expect(Progress.load_saved() == Progress.fresh(), "more wins than runs falls back")
	_write_raw(JSON.stringify({"version": 9, "pace": "slow", "runs": 1, "wins": 0}))
	expect(Progress.load_saved() == Progress.fresh(), "unknown version falls back")
	expect(Progress.validated("nonsense") == Progress.fresh(), "non-dictionary input falls back")
	expect(Progress.validated({}) == Progress.fresh(), "empty dictionary falls back")

	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "test cleans up its save file")
	print("The Second Arrow progression: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
