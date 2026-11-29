extends SceneTree
## Save and load checks for The Gateless Gate: round trip, corrupt and wrongly typed files.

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
	var data: Dictionary = Progress.fresh()
	expect(data["unlocked"] == 0 and data["room"] == 0, "a new player starts in the first room")
	expect(not bool(data["finished"]), "a new player has not finished the gate")
	expect(Progress.load_saved() == Progress.fresh(), "no save file loads as a fresh start")

	Progress.record_solved(data, 0)
	expect(data["unlocked"] == 1, "passing room one unlocks room two")
	Progress.set_room(data, 4)
	expect(data["room"] == 1, "room selection cannot pass the unlocked room")
	expect(Progress.save(data), "progress saves to user storage")
	var restored: Dictionary = Progress.load_saved()
	expect(restored == data, "round trip restores unlocked and current room")
	expect(restored["unlocked"] == 1 and restored["room"] == 1, "round trip keeps both indexes")

	for index in range(1, Progress.RoomData.count()):
		Progress.record_solved(data, index)
	expect(bool(data["finished"]) and data["unlocked"] == Progress.RoomData.count() - 1,
		"passing the last room marks the gate finished without a phantom room")
	expect(Progress.save(data), "finished progress saves")
	expect(Progress.load_saved()["finished"] == true, "finished flag survives a reload")

	_write_raw("{not valid json")
	expect(Progress.load_saved() == Progress.fresh(), "corrupt JSON falls back to a fresh start")

	_write_raw(JSON.stringify({"version": 1, "unlocked": "2", "room": 0, "finished": false}))
	expect(Progress.load_saved() == Progress.fresh(), "a text room index falls back to fresh")

	_write_raw(JSON.stringify({"version": 1, "unlocked": 1, "room": 3, "finished": false}))
	expect(Progress.load_saved() == Progress.fresh(), "a room beyond the unlocked one falls back")

	_write_raw(JSON.stringify({"version": 1, "unlocked": 99, "room": 0, "finished": false}))
	expect(Progress.load_saved() == Progress.fresh(), "an out-of-range unlock falls back")

	_write_raw(JSON.stringify({"version": 1, "unlocked": 1.5, "room": 0, "finished": false}))
	expect(Progress.load_saved() == Progress.fresh(), "a fractional unlock falls back")

	_write_raw(JSON.stringify({"version": 1, "unlocked": 1, "room": 0, "finished": "yes"}))
	expect(Progress.load_saved() == Progress.fresh(), "a text finished flag falls back")

	_write_raw(JSON.stringify({"version": 2, "unlocked": 1, "room": 0, "finished": false}))
	expect(Progress.load_saved() == Progress.fresh(), "an unknown save version falls back")

	expect(Progress.validated("not a dictionary") == Progress.fresh(), "a non-dictionary falls back")
	expect(Progress.validated({"version": 1}) == Progress.fresh(), "missing fields fall back")

	_cleanup()
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "test cleans up its save file")
	print("Gateless Gate progress: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
