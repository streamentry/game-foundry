extends SceneTree
## Save-file checks: round trip, corrupt JSON and wrong-typed fields fall back to defaults,
## version 1 saves migrate, unlocks follow clears, and a saved run resumes exactly.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/river_rules.gd")
const Stretches = preload("res://scripts/stretches.gd")
const DT: float = 1.0 / 60.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.OLD_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_raw(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	expect(Progress.load_saved() == Progress.fresh(), "a missing file loads the defaults")
	var fresh: Dictionary = Progress.fresh()
	expect(fresh["pace"] == "normal" and fresh["unlocked"] == 1 and fresh["text_percent"] == 100, "defaults are Normal, one stretch open, 100% text")

	var data: Dictionary = Progress.fresh()
	data["pace"] = "slow"
	data["runs"] = 7
	data["wins"] = 2
	data["cleared"] = [0, 1]
	data["losses"] = {"4": 3}
	data["text_percent"] = 125
	data["reduce_motion"] = true
	data["onboarded"] = true
	expect(Progress.save(data), "save succeeds")
	var restored: Dictionary = Progress.load_saved()
	expect(restored["pace"] == "slow" and restored["runs"] == 7 and restored["wins"] == 2, "pace and counts survive the round trip")
	expect(restored["cleared"] == [0, 1], "cleared stretches survive the round trip")
	expect(restored["losses"] == {"4": 3}, "loss counts survive the round trip")
	expect(restored["text_percent"] == 125 and restored["reduce_motion"] and restored["onboarded"], "settings survive the round trip")
	expect(restored["unlocked"] == 3, "clearing stretches 1 and 2 opens stretch 3")
	expect(restored == Progress.validated(data), "round trip matches validated input")

	_write_raw(Progress.FILE_PATH, "{not json at all")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to the defaults")
	_write_raw(Progress.FILE_PATH, "[1, 2, 3]")
	expect(Progress.load_saved() == Progress.fresh(), "a JSON array falls back to the defaults")

	var wrong: Dictionary = Progress.validated({"pace": 5, "stretch": "two", "runs": "many", "text_percent": 90,
		"reduce_motion": "yes", "onboarded": 1, "cleared": "none", "losses": [], "wins": -2})
	expect(wrong["pace"] == "normal" and wrong["stretch"] == 0 and wrong["runs"] == 0, "wrong-typed pace, stretch and runs fall back")
	expect(wrong["text_percent"] == 100 and wrong["reduce_motion"] == false and wrong["onboarded"] == false, "wrong-typed settings fall back")
	expect(wrong["cleared"] == [] and wrong["losses"] == {} and wrong["wins"] == 0, "wrong-typed lists and counts fall back")
	expect(Progress.validated({"stretch": 2.5})["stretch"] == 0, "a fractional stretch index is rejected")
	expect(Progress.validated({"stretch": Stretches.COUNT})["stretch"] == 0, "a stretch index past the last is rejected")
	expect(Progress.validated({"pace": "sprint"})["pace"] == "normal", "an unknown pace is rejected")
	expect(Progress.validated({"losses": {"x": 1, "99": 1, "2": -1}}) ["losses"] == {}, "bad loss keys and counts are dropped")
	expect(Progress.validated(null) == Progress.fresh(), "null input falls back to the defaults")
	expect(Progress.validated("text") == Progress.fresh(), "text input falls back to the defaults")

	# Version 1 saves migrate: pace and counts kept, everything new takes its default.
	_cleanup()
	_write_raw(Progress.OLD_PATH, JSON.stringify({"version": 1, "pace": "slow", "runs": 7, "wins": 2, "best_dist": 412.5}))
	var migrated: Dictionary = Progress.load_saved()
	expect(migrated["pace"] == "slow" and migrated["runs"] == 7 and migrated["wins"] == 2, "a version 1 save keeps pace and counts")
	expect(migrated["unlocked"] == 1 and migrated["onboarded"] == false and migrated["run"] == null, "a version 1 save gets defaults for new fields")
	_cleanup()

	# Resume: a running run saved and reloaded continues exactly where it stopped.
	var live: Dictionary = Rules.new_run(5, "slow")
	for i in range(200):
		live = Rules.step(live, DT, 1 if i % 40 < 20 else -1)["state"]
	var run: Dictionary = Rules.snapshot(live)
	var saved: Dictionary = Progress.fresh()
	saved["run"] = run
	expect(Progress.save(saved), "a run can be saved")
	var reloaded: Dictionary = Progress.load_saved()
	var resumed: Dictionary = Rules.restore(reloaded["run"])
	expect(not resumed.is_empty(), "a saved run restores after a restart")
	expect(resumed == run, "a resumed run matches the run that was saved")
	var step_a: Dictionary = Rules.step(run, DT, 0)["state"]
	var step_b: Dictionary = Rules.step(resumed, DT, 0)["state"]
	expect(step_a == step_b, "a resumed run plays on identically")
	var broken: Dictionary = Progress.fresh()
	broken["run"] = {"index": 5, "pace": "slow", "status": "running"}
	expect(Rules.restore(Progress.validated(broken)["run"]).is_empty(), "a partial saved run is rejected, not played")
	_cleanup()

	# Calmest peak per stretch: optional, whole numbers only, and it round-trips.
	expect(Progress.fresh()["best_peak"] == {}, "a fresh save has no calmest peaks")
	expect(Progress.validated({"stretch": 1})["best_peak"] == {}, "a save without best_peak loads with none")
	var bad_peaks: Dictionary = Progress.validated({"best_peak": {"x": 10, "99": 10, "2": "x", "3": 3.5, "4": -1, "5": 101, "6": 0.0}})
	expect(bad_peaks["best_peak"] == {"6": 0}, "bad best_peak keys and values are dropped, a zero peak is kept")
	expect(Progress.validated({"best_peak": [1, 2]})["best_peak"] == {}, "a non-dictionary best_peak falls back to none")
	var peaks: Dictionary = Progress.fresh()
	peaks["best_peak"] = {"2": 18}
	expect(Progress.save(peaks), "calmest peaks can be saved")
	expect(Progress.load_saved()["best_peak"] == {"2": 18}, "calmest peaks survive the round trip")
	_cleanup()

	print("Empty Boat progression: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
