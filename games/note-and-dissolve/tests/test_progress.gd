extends SceneTree
## Save/load checks: round trip, corrupt JSON and wrong types fall back, version 1
## migration, unlock-on-clear, and resuming an in-progress session exactly.

const Rules = preload("res://scripts/note_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Sessions = preload("res://scripts/sessions.gd")
const Policies = preload("res://tests/policies.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	Progress.delete_all()
	for suffix in [".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _write_raw(path: String, text: String) -> void:
	var file := FileAccess.open(path, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _with_setting(key: String, value: Variant) -> Dictionary:
	var data: Dictionary = Progress.fresh()
	data["settings"][key] = value
	return data


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	_check_defaults()
	_check_round_trip()
	_check_corruption()
	_check_wrong_types()
	_check_high_contrast()
	_check_run_validation()
	_check_v1_migration()
	_check_unlock_on_clear()
	_check_resume_is_exact()
	_cleanup()
	print("Note & Dissolve progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_defaults() -> void:
	var data: Dictionary = Progress.fresh()
	expect(int(data["settings"]["pace"]) == Rules.PACE_SLOW, "fresh data starts at the gentle Slow pace")
	expect(int(data["cleared"]) == 0 and (data["run"] as Dictionary).is_empty(), "fresh data has nothing cleared and no run")
	expect(not bool(data["settings"]["intro_seen"]), "fresh data shows the first-run how-to")
	expect(Progress.load_saved() == Progress.fresh(), "no file loads as fresh data")


func _check_round_trip() -> void:
	var data: Dictionary = Progress.fresh()
	data["settings"]["pace"] = Rules.PACE_NORMAL
	data["settings"]["text_step"] = 2
	data["settings"]["reduce_motion"] = true
	data["settings"]["intro_seen"] = true
	Progress.mark_cleared(data, 4)
	Progress.add_fail(data, 6)
	Progress.add_fail(data, 6)
	expect(Progress.save(data), "progress saves")
	var restored: Dictionary = Progress.load_saved()
	expect(restored == data, "round trip restores every field")
	expect(int(restored["cleared"]) == 5 and Progress.fails_for(restored, 6) == 2, "clears and fails survive a reload")


func _check_corruption() -> void:
	_write_raw(Progress.FILE_PATH, "{not json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")
	_write_raw(Progress.FILE_PATH, "[1, 2, 3]")
	expect(Progress.load_saved() == Progress.fresh(), "wrong top-level type falls back to fresh")
	expect(Progress.validated(null) == Progress.fresh(), "null falls back to fresh")
	expect(Progress.validated({"version": 9}) == Progress.fresh(), "unknown version falls back to fresh")


func _check_wrong_types() -> void:
	expect(Progress.validated(_with_setting("pace", "slow"))["settings"]["pace"] == Rules.PACE_SLOW,
		"string pace falls back to the default")
	expect(Progress.validated(_with_setting("pace", 2))["settings"]["pace"] == Rules.PACE_SLOW,
		"out-of-range pace falls back to the default")
	expect(Progress.validated(_with_setting("pace", 1.5))["settings"]["pace"] == Rules.PACE_SLOW,
		"fractional pace falls back to the default")
	expect(Progress.validated(_with_setting("text_step", 7))["settings"]["text_step"] == 0,
		"text size out of range falls back to 100%")
	expect(Progress.validated(_with_setting("reduce_motion", "yes"))["settings"]["reduce_motion"] == false,
		"non-boolean reduce motion falls back to off")
	expect(Progress.validated(_with_setting("intro_seen", 1))["settings"]["intro_seen"] == false,
		"non-boolean intro flag falls back to unseen")
	var cleared_bad: Dictionary = Progress.fresh()
	cleared_bad["cleared"] = -1
	expect(int(Progress.validated(cleared_bad)["cleared"]) == 0, "negative clears fall back to zero")
	cleared_bad["cleared"] = 2.5
	expect(int(Progress.validated(cleared_bad)["cleared"]) == 0, "fractional clears fall back to zero")
	cleared_bad["cleared"] = "3"
	expect(int(Progress.validated(cleared_bad)["cleared"]) == 0, "string clears fall back to zero")
	var fails_bad: Dictionary = Progress.fresh()
	fails_bad["fails"] = {"abc": 2, "4": -1, "2": "x", "3": 2, "99": 1}
	var cleaned: Dictionary = Progress.validated(fails_bad)["fails"]
	expect(cleaned == {"3": 2}, "only valid session keys with whole positive counts survive")
	var odd: Dictionary = Progress.fresh()
	odd["unexpected"] = "kept out"
	expect(not Progress.validated(odd).has("unexpected"), "unknown keys are dropped")


## Stronger contrast: off by default, saved as true, wrong types fall back, and a save from before the setting existed loads as off.
func _check_high_contrast() -> void:
	expect(bool(Progress.fresh()["settings"]["high_contrast"]) == false, "fresh data starts with stronger contrast off")
	var on: Dictionary = Progress.fresh()
	on["settings"]["high_contrast"] = true
	expect(Progress.save(on), "stronger contrast saves")
	expect(bool(Progress.load_saved()["settings"]["high_contrast"]) == true, "stronger contrast on survives a reload")
	expect(Progress.validated(_with_setting("high_contrast", "yes"))["settings"]["high_contrast"] == false,
		"non-boolean stronger contrast falls back to off")
	var old: Dictionary = Progress.fresh()
	old["settings"].erase("high_contrast")
	_write_raw(Progress.FILE_PATH, JSON.stringify(old))
	expect(bool(Progress.load_saved()["settings"]["high_contrast"]) == false,
		"a version 2 save without the setting loads with stronger contrast off")
	_cleanup()


func _check_run_validation() -> void:
	var params: Dictionary = Sessions.session(2)
	var state: Dictionary = Rules.new_session(params, Rules.PACE_SLOW)
	Rules.step(state, 1.0)
	var good: Dictionary = Progress.run_from_state(2, state)
	var data: Dictionary = Progress.fresh()
	data["run"] = good
	expect(Progress.validated(data)["run"] == good, "a valid in-progress run survives validation")

	var unknown_label: Dictionary = good.duplicate(true)
	if (unknown_label["thoughts"] as Array).is_empty():
		unknown_label["thoughts"] = [{"id": 1, "label": "joy", "gen": 0, "angle": 0.0, "radius": 50.0}]
		unknown_label["next_id"] = 2
	else:
		unknown_label["thoughts"][0]["label"] = "joy"
	data["run"] = unknown_label
	expect((Progress.validated(data)["run"] as Dictionary).is_empty(), "a run with an unknown label is discarded")

	var over: Dictionary = good.duplicate(true)
	over["clutter"] = Rules.CLUTTER_LIMIT
	data["run"] = over
	expect((Progress.validated(data)["run"] as Dictionary).is_empty(), "a run already over is discarded")

	var too_far: Dictionary = good.duplicate(true)
	too_far["next"] = int(params["total"]) + 1
	data["run"] = too_far
	expect((Progress.validated(data)["run"] as Dictionary).is_empty(), "a run that has more arrivals than the session is discarded")

	var wrong_type: Dictionary = good.duplicate(true)
	wrong_type["held"] = "lots"
	data["run"] = wrong_type
	expect((Progress.validated(data)["run"] as Dictionary).is_empty(), "a run with a wrong-typed field is discarded")


func _check_v1_migration() -> void:
	_cleanup()
	var old: Dictionary = {"version": 1, "pace": Rules.PACE_NORMAL, "next_seed": 1004,
		"sessions_started": 3, "sessions_cleared": 2}
	_write_raw(Progress.OLD_PATH, JSON.stringify(old))
	var migrated: Dictionary = Progress.load_saved()
	expect(int(migrated["version"]) == Progress.VERSION, "a version 1 save loads as version 2")
	expect(int(migrated["settings"]["pace"]) == Rules.PACE_NORMAL, "a version 1 save keeps the chosen pace")
	expect(int(migrated["cleared"]) == 0, "a version 1 save restarts the unlock ladder at the first session")
	_cleanup()


func _check_unlock_on_clear() -> void:
	expect(Sessions.is_unlocked(0, 0), "the first session is open on a fresh save")
	expect(not Sessions.is_unlocked(1, 0), "the second session stays locked until the first clears")
	expect(Sessions.is_unlocked(1, 1), "clearing session one opens session two")
	expect(not Sessions.is_unlocked(Sessions.COUNT, Sessions.COUNT), "no session exists past the last one")
	var data: Dictionary = Progress.fresh()
	Progress.mark_cleared(data, 0)
	Progress.mark_cleared(data, 0)
	expect(int(data["cleared"]) == 1, "re-clearing an earlier session does not move the ladder back")
	Progress.mark_cleared(data, Sessions.COUNT - 1)
	expect(int(data["cleared"]) == Sessions.COUNT, "clearing the last session caps the ladder at the session count")


## A session saved mid-play and reloaded continues exactly as if it had never stopped.
func _check_resume_is_exact() -> void:
	var index: int = 27
	var params: Dictionary = Sessions.session(index)
	var live: Dictionary = Rules.new_session(params, Rules.PACE_SLOW)
	var cooldown: float = 0.0
	for i in range(160):
		Rules.step(live, Policies.TICK)
		cooldown -= Policies.TICK
		if cooldown <= 0.0 and not Rules.ring_thoughts(live).is_empty():
			Rules.note(live, String(Rules.ring_thoughts(live)[0]["label"]))
			cooldown = Policies.NOTE_CADENCE
	var data: Dictionary = Progress.fresh()
	data["run"] = Progress.run_from_state(index, live)
	expect(Progress.save(data), "in-progress run saves")
	var reloaded: Dictionary = Progress.load_saved()
	var saved_run: Dictionary = reloaded["run"]
	expect(not saved_run.is_empty(), "the in-progress run is restored from disk")
	var resumed: Dictionary = Rules.resume(Sessions.session(int(saved_run["index"])), int(saved_run["pace"]), saved_run)
	var same: bool = true
	for step in range(200):
		Rules.step(live, Policies.TICK)
		Rules.step(resumed, Policies.TICK)
		if (live["thoughts"] as Array).size() != (resumed["thoughts"] as Array).size():
			same = false
			break
		for k in range((live["thoughts"] as Array).size()):
			var a: Dictionary = live["thoughts"][k]
			var b: Dictionary = resumed["thoughts"][k]
			if absf(float(a["radius"]) - float(b["radius"])) > 0.0001 or String(a["label"]) != String(b["label"]):
				same = false
	expect(same and int(live["clutter"]) == int(resumed["clutter"]), "a resumed session matches the live one step for step")
	expect(int(resumed["next"]) == int(live["next"]) and int(resumed["created"]) == int(live["created"]),
		"resumed counters match the live session")
	_cleanup()
