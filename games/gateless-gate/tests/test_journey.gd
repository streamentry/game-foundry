extends SceneTree
## Journey checks: passed-room counts, milestones at 8, 16 and 24 passes, and
## save compatibility of the journey helpers with version 1 and 2 saves.

const Progress = preload("res://scripts/progress.gd")
const RoomData = preload("res://scripts/room_data.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_check_fresh()
	_check_full_journey()
	_check_replay()
	_check_is_passed()
	_check_milestone_helper()
	_check_save_compatibility()
	print("Gateless Gate journey: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _sorted_keys(data: Dictionary) -> Array:
	var keys: Array = data.keys()
	keys.sort()
	return keys


func _check_fresh() -> void:
	var data: Dictionary = Progress.fresh()
	expect(Progress.passed_count(data) == 0, "a fresh journey has no rooms passed")
	expect(not Progress.is_passed(data, 0), "room one is not passed at the start")


func _check_full_journey() -> void:
	var data: Dictionary = Progress.fresh()
	var fired_at: Array = []
	for index in range(RoomData.count()):
		var before: int = Progress.passed_count(data)
		Progress.record_solved(data, index)
		var after: int = Progress.passed_count(data)
		expect(after == before + 1, "passing room %d adds exactly one passed room" % (index + 1))
		var reached: int = Progress.milestone(before, after)
		if reached != 0:
			fired_at.append(reached)
	expect(fired_at == [8, 16, 24], "milestones fire only at 8, 16 and 24 passes")
	expect(fired_at.size() == 3, "exactly three milestones fire across the journey")
	expect(Progress.passed_count(data) == RoomData.count(), "all rooms are passed at the end")


func _check_replay() -> void:
	var data: Dictionary = Progress.fresh()
	for index in range(10):
		Progress.record_solved(data, index)
	var before: int = Progress.passed_count(data)
	Progress.record_solved(data, 3)
	var after: int = Progress.passed_count(data)
	expect(before == 10 and after == 10, "replaying a passed room leaves the count unchanged")
	expect(Progress.milestone(before, after) == 0, "replaying a passed room fires no milestone")

	var full: Dictionary = Progress.fresh()
	for index in range(RoomData.count()):
		Progress.record_solved(full, index)
	var full_before: int = Progress.passed_count(full)
	Progress.record_solved(full, 3)
	var full_after: int = Progress.passed_count(full)
	expect(full_before == RoomData.count() and full_after == full_before,
		"replaying a room after the whole journey keeps every room passed")
	expect(Progress.milestone(full_before, full_after) == 0,
		"replaying after the whole journey fires no milestone")


func _check_is_passed() -> void:
	var data: Dictionary = Progress.fresh()
	for index in range(10):
		Progress.record_solved(data, index)
	var all_match: bool = true
	for index in range(RoomData.count()):
		all_match = all_match and Progress.is_passed(data, index) == (index < 10)
	expect(all_match, "after ten passes rooms 0 to 9 are passed and 10 onward are not")


func _check_milestone_helper() -> void:
	expect(Progress.milestone(0, 24) == 24, "a jump from zero to 24 reports the final milestone")
	expect(Progress.milestone(7, 8) == 8, "passing the eighth room fires milestone 8")
	expect(Progress.milestone(8, 9) == 0, "passing the ninth room fires nothing")
	expect(Progress.milestone(5, 5) == 0, "no change fires nothing")
	expect(Progress.milestone(0, 10) == 8, "a jump to ten reports the largest milestone reached, 8")
	expect(Progress.milestone(0, 7) == 0, "fewer than eight passes fires nothing")


func _check_save_compatibility() -> void:
	var fresh_keys: Array = _sorted_keys(Progress.fresh())

	var v2: Dictionary = Progress.validated({"version": 2, "unlocked": 5, "room": 5, "finished": false})
	expect(_sorted_keys(v2) == fresh_keys, "a version 2 save has the same keys as a fresh save")
	expect(int(v2["unlocked"]) == 5, "a version 2 save keeps its unlocked index")
	expect(Progress.passed_count(v2) == 5, "a version 2 save reports five rooms passed")

	var v1: Dictionary = Progress.validated({"version": 1, "unlocked": 5, "room": 2, "finished": false})
	expect(_sorted_keys(v1) == fresh_keys, "a version 1 save migrates to the same keys as a fresh save")
	expect(int(v1["unlocked"]) == 5, "a version 1 save keeps its unlocked index")
	expect(Progress.passed_count(v1) == 5, "a version 1 save reports five rooms passed")
