extends SceneTree
## Save and load checks: round trip, corrupt and wrong-typed files, old-version
## migration, settings defaults, and resuming a room by replaying its log.

const Progress = preload("res://scripts/progress.gd")
const RunLog = preload("res://scripts/run_log.gd")
const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")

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


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	_check_fresh_and_progress()
	_check_round_trip()
	_check_corruption()
	_check_wrong_types()
	_check_settings()
	_check_run_validation()
	_check_legacy_migration()
	_check_resume()
	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "the test cleans up its save file")
	print("Gateless Gate progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_fresh_and_progress() -> void:
	var data: Dictionary = Progress.fresh()
	expect(data["unlocked"] == 0 and data["room"] == 0 and not bool(data["finished"]),
		"a new player starts in the first room, unfinished")
	expect(not bool(data["intro_seen"]), "a new player has not yet seen how to play")
	expect(Progress.load_saved() == Progress.fresh(), "no save file loads as a fresh start")
	Progress.record_solved(data, 0)
	expect(data["unlocked"] == 1, "passing room one unlocks room two")
	Progress.set_room(data, 9)
	expect(data["room"] == 1, "room selection cannot pass the unlocked room")
	for index in range(1, RoomData.count()):
		Progress.record_solved(data, index)
	expect(bool(data["finished"]) and int(data["unlocked"]) == RoomData.count() - 1,
		"passing the last room marks the gate finished without a phantom room")


func _check_round_trip() -> void:
	var data: Dictionary = Progress.fresh()
	Progress.record_solved(data, 0)
	Progress.set_room(data, 1)
	data["intro_seen"] = true
	data["settings"] = {"gentle": true, "text": 125, "reduce_motion": true}
	data["run"] = {"room": 1, "log": [["pace", true], ["act", "down"], ["t", 2.5], ["hint"]]}
	expect(Progress.save(data), "progress saves to user storage")
	var restored: Dictionary = Progress.load_saved()
	expect(restored == data, "round trip restores progress, settings and the run")
	expect(bool(restored["intro_seen"]), "the first-run flag survives a reload")
	expect(int(restored["settings"]["text"]) == 125 and bool(restored["settings"]["gentle"]),
		"settings survive a reload")


func _check_corruption() -> void:
	_write_raw(Progress.FILE_PATH, "{not valid json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to a fresh start")
	expect(Progress.validated("not a dictionary") == Progress.fresh(), "a non-dictionary falls back")
	expect(Progress.validated({"version": 2}) == Progress.fresh(), "missing fields fall back")
	_write_raw(Progress.FILE_PATH, JSON.stringify({"version": 9, "unlocked": 3, "room": 1, "finished": false}))
	expect(Progress.load_saved() == Progress.fresh(), "an unknown save version falls back")


func _check_wrong_types() -> void:
	var base: Dictionary = {"version": 2, "unlocked": 1, "room": 0, "finished": false, "intro_seen": false}
	var text_index: Dictionary = base.duplicate()
	text_index["unlocked"] = "2"
	expect(Progress.validated(text_index) == Progress.fresh(), "a text unlock index falls back to fresh")
	var room_past: Dictionary = base.duplicate()
	room_past["room"] = 3
	expect(Progress.validated(room_past) == Progress.fresh(), "a room beyond the unlocked one falls back")
	var out_of_range: Dictionary = base.duplicate()
	out_of_range["unlocked"] = 99
	expect(Progress.validated(out_of_range) == Progress.fresh(), "an out-of-range unlock falls back")
	var fractional: Dictionary = base.duplicate()
	fractional["unlocked"] = 1.5
	expect(Progress.validated(fractional) == Progress.fresh(), "a fractional unlock falls back")
	var finished_text: Dictionary = base.duplicate()
	finished_text["finished"] = "yes"
	expect(Progress.validated(finished_text) == Progress.fresh(), "a text finished flag falls back")
	var intro_text: Dictionary = base.duplicate()
	intro_text["intro_seen"] = "true"
	expect(not bool(Progress.validated(intro_text)["intro_seen"]), "a text intro flag reads as not seen")


func _check_settings() -> void:
	var defaults: Dictionary = Progress.validated({"version": 2, "unlocked": 0, "room": 0, "finished": false})
	expect(defaults["settings"] == Progress.default_settings(), "missing settings take the defaults")
	expect(Progress.default_settings()["text"] == 100 and not bool(Progress.default_settings()["reduce_motion"]),
		"defaults are 100 percent text and motion on")
	var bad_text: Dictionary = Progress.validated({"version": 2, "unlocked": 0, "room": 0, "finished": false,
		"settings": {"gentle": "yes", "text": 133, "reduce_motion": 1}})
	expect(bad_text["settings"] == Progress.default_settings(), "wrong-typed settings fall back to defaults")
	expect(not Progress.TEXT_SIZES.has(133), "a text size off the list is not allowed")
	var scale: float = Progress.text_scale({"settings": {"text": 150}})
	expect(is_equal_approx(scale, 1.5), "text size converts to a scale factor")


func _check_run_validation() -> void:
	var bad_verb: Dictionary = Progress.validated({"version": 2, "unlocked": 0, "room": 0, "finished": false,
		"run": {"room": 0, "log": [["act", "fly"]]}})
	expect(bool(bad_verb["run"]["log"].is_empty()), "a run with an unknown press is dropped")
	var other_room: Dictionary = Progress.validated({"version": 2, "unlocked": 2, "room": 1, "finished": false,
		"run": {"room": 0, "log": [["act", "down"]]}})
	expect(other_room["run"]["log"].is_empty(), "a run for another room is dropped")
	var too_long_tick: Dictionary = Progress.validated({"version": 2, "unlocked": 0, "room": 0, "finished": false,
		"run": {"room": 0, "log": [["t", 60.0]]}})
	expect(too_long_tick["run"]["log"].is_empty(), "an idle chunk longer than the cap is dropped")
	expect(RunLog.valid_entry(["act", "tap", 1, 2]) and RunLog.valid_entry(["t", 1.5]),
		"well-formed entries are accepted")
	expect(not RunLog.valid_entry(["act"]) and not RunLog.valid_entry(["t", "1"]),
		"malformed entries are rejected")
	var bad_cell: Dictionary = RunLog.replay(0, false, [["act", "tap", 9, 9]])
	expect(not bool(bad_cell["ok"]), "a tap outside the board fails replay")


func _check_legacy_migration() -> void:
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	_write_raw(Progress.LEGACY_PATH, JSON.stringify({"version": 1, "unlocked": 3, "room": 2, "finished": false}))
	var migrated: Dictionary = Progress.load_saved()
	expect(int(migrated["unlocked"]) == 3 and int(migrated["room"]) == 2,
		"a version 1 save keeps its unlocked rooms and current room")
	expect(int(migrated["version"]) == Progress.VERSION and not bool(migrated["intro_seen"]),
		"a version 1 save migrates to the current version and shows how to play once")
	expect(migrated["settings"] == Progress.default_settings(), "a version 1 save gets default settings")
	expect(Progress.validated({"version": 1, "unlocked": 0, "room": 5, "finished": false}) == Progress.fresh(),
		"a version 1 room beyond the unlocked one falls back")
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.LEGACY_PATH))


## Resume: replaying the saved log rebuilds the exact room the player left.
func _check_resume() -> void:
	var log: Array = [["pace", false], ["act", "down"], ["t", 0.25], ["act", "up"], ["t", 3.0],
		["act", "left"], ["hint"]]
	var replayed: Dictionary = RunLog.replay(0, false, log)
	expect(bool(replayed["ok"]), "a well-formed log replays")
	var direct: Dictionary = Rules.new_room(0)
	direct = Rules.act(direct, "down")["state"]
	direct = Rules.step(direct, 0.25)
	direct = Rules.act(direct, "up")["state"]
	direct = Rules.step(direct, 3.0)
	direct = Rules.act(direct, "left")["state"]
	expect(replayed["state"] == direct, "replaying the log gives the same room the player left")
	var chunks: Array = RunLog.time_entries(12.5)
	var total: float = 0.0
	var capped: bool = true
	for entry in chunks:
		total += float(entry[1])
		capped = capped and float(entry[1]) <= RunLog.TICK_CHUNK
	expect(is_equal_approx(total, 12.5) and capped, "idle time is saved in chunks that add up")
	expect(RunLog.time_entries(0.0).is_empty(), "no idle time saves nothing")
