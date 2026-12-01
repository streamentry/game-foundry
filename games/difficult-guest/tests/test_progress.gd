extends SceneTree
## Save file checks: round trip, corruption, wrong types, the version 1 migration,
## mid-visit resume and settings that fall back to defaults.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/guest_rules.gd")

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


func _write(text: String) -> void:
	var file := FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _initialize() -> void:
	_cleanup()
	var fresh: Dictionary = Progress.fresh()
	expect(int(fresh["version"]) == Progress.VERSION and int(fresh["night"]) == 1, "fresh save starts at night one")
	expect(Dictionary(fresh["revealed"]).is_empty() and fresh["run"] == null, "fresh save has no reveals and no run")
	expect(fresh["pace"] == "normal" and int(fresh["text_percent"]) == 100 and not bool(fresh["reduce_motion"]), "fresh settings are the defaults")
	expect(not bool(fresh["seen_intro"]), "the first-run overlay has not been seen yet")

	var run_state: Dictionary = Rules.new_night(2, {"tomas": true}, {"corin": "stormed"}, 1)
	run_state = Rules.choose(run_state, _first_listen(run_state))["state"]
	run_state = Rules.pour_tea(run_state)["state"]
	var data: Dictionary = {
		"version": 2, "revealed": {"tomas": true, "bea": true, "ghost": true},
		"memory": {"corin": "stormed", "harlan": "left", "nobody": "revealed"},
		"streak": 2, "night": 2, "nights_done": 1, "pace": "slow", "text_percent": 150,
		"reduce_motion": true, "seen_intro": true, "run": Rules.snapshot(run_state),
	}
	expect(Progress.save(data), "save succeeds")
	var loaded: Dictionary = Progress.load_saved()
	expect(int(loaded["night"]) == 2 and int(loaded["nights_done"]) == 1 and loaded["pace"] == "slow", "round trip keeps night and pace")
	expect(int(loaded["text_percent"]) == 150 and bool(loaded["reduce_motion"]) and bool(loaded["seen_intro"]), "round trip keeps settings")
	expect(int(loaded["streak"]) == 2, "round trip keeps the early-exit streak")
	var revealed: Dictionary = loaded["revealed"]
	expect(bool(revealed.get("tomas", false)) and not revealed.has("ghost"), "unknown guests are dropped from reveals")
	var memory: Dictionary = loaded["memory"]
	expect(memory.get("corin") == "stormed" and memory.get("harlan") == "left" and not memory.has("nobody"), "memory keeps known guests and known outcomes only")
	expect(not FileAccess.file_exists(Progress.FILE_PATH + ".tmp"), "temporary file is renamed away")

	var back: Dictionary = Rules.resume(loaded["run"], loaded["revealed"], loaded["memory"], int(loaded["streak"]))
	expect(bool(back["ok"]), "a saved mid-visit run resumes after a restart")
	expect(Rules.options(back["state"]) == Rules.options(run_state), "the resumed visit offers the same replies")
	expect(int(back["state"]["calm"]) == 1 and int(back["state"]["openness"]) == int(run_state["openness"]), "the resumed visit keeps tea and openness")
	expect(Rules.visible_text(back["state"]) == Rules.says(back["state"]), "a resumed line shows in full")

	_write("{not json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to fresh")
	_write("[1, 2, 3]")
	expect(Progress.load_saved() == Progress.fresh(), "wrong top-level type falls back")
	_write(JSON.stringify({"version": 3, "revealed": {}}))
	expect(Progress.load_saved() == Progress.fresh(), "a future version falls back")
	_write(JSON.stringify({"revealed": {}}))
	expect(Progress.load_saved() == Progress.fresh(), "missing version falls back")
	_write(JSON.stringify({"version": 2, "revealed": [], "night": 1, "pace": "normal"}))
	expect(Progress.load_saved() == Progress.fresh(), "revealed stored as an array falls back")

	_write(JSON.stringify({"version": 2, "night": "2", "text_percent": 150, "pace": "normal"}))
	var typed: Dictionary = Progress.load_saved()
	expect(int(typed["night"]) == 1 and int(typed["text_percent"]) == 150, "a text night falls back alone, other fields survive")
	_write(JSON.stringify({"version": 2, "night": 9, "text_percent": 130, "reduce_motion": "yes", "pace": "fast"}))
	var out_of_range: Dictionary = Progress.load_saved()
	expect(int(out_of_range["night"]) == 1 and int(out_of_range["text_percent"]) == 100, "out-of-range night and text size fall back")
	expect(not bool(out_of_range["reduce_motion"]) and out_of_range["pace"] == "normal", "a string motion flag and an unknown pace fall back")
	_write(JSON.stringify({"version": 2, "night": 1, "run": {"night": 1, "index": 0, "phase": "talking", "node": "open", "openness": "zero"}}))
	expect(Progress.load_saved()["run"] == null, "a run with wrong types is dropped")
	_write(JSON.stringify({"version": 2, "night": 1, "run": {"night": 1, "index": 0, "phase": "other", "node": "open", "openness": 0, "beats": 0, "calm": 0, "outcome": "", "tea": 0, "note": "", "ledger": []}}))
	expect(Progress.load_saved()["run"] == null, "a run with an unknown phase is dropped")

	_write(JSON.stringify({"version": 1, "revealed": {"tomas": true, "bea": true}, "nights": 2, "pace": "slow"}))
	var old: Dictionary = Progress.load_saved()
	expect(int(old["version"]) == 2 and int(old["nights_done"]) == 2 and int(old["night"]) == 3, "a version 1 save keeps its nights and unlocks night three")
	expect(old["pace"] == "slow" and bool(old["revealed"].get("tomas", false)), "a version 1 save keeps pace and reveals")
	expect(old["run"] == null and Dictionary(old["memory"]).is_empty(), "a version 1 save starts with no run and no memory")
	_write(JSON.stringify({"version": 1, "revealed": {}, "nights": "3", "pace": "normal"}))
	expect(int(Progress.load_saved()["nights_done"]) == 0, "a version 1 save with text nights falls back to zero")

	_check_last_reply()
	_cleanup()
	print("Difficult Guest progression: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _reply_of(saved: Dictionary) -> String:
	var run: Variant = saved.get("run")
	if typeof(run) != TYPE_DICTIONARY:
		return "<no run>"
	return String(Dictionary(run).get("last_reply", "<missing>"))


func _check_last_reply() -> void:
	var base_run: Dictionary = {"night": 1, "index": 0, "phase": "talking", "node": "open", "openness": 0,
		"beats": 0, "calm": 0, "outcome": "", "tea": 0, "note": "", "ledger": []}

	_write(JSON.stringify({"version": 2, "night": 1, "run": base_run}))
	expect(_reply_of(Progress.load_saved()) == "", "an old version 2 run without the echo still loads")

	var wrong_type: Dictionary = base_run.duplicate(true)
	wrong_type["last_reply"] = 12
	_write(JSON.stringify({"version": 2, "night": 1, "run": wrong_type}))
	expect(_reply_of(Progress.load_saved()) == "", "a non-text echo falls back to empty and keeps the run")

	var long_run: Dictionary = base_run.duplicate(true)
	long_run["last_reply"] = "x".repeat(500)
	_write(JSON.stringify({"version": 2, "night": 1, "run": long_run}))
	expect(_reply_of(Progress.load_saved()).length() == Progress.MAX_REPLY, "a long echo is capped at 400 characters")

	var saved_run: Dictionary = base_run.duplicate(true)
	saved_run["last_reply"] = "Tell me more about the tea"
	var data: Dictionary = Progress.fresh()
	data["run"] = saved_run
	expect(Progress.save(data), "save with an echo succeeds")
	expect(_reply_of(Progress.load_saved()) == "Tell me more about the tea", "the echo survives a save and load")

	var fresh_run: Dictionary = Rules.new_night(1)
	fresh_run = Rules.choose(fresh_run, _first_listen(fresh_run))["state"]
	var round: Dictionary = Progress.fresh()
	round["run"] = Rules.snapshot(fresh_run)
	expect(Progress.save(round), "save with a real snapshot succeeds")
	expect(_reply_of(Progress.load_saved()) == String(fresh_run["last_reply"]) and not String(fresh_run["last_reply"]).is_empty(),
		"a real visit's echo round trips through the save file")


func _first_listen(state: Dictionary) -> String:
	for raw in Rules.options(state):
		if String(raw["kind"]) == "listen":
			return String(raw["id"])
	return ""
