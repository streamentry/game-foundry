extends SceneTree
## Progress checks: round trip, unlock and fail counts, corrupt and wrong-typed
## saves, version 1 migration, settings defaults, and resuming a course in flight.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/breath_rules.gd")
const Courses = preload("res://scripts/courses.gd")
const Policies = preload("res://tests/flight_policies.gd")

const DT: float = 1.0 / 60.0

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


func _write_data(data: Dictionary) -> void:
	_write_raw(JSON.stringify(data))


func _initialize() -> void:
	_cleanup()
	_check_defaults()
	_check_progress_rules()
	_check_round_trip()
	_check_corruption()
	_check_wrong_types()
	_check_v1_migration()
	_check_resume()
	_check_bad_runs()
	_check_calm_and_haptics()
	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "test save file is removed")
	print("Pneuma progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_defaults() -> void:
	var state: Dictionary = Progress.fresh()
	expect(state["unlocked"] == 1 and state["level"] == 0 and state["pace"] == "normal", "fresh starts at course one, normal pace")
	expect(state["text_scale"] == 100 and state["reduce_motion"] == false and state["intro_seen"] == false, "fresh has default settings")
	expect((state["fails"] as Array).size() == Courses.COUNT and state["run"] == null, "fresh has a fail count per course and no run")
	expect(Progress.load_saved() == Progress.fresh(), "missing file loads fresh")


func _check_progress_rules() -> void:
	var state: Dictionary = Progress.fresh()
	var cleared: Dictionary = Progress.record_clear(state, 0)
	expect(cleared["unlocked"] == 2, "clearing course one opens course two")
	expect(state["unlocked"] == 1, "record_clear does not mutate its input")
	var last: Dictionary = Progress.record_clear(Progress.record_clear(cleared, 1), 4)
	expect(int(last["unlocked"]) == 5 or int(last["unlocked"]) <= Courses.COUNT, "unlock never passes the last course")
	var far: Dictionary = Progress.fresh()
	for level in range(Courses.COUNT):
		far = Progress.record_clear(far, level)
	expect(int(far["unlocked"]) == Courses.COUNT, "every course can be unlocked and the count stops there")
	var chosen: Dictionary = Progress.set_level(cleared, 1)
	expect(chosen["level"] == 1, "an unlocked course can be selected")
	expect(Progress.set_level(cleared, 4)["level"] == 0, "a locked course cannot be selected")
	var crashed: Dictionary = Progress.record_crash(state, 0)
	crashed = Progress.record_crash(crashed, 0)
	expect(crashed["fails"][0] == 2 and state["fails"][0] == 0, "each lost run adds one to that course")
	expect(Progress.record_clear(crashed, 0)["fails"][0] == 0, "clearing a course resets its fail count")
	var slow: Dictionary = Progress.set_pace(chosen, "slow")
	expect(slow["pace"] == "slow" and Progress.set_pace(slow, "fast")["pace"] == "slow", "pace accepts only known values")
	expect(Progress.set_text_scale(state, 133)["text_scale"] == 100 and Progress.set_text_scale(state, 150)["text_scale"] == 150, "text size accepts 100, 125 or 150 only")
	expect(Progress.set_reduce_motion(state, true)["reduce_motion"] == true, "reduce motion can be turned on")
	expect(Progress.mark_intro_seen(state)["intro_seen"] == true, "intro can be marked seen")


func _check_round_trip() -> void:
	var state: Dictionary = Progress.record_clear(Progress.fresh(), 0)
	state = Progress.set_level(state, 1)
	state = Progress.set_pace(state, "slow")
	state = Progress.set_text_scale(state, 125)
	state = Progress.set_reduce_motion(state, true)
	state = Progress.record_crash(state, 1)
	state = Progress.mark_intro_seen(state)
	expect(Progress.save(state), "progress saves")
	expect(Progress.load_saved() == Progress.validated(state), "saved progress round trips")
	var loaded: Dictionary = Progress.load_saved()
	expect(loaded["pace"] == "slow" and loaded["text_scale"] == 125 and loaded["reduce_motion"] == true, "settings survive a restart")
	expect(loaded["fails"][1] == 1 and loaded["intro_seen"] == true, "fail counts and intro flag survive a restart")
	expect(Progress.text_scale_factor(loaded) == 1.25, "text scale factor is 1.25 at 125 percent")


func _check_corruption() -> void:
	_write_raw("{not json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")
	_write_raw("[1, 2, 3]")
	expect(Progress.load_saved() == Progress.fresh(), "an array falls back to fresh")
	_write_raw("")
	expect(Progress.load_saved() == Progress.fresh(), "an empty file falls back to fresh")
	_write_data({"version": 3, "unlocked": 2, "level": 1, "pace": "slow"})
	expect(Progress.load_saved() == Progress.fresh(), "an unknown future version falls back to fresh")
	expect(Progress.validated(null) == Progress.fresh(), "null falls back to fresh")
	expect(Progress.validated("progress") == Progress.fresh(), "a string falls back to fresh")


func _check_wrong_types() -> void:
	var good: Dictionary = Progress.fresh()
	good["unlocked"] = 2
	good["level"] = 1
	var bad: Dictionary = good.duplicate(true)
	bad["unlocked"] = "3"
	expect(Progress.validated(bad) == Progress.fresh(), "string unlocked falls back to fresh")
	bad = good.duplicate(true)
	bad["pace"] = "fast"
	expect(Progress.validated(bad) == Progress.fresh(), "unknown pace falls back to fresh")
	bad = good.duplicate(true)
	bad["level"] = 1.5
	expect(Progress.validated(bad) == Progress.fresh(), "fractional level falls back to fresh")
	bad = good.duplicate(true)
	bad["level"] = 3
	expect(Progress.validated(bad) == Progress.fresh(), "a locked saved level falls back to fresh")
	bad = good.duplicate(true)
	bad["unlocked"] = 99
	expect(Progress.validated(bad) == Progress.fresh(), "out-of-range unlock falls back to fresh")
	bad = good.duplicate(true)
	bad["text_scale"] = "big"
	bad["reduce_motion"] = "yes"
	bad["intro_seen"] = 1
	bad["fails"] = "many"
	var out: Dictionary = Progress.validated(bad)
	expect(out["unlocked"] == 2 and out["level"] == 1, "progress survives bad settings")
	expect(out["text_scale"] == 100 and out["reduce_motion"] == false and out["intro_seen"] == false, "bad settings take their defaults")
	expect((out["fails"] as Array).size() == Courses.COUNT and int(out["fails"][0]) == 0, "bad fail counts take zeros")
	bad = good.duplicate(true)
	bad["fails"] = [1, -4, "x"]
	expect(Progress.validated(bad)["fails"][0] == 0, "a fail list of the wrong length is replaced")


func _check_v1_migration() -> void:
	_write_data({"version": 1, "unlocked": 3, "level": 2, "pace": "slow"})
	var migrated: Dictionary = Progress.load_saved()
	expect(migrated["version"] == Progress.VERSION, "version 1 saves load as the current version")
	expect(migrated["unlocked"] == 3 and migrated["level"] == 2 and migrated["pace"] == "slow", "version 1 progress carries over")
	expect(migrated["text_scale"] == 100 and migrated["reduce_motion"] == false and migrated["run"] == null, "version 1 settings and run take defaults")
	_write_data({"version": 1, "unlocked": 2, "level": 5, "pace": "normal"})
	expect(Progress.load_saved() == Progress.fresh(), "a version 1 save with a locked level falls back to fresh")
	_write_data({"version": 1, "unlocked": 2, "level": 0})
	expect(Progress.load_saved() == Progress.fresh(), "a version 1 save missing its pace falls back to fresh")


func _check_resume() -> void:
	var course: Dictionary = Rules.new_course(2)
	var flight: Dictionary = Rules.new_flight(course, "slow", 7)
	var real_t: float = 0.0
	for i in range(200):
		flight = Rules.step(flight, DT, Policies.steady(real_t * 0.75, 1.0, 3.0))["state"]
		real_t += DT
	expect(Rules.passed_gates(flight) >= 0 and flight["status"] == "flying", "a run is still flying when saved")
	var run: Variant = Progress.run_from_flight(flight)
	expect(run != null, "a flying run can be saved")
	var state: Dictionary = Progress.record_clear(Progress.record_clear(Progress.fresh(), 0), 1)
	state = Progress.set_pace(Progress.set_level(state, 2), "slow")
	state = Progress.set_run(state, run)
	expect(Progress.save(state), "a run saves with progress")
	var loaded: Dictionary = Progress.load_saved()
	var restored: Dictionary = Progress.restore_flight(loaded["run"])
	expect(not restored.is_empty(), "the saved run restores")
	expect(absf(float(restored["y"]) - float(flight["y"])) < 0.0001 and float(restored["x"]) == float(flight["x"]), "the restored kite is where it was")
	expect(restored["status"] == "flying" and restored["holding"] == false, "a restored run waits, not holding")
	var a: Dictionary = flight
	var b: Dictionary = restored
	for i in range(120):
		a = Rules.step(a, DT, i % 90 < 30)["state"]
		b = Rules.step(b, DT, i % 90 < 30)["state"]
	expect(absf(float(a["y"]) - float(b["y"])) < 0.0001 and a["status"] == b["status"], "a resumed run continues exactly as the original")


func _check_bad_runs() -> void:
	var flight: Dictionary = Rules.new_flight(Rules.new_course(1), "normal", 3)
	expect(Progress.run_from_flight(flight) == null, "a run that has not started is not saved")
	var moved: Dictionary = flight
	for i in range(60):
		moved = Rules.step(moved, DT, true)["state"]
	var good: Dictionary = Progress.run_from_flight(moved)
	var bad: Dictionary = good.duplicate(true)
	bad["x"] = 99999.0
	var state: Dictionary = Progress.fresh()
	state["run"] = bad
	expect(Progress.validated(state)["run"] == null, "a run past the end of its course is dropped, progress kept")
	bad = good.duplicate(true)
	bad["level"] = 4
	state["run"] = bad
	expect(Progress.validated(state)["run"] == null, "a run for another course is dropped")
	bad = good.duplicate(true)
	bad["turbulence"] = 4.0
	state["run"] = bad
	expect(Progress.validated(state)["run"] == null, "a run with out-of-range air is dropped")
	bad = good.duplicate(true)
	bad["pace"] = "fast"
	state["run"] = bad
	expect(Progress.validated(state)["run"] == null, "a run with an unknown pace is dropped")
	expect(Progress.restore_flight(null).is_empty() and Progress.restore_flight("run").is_empty(), "no run restores to nothing")
	expect(Progress.validated(state)["unlocked"] == 1, "a bad run never costs course progress")


func _check_calm_and_haptics() -> void:
	_write_data({"version": 2, "unlocked": 2, "level": 1, "pace": "normal"})
	var old: Dictionary = Progress.load_saved()
	var all_unset: bool = true
	for value in old["calm_best"]:
		if value != -1:
			all_unset = false
	expect((old["calm_best"] as Array).size() == Courses.COUNT and all_unset, "an old save without calm records loads with none")
	expect(old["haptics"] == true, "an old save without haptics loads with haptics on")
	_write_data({"version": 2, "unlocked": 2, "level": 1, "pace": "normal", "calm_best": [5, 6]})
	expect(Progress.load_saved()["calm_best"] == Progress.fresh()["calm_best"], "a calm record list of the wrong size is replaced")
	var records: Array = []
	for i in range(Courses.COUNT):
		records.append(-1)
	records[0] = 101
	records[1] = "x"
	records[2] = 3.5
	records[3] = 40
	records[4] = 0
	_write_data({"version": 2, "unlocked": 2, "level": 1, "pace": "normal", "calm_best": records})
	var kept: Array = Progress.load_saved()["calm_best"]
	expect(kept[0] == -1 and kept[1] == -1 and kept[2] == -1, "calm records of 101, text and 3.5 are dropped one by one")
	expect(kept[3] == 40 and kept[4] == 0, "valid calm records beside bad ones are kept")
	_write_data({"version": 2, "unlocked": 2, "level": 1, "pace": "normal", "haptics": "no"})
	expect(Progress.load_saved()["haptics"] == true, "a haptics value that is not a bool is on")
	var state: Dictionary = Progress.set_haptics(Progress.record_clear(Progress.fresh(), 0, 33), false)
	expect(Progress.save(state), "calm records and haptics save")
	var loaded: Dictionary = Progress.load_saved()
	expect(loaded["haptics"] == false, "haptics off survives a restart")
	expect(loaded["calm_best"][0] == 33 and loaded["calm_best"] == Progress.validated(state)["calm_best"], "calm records survive a restart")
