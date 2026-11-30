extends SceneTree
## Ripples progress: round trip, corrupt JSON, wrong types, old (version 1) saves,
## future versions, resume by replay, unlock-on-solve, hint thresholds and pace.

const Progress = preload("res://scripts/progress.gd")
const Scenes = preload("res://scripts/karma_scenarios.gd")
const Rules = preload("res://scripts/karma_rules.gd")
const Hints = preload("res://scripts/hints.gd")
const Copy = preload("res://scripts/copy.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _write_raw(text: String, path: String = Progress.FILE_PATH) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _cleanup() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		if f.begins_with("karma_ripples"):
			dir.remove(f)


func _initialize() -> void:
	_cleanup()
	_check_fresh_and_round_trip()
	_check_corruption_and_wrong_types()
	_check_old_and_future_versions()
	_check_resume_by_replay()
	_check_unlock_and_fails()
	_check_hints()
	_check_pace_never_stricter()
	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "test cleans up the save file")
	print("Ripples progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_fresh_and_round_trip() -> void:
	var base: Dictionary = Progress.fresh()
	expect(base["pace"] == "normal" and int(base["last"]) == 0, "fresh has normal pace and first scene")
	expect(int(base["text_scale"]) == 100 and not bool(base["reduce_motion"]), "fresh has 100% text and motion on")
	expect(not bool(base["intro_seen"]), "fresh has not seen the intro")
	expect((base["solved"] as Array).size() == Scenes.COUNT, "fresh tracks every scene")
	expect((base["fails"] as Array).size() == Scenes.COUNT, "fresh counts fails for every scene")
	expect(Progress.validated(base) == base, "fresh validates to itself")
	expect(Progress.load_saved() == Progress.fresh(), "missing file loads fresh")

	var saved: Dictionary = Progress.fresh()
	saved["pace"] = "slow"
	saved["last"] = 5
	saved["text_scale"] = 150
	saved["reduce_motion"] = true
	saved["intro_seen"] = true
	Progress.mark_solved(saved, 1)
	Progress.record_fail(saved, 2)
	saved["run"] = {"scene": 5, "placed": true, "villager": "mara", "kind": "hold_door",
		"intention_tick": 4, "tick": 10}
	expect(Progress.save(saved), "save writes the progress file")
	var loaded: Dictionary = Progress.load_saved()
	expect(loaded["pace"] == "slow" and int(loaded["last"]) == 5, "round trip keeps pace and last scene")
	expect(int(loaded["text_scale"]) == 150 and bool(loaded["reduce_motion"]) and bool(loaded["intro_seen"]),
		"round trip keeps text size, motion and intro")
	expect(loaded["solved"][1] == true and loaded["solved"][0] == false, "round trip keeps solved flags")
	expect(int(loaded["fails"][2]) == 1, "round trip keeps fail counts")
	expect(loaded["run"] == saved["run"], "round trip keeps the in-progress run")


func _check_corruption_and_wrong_types() -> void:
	_write_raw("{ not json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")
	var good: Dictionary = Progress.fresh()
	var wrong: Array = [
		"just a string",
		{"version": "2"},
		{"version": 2, "pace": "fast"},
		{"version": 2, "pace": "slow", "text_scale": 110},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": "yes"},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": false, "intro_seen": 1},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": false, "intro_seen": false, "last": 99},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": false, "intro_seen": false,
			"last": 0.5},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": false, "intro_seen": false,
			"last": 0, "solved": [false, "yes"], "fails": good["fails"], "run": {}},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": false, "intro_seen": false,
			"last": 0, "solved": good["solved"], "fails": [-1] + (good["fails"] as Array).slice(1), "run": {}},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": false, "intro_seen": false,
			"last": 0, "solved": good["solved"], "fails": good["fails"], "run": {"scene": 99}},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": false, "intro_seen": false,
			"last": 0, "solved": good["solved"], "fails": good["fails"], "run": {"scene": 0, "placed": true,
			"villager": "mara", "kind": "shout", "intention_tick": 0, "tick": 0}},
		{"version": 2, "pace": "slow", "text_scale": 100, "reduce_motion": false, "intro_seen": false,
			"last": 0, "solved": good["solved"], "fails": good["fails"], "run": "none"},
	]
	for raw in wrong:
		_write_raw(JSON.stringify(raw))
		expect(Progress.load_saved() == Progress.fresh(), "wrong type or range falls back: %s" % JSON.stringify(raw).left(90))


