extends SceneTree
## Save, load, validation, migration and resume checks for The Second Arrow.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/second_arrow_rules.gd")
const Stages = preload("res://scripts/stages.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_raw(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _check_defaults() -> void:
	var fresh: Dictionary = Progress.fresh()
	expect(fresh["pace"] == Progress.PACE_NORMAL and int(fresh["text_percent"]) == 100, "fresh defaults: normal pace, 100 percent text")
	expect(not bool(fresh["reduce_motion"]) and not bool(fresh["seen_intro"]), "fresh defaults: motion on, intro not seen")
	expect(fresh.has("high_contrast") and fresh["high_contrast"] == false, "fresh defaults: high contrast off")
	expect(Progress.is_unlocked(fresh, Progress.PACE_NORMAL, 1), "stage 1 is open at the start")
	expect(not Progress.is_unlocked(fresh, Progress.PACE_NORMAL, 2), "stage 2 is locked at the start")
	expect(is_equal_approx(Progress.text_scale(fresh), 1.0), "text scale 1.0 at 100 percent")


func _check_round_trip() -> void:
	var data: Dictionary = Progress.fresh()
	data = Progress.with_pace(data, Progress.PACE_SLOW)
	expect(data["pace"] == Progress.PACE_SLOW, "slow pace is stored")
	expect(Progress.with_pace(data, "turbo")["pace"] == Progress.PACE_NORMAL, "unknown pace becomes normal")
	data = Progress.with_settings(data, 150, true)
	expect(int(data["text_percent"]) == 150 and bool(data["reduce_motion"]), "settings are stored")
	expect(is_equal_approx(Progress.text_scale(data), 1.5), "150 percent is a 1.5 scale")
	expect(Progress.with_settings(data, 200, false)["text_percent"] == 100, "unknown text size becomes 100 percent")
	expect(not bool(data["high_contrast"]), "high contrast stays off through other settings")
	data = Progress.with_high_contrast(data, true)
	expect(bool(data["high_contrast"]), "high contrast is stored as on")
	expect(bool(Progress.with_settings(data, 125, false)["high_contrast"]),
		"changing text size keeps high contrast")
	data = Progress.with_intro_seen(data)
	data = Progress.with_result(data, Progress.PACE_SLOW, 1, true)
	data = Progress.with_result(data, Progress.PACE_SLOW, 2, false)
	expect(int(data["runs"]) == 2 and int(data["wins"]) == 1, "run and win counts accumulate")
	expect(Progress.is_unlocked(data, Progress.PACE_SLOW, 2), "winning stage 1 opens stage 2 at the same pace")
	expect(not Progress.is_unlocked(data, Progress.PACE_NORMAL, 2), "a Slow win does not open Normal stages")
	expect(Progress.losses_for(data, Progress.PACE_SLOW, 2) == 1, "a loss is counted for that stage and pace")
	expect(Progress.losses_for(data, Progress.PACE_SLOW, 1) == 0, "a win has no losses")
	expect(Progress.save(data), "save succeeds")
	expect(FileAccess.file_exists(Progress.FILE_PATH), "save file exists")
	var loaded: Dictionary = Progress.load_saved()
	expect(loaded == Progress.validated(data), "round trip restores the saved progress")
	expect(bool(loaded["seen_intro"]) and loaded["won"][Progress.PACE_SLOW] == [1], "won stages and intro survive a reload")
	expect(bool(loaded["high_contrast"]), "high contrast on survives a reload")


func _check_corruption() -> void:
	var fresh: Dictionary = Progress.fresh()
	_write_raw(Progress.FILE_PATH, "{ this is not json")
	expect(Progress.load_saved() == fresh, "corrupt JSON falls back to fresh")
	_write_raw(Progress.FILE_PATH, "[1, 2, 3]")
	expect(Progress.load_saved() == fresh, "wrong top-level type falls back to fresh")
	_write_raw(Progress.FILE_PATH, JSON.stringify({"version": 9, "pace": "slow", "runs": 1, "wins": 0}))
	expect(Progress.load_saved() == fresh, "unknown version falls back to fresh")
	expect(Progress.validated("nonsense") == fresh, "non-dictionary input falls back to fresh")
	expect(Progress.validated({}) == fresh, "empty dictionary falls back to fresh")

	var bad_pace: Dictionary = Progress.validated({"version": 2, "pace": "turbo", "runs": 0, "wins": 0})
	expect(bad_pace["pace"] == Progress.PACE_NORMAL, "unknown pace falls back to normal")
	var string_counts: Dictionary = Progress.validated({"version": 2, "pace": "slow", "runs": "many", "wins": 0})
	expect(int(string_counts["runs"]) == 0 and string_counts["pace"] == Progress.PACE_SLOW,
		"string counts reset the counts but keep the valid pace")
	expect(int(Progress.validated({"version": 2, "runs": 1.5, "wins": 0})["runs"]) == 0, "fractional counts reset")
	expect(int(Progress.validated({"version": 2, "runs": 1, "wins": 4})["wins"]) == 0, "more wins than runs resets")
	var wrong_types: Dictionary = Progress.validated({"version": 2, "text_percent": 7, "reduce_motion": "yes",
		"seen_intro": 1})
	expect(int(wrong_types["text_percent"]) == 100 and not bool(wrong_types["reduce_motion"])
		and not bool(wrong_types["seen_intro"]), "wrong-typed settings fall back one by one")
	var messy: Dictionary = Progress.validated({"version": 2, "won": {"slow": [1, 1, 0, 99, "x", 2.5, 2]},
		"losses": {"slow:3": 2, "turbo:3": 1, "normal:99": 1, "normal:4": "many", "bad": 1}})
	expect(messy["won"][Progress.PACE_SLOW] == [1, 2], "won list keeps only unique valid stage numbers")
	expect(messy["losses"] == {"slow:3": 2}, "losses keep only valid keys and whole counts")
	var old_save: Dictionary = Progress.validated({"version": 2, "pace": "slow", "reduce_motion": true,
		"text_percent": 125, "runs": 0, "wins": 0})
	expect(not bool(old_save["high_contrast"]), "a save without the high_contrast key loads with it off")
	expect(bool(old_save["reduce_motion"]) and int(old_save["text_percent"]) == 125,
		"a save without the high_contrast key keeps its other settings")
	expect(not bool(Progress.validated({"version": 2, "high_contrast": "yes"})["high_contrast"]),
		"a non-bool high_contrast is coerced to off")
	expect(not bool(Progress.validated({"version": 2, "high_contrast": 1})["high_contrast"]),
		"a numeric high_contrast is coerced to off")
	expect(bool(Progress.validated({"version": 2, "high_contrast": true})["high_contrast"]),
		"a true high_contrast is kept")


func _check_migration() -> void:
	_cleanup()
	_write_raw(Progress.FILE_PATH, JSON.stringify({"version": 1, "pace": "slow", "runs": 3, "wins": 1}))
	var migrated: Dictionary = Progress.load_saved()
	expect(int(migrated["version"]) == Progress.VERSION and migrated["pace"] == Progress.PACE_SLOW,
		"a version 1 save keeps its pace")
	expect(int(migrated["runs"]) == 3 and int(migrated["wins"]) == 1, "a version 1 save keeps its counts")
	expect(Progress.won_count(migrated, Progress.PACE_SLOW) == 0, "a version 1 save has no stage wins yet")
	expect(not bool(migrated["seen_intro"]), "a version 1 save shows the first-run guide once")
	expect(not bool(migrated["high_contrast"]), "a version 1 save loads with high contrast off")
	_cleanup()
	_write_raw(Progress.LEGACY_PATH, JSON.stringify({"version": 1, "pace": "normal", "runs": 0, "wins": 0}))
	expect(Progress.load_saved()["pace"] == Progress.PACE_NORMAL, "the legacy file is read when no new save exists")
	_cleanup()


func _check_resume() -> void:
	var data: Dictionary = Progress.fresh()
	var config: Dictionary = Stages.stage(3)["config"]
	var run: Dictionary = Rules.new_run_with(int(Stages.stage(3)["seed"]), Rules.PACE_NORMAL, config)
	run = Rules.step(run, 2.5)["state"]
	data = Progress.with_run(data, Rules.PACE_NORMAL, 3, run)
	expect(data["resume"] != null, "a playing run can be saved for resume")
	expect(Progress.save(data), "the resumable run saves")
	var loaded: Dictionary = Progress.load_saved()
	expect(loaded["resume"] != null and int(loaded["resume"]["stage"]) == 3
		and loaded["resume"]["pace"] == Rules.PACE_NORMAL, "the saved run comes back with its stage and pace")
	var restored: Dictionary = loaded["resume"]["run"]
	expect(Rules.is_saved_run(restored), "the restored run passes validation")
	expect(absf(float(restored["time"]) - float(run["time"])) < 0.0001, "the restored run keeps its clock")
	var continued: Dictionary = Rules.step(restored, 1.0)
	expect(continued["ok"] and float(continued["state"]["time"]) > float(restored["time"]), "the restored run keeps running")

	var broken: Dictionary = run.duplicate(true)
	broken["arrows"] = [{"id": "x"}]
	expect(Progress.with_run(data, Rules.PACE_NORMAL, 3, broken)["resume"] == null, "a damaged run is not saved")
	var over: Dictionary = run.duplicate(true)
	over["status"] = Rules.STATUS_WON
	expect(Progress.with_run(data, Rules.PACE_NORMAL, 3, over)["resume"] == null, "a finished run is not saved")
	var cleared: Dictionary = Progress.with_result(data, Rules.PACE_NORMAL, 3, false)
	expect(cleared["resume"] == null, "a finished stage clears the saved run")
	_write_raw(Progress.FILE_PATH, JSON.stringify({"version": 2, "resume": {"pace": "normal", "stage": 3,
		"run": {"version": 2, "arrows": "many"}}}))
	expect(Progress.load_saved()["resume"] == null, "a damaged saved run is dropped on load")
	_write_raw(Progress.FILE_PATH, JSON.stringify({"version": 2, "resume": {"pace": "normal", "stage": 99,
		"run": {}}}))
	expect(Progress.load_saved()["resume"] == null, "a saved run for a stage that does not exist is dropped")


func _initialize() -> void:
	_cleanup()
	_check_defaults()
	_check_round_trip()
	_check_corruption()
	_check_migration()
	_check_resume()
	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "the test removes its save file")
	print("The Second Arrow progression: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
