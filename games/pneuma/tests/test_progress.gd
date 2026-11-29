extends SceneTree
## Save round trip, corrupt JSON, wrong types and clearing rules for Pneuma progress.

const Progress = preload("res://scripts/progress.gd")
const Courses = preload("res://scripts/courses.gd")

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
	expect(state["unlocked"] == 1 and state["level"] == 0 and state["pace"] == "normal", "fresh starts at course one, normal pace")
	expect(Progress.load_saved() == Progress.fresh(), "missing file loads fresh")

	var cleared: Dictionary = Progress.record_clear(state, 0)
	expect(cleared["unlocked"] == 2, "clearing course one opens course two")
	expect(state["unlocked"] == 1, "record_clear does not mutate its input")
	var last: Dictionary = Progress.record_clear(Progress.record_clear(cleared, 1), 4)
	expect(last["unlocked"] == Courses.COUNT, "unlock never passes the last course")

	var chosen: Dictionary = Progress.set_level(cleared, 1)
	expect(chosen["level"] == 1, "a unlocked course can be selected")
	expect(Progress.set_level(cleared, 4)["level"] == 0, "a locked course cannot be selected")
	var slow: Dictionary = Progress.set_pace(chosen, "slow")
	expect(slow["pace"] == "slow" and Progress.set_pace(slow, "fast")["pace"] == "slow", "pace accepts only known values")

	expect(Progress.save(slow), "progress saves")
	expect(Progress.load_saved() == Progress.validated(slow), "saved progress round trips")
	expect(Progress.load_saved()["pace"] == "slow", "saved pace is restored")

	_write_raw("{not json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")
	_write_raw("[1, 2, 3]")
	expect(Progress.load_saved() == Progress.fresh(), "an array falls back to fresh")
	_write_raw(JSON.stringify({"version": 1, "unlocked": "3", "level": 0, "pace": "normal"}))
	expect(Progress.load_saved() == Progress.fresh(), "string unlocked falls back to fresh")

	var bad: Dictionary = slow.duplicate(true)
	bad["pace"] = "fast"
	expect(Progress.validated(bad) == Progress.fresh(), "unknown pace falls back to fresh")
	bad = slow.duplicate(true)
	bad["level"] = 1.5
	expect(Progress.validated(bad) == Progress.fresh(), "fractional level falls back to fresh")
	bad = slow.duplicate(true)
	bad["level"] = 3
	bad["unlocked"] = 2
	expect(Progress.validated(bad) == Progress.fresh(), "a locked saved level falls back to fresh")
	bad = slow.duplicate(true)
	bad["version"] = 2
	expect(Progress.validated(bad) == Progress.fresh(), "wrong version falls back to fresh")
	bad = slow.duplicate(true)
	bad["unlocked"] = 99
	expect(Progress.validated(bad) == Progress.fresh(), "out-of-range unlock falls back to fresh")
	expect(Progress.validated(null) == Progress.fresh(), "null falls back to fresh")
	expect(Progress.validated(slow)["level"] == 1, "valid data passes through validation")

	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "test save file is removed")
	print("Pneuma progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)