func _check_old_and_future_versions() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	_write_raw(JSON.stringify({"version": 1, "pace": "slow", "last": 2, "solved": [false, true, false]}),
		Progress.LEGACY_PATH)
	var migrated: Dictionary = Progress.load_saved()
	expect(migrated["pace"] == "slow" and int(migrated["last"]) == 2, "version 1 keeps pace and last scene")
	expect(bool(migrated["solved"][1]) and not bool(migrated["solved"][0]), "version 1 keeps solved flags")
	expect(int(migrated["text_scale"]) == 100 and not bool(migrated["reduce_motion"]), "version 1 gets new defaults")
	expect((migrated["solved"] as Array).size() == Scenes.COUNT, "version 1 is widened to every scene")
	var legacy_file := "user://karma_ripples_v1.json"
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_file))
	expect(Progress.load_saved() == Progress.fresh(), "no legacy file and no v2 file loads fresh")
	_write_raw(JSON.stringify({"version": 1, "pace": "slow", "last": 9, "solved": [true, true, true]}),
		Progress.LEGACY_PATH)
	expect(Progress.load_saved() == Progress.fresh(), "version 1 with a bad last scene falls back")
	var future: Dictionary = Progress.fresh()
	future["version"] = 3
	_write_raw(JSON.stringify(future))
	expect(Progress.load_saved() == Progress.fresh(), "a future version falls back to fresh")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(legacy_file))


func _check_resume_by_replay() -> void:
	var placed: Dictionary = Rules.place_intention(Rules.new_scenario(0), "tobin", "hold_insult", 2)
	var direct: Dictionary = placed["state"]
	for _i in range(10):
		direct = Rules.step(direct)
	var run := {"scene": 0, "placed": true, "villager": "tobin", "kind": "hold_insult",
		"intention_tick": 2, "tick": 10}
	var replayed: Dictionary = Progress.replay(run)
	expect(JSON.stringify(replayed) == JSON.stringify(direct), "resume by replay rebuilds the same state")
	expect(int(replayed["tick"]) == 10 and not (replayed["intention"] as Dictionary).is_empty(),
		"resumed run keeps tick and intention")
	expect(Progress.replay({}).is_empty(), "no saved run means no state to resume")


func _check_unlock_and_fails() -> void:
	var data: Dictionary = Progress.fresh()
	expect(Progress.is_unlocked(data, 0), "the first scene is always open")
	expect(not Progress.is_unlocked(data, 1), "the second scene waits for the first to be solved")
	Progress.mark_solved(data, 0)
	expect(Progress.is_unlocked(data, 1) and not Progress.is_unlocked(data, 2), "solving one opens the next only")
	expect(not Progress.is_unlocked(data, Scenes.COUNT), "out-of-range scenes are locked")
	Progress.record_fail(data, 5)
	Progress.record_fail(data, 5)
	expect(int(data["fails"][5]) == 2, "fails count unsolved runs")
	Progress.mark_solved(data, 5)
	Progress.record_fail(data, 5)
	expect(int(data["fails"][5]) == 2, "fails stop counting once solved")
	for _i in range(200):
		Progress.record_fail(data, 6)
	expect(int(data["fails"][6]) == Progress.MAX_FAILS, "fails are capped")


func _check_hints() -> void:
	expect(Hints.hint_for(0) == "" and Hints.hint_for(2) == "", "no hint before three unsolved runs")
	expect(Hints.hint_for(3) == Copy.HINT_FIRST, "the first hint after three unsolved runs is a question")
	expect(Hints.hint_for(5) == Copy.HINT_FIRST, "the question hint stays until the plainer one")
	expect(Hints.hint_for(6) == Copy.HINT_PLAIN, "a plainer hint after six unsolved runs")
	expect(Copy.HINT_FIRST.ends_with("?"), "the first hint is a question")


func _check_pace_never_stricter() -> void:
	expect(Progress.PACES.size() == 2, "two pace settings")
	expect(Progress.tick_seconds("slow") >= Progress.tick_seconds("normal"),
		"slow pace never gives less time per tick than normal")
	expect(Progress.tick_seconds("normal") == Rules.TICK_SECONDS, "normal pace is the rules' tick")
	expect(Progress.TEXT_SCALES == [100, 125, 150], "text sizes are 100, 125 and 150 percent")
