extends SceneTree
## Records checks: calmest-flight percent, record keeping, milestones, and the
## wording of every player-facing line from the records module.

const Progress = preload("res://scripts/progress.gd")
const Records = preload("res://scripts/records.gd")
const Courses = preload("res://scripts/courses.gd")

const HIDDEN_WORDS: Array = ["turbulence", "quick", "rapid", "switch", "tap", "rhythm", "steady", "slowly", "breathe", "breath", "buffet", "panic", "calm", "relax"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	_check_percent()
	_check_record_clear()
	_check_cleared_state()
	_check_milestones()
	_check_lines()
	_check_hidden_words()
	_check_haptics()
	print("Pneuma records: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_percent() -> void:
	expect(Records.percent(0.0) == 0, "percent of 0 is 0")
	expect(Records.percent(0.224) == 22, "percent rounds 0.224 down to 22")
	expect(Records.percent(1.0) == 100, "percent of 1 is 100")
	expect(Records.percent(-1.0) == 0, "percent clamps below zero")
	expect(Records.percent(2.0) == 100, "percent clamps above one")


func _check_record_clear() -> void:
	var state: Dictionary = Progress.fresh()
	var first: Dictionary = Progress.record_clear(state, 0, 40)
	expect(first["calm_best"][0] == 40, "a clear with a peak sets the record")
	expect(state["calm_best"][0] == -1, "record_clear does not mutate its input")
	var calmer: Dictionary = Progress.record_clear(first, 0, 25)
	expect(calmer["calm_best"][0] == 25, "a lower peak improves the record")
	var worse: Dictionary = Progress.record_clear(calmer, 0, 60)
	expect(worse["calm_best"][0] == 25, "a higher peak does not worsen the record")
	expect(Progress.record_clear(first, 0, -1)["calm_best"][0] == 40, "a peak of -1 is ignored")
	expect(Progress.record_clear(first, 0, 101)["calm_best"][0] == 40, "a peak of 101 is ignored")
	expect(Progress.record_clear(state, 60, 30)["calm_best"][0] == -1, "a level out of range is ignored for records")
	expect(Progress.record_clear(state, 3, 30)["calm_best"][3] == 30, "a fresh record is set for any course")
	var two_args: Dictionary = Progress.record_clear(state, 0)
	expect(two_args["unlocked"] == 2, "a two argument clear still unlocks the next course")
	expect(two_args["calm_best"] == state["calm_best"], "a two argument clear leaves calm_best untouched")


func _check_cleared_state() -> void:
	var fresh: Dictionary = Progress.fresh()
	expect(Records.cleared_count(fresh) == 0, "a fresh save has no cleared courses")
	var state: Dictionary = fresh
	for level in range(10):
		state = Progress.record_clear(state, level, 30 + level)
	expect(Records.cleared_count(state) == 10, "clearing levels 0 to 9 counts ten")
	var last: Dictionary = Progress.record_clear(Progress.fresh(), Courses.COUNT - 1, 40)
	expect(last["unlocked"] == Courses.COUNT, "clearing the last course keeps the unlock at the end")
	expect(Records.is_cleared(last, Courses.COUNT - 1), "the last course counts as cleared once it has a record")
	expect(not Records.is_cleared(Progress.record_clear(Progress.fresh(), Courses.COUNT - 1), Courses.COUNT - 1), "the last course without a record is not cleared")
	expect(Records.course_state(fresh, 0) == "Open", "course one is open on a fresh save")
	expect(Records.course_state(fresh, 1) == "Locked", "course two is locked on a fresh save")
	expect(Records.course_state(state, 2) == "Cleared, lowest Air 32%", "a cleared course shows its calmest flight")
	var no_peak: Dictionary = Progress.record_clear(Progress.fresh(), 0)
	expect(Records.course_state(no_peak, 0) == "Cleared", "a cleared course without a record says only cleared")


func _check_milestones() -> void:
	expect(Records.crossed(9, 10) == 10, "crossing ten gives the first ten milestone")
	expect(Records.crossed(9, 9) == 0, "no crossing gives zero")
	expect(Records.crossed(5, 30) == 25, "the highest crossed milestone is returned")
	expect(Records.crossed(49, 60) == 60, "the whole coast milestone is returned")
	var earned_25: Array = Records.earned(25)
	expect(earned_25 == [10, 25], "twenty five courses earn the first two milestones")
	expect(Records.earned(9).is_empty(), "nine courses earn no milestone")
	expect(Records.best(Progress.record_clear(Progress.fresh(), 2, 18), 2) == 18, "best returns the saved record")
	expect(Records.best(Progress.fresh(), 2) == -1, "best is -1 with no record")


func _check_lines() -> void:
	expect(Records.clear_line(30, -1) == "Air peak 30%. First clear.", "first clear line")
	expect(Records.clear_line(20, 30) == "Air peak 20%. A new low.", "new calmest line")
	expect(Records.clear_line(40, 30) == "Air peak 40%. Your lowest: 30%.", "record kept line")
	expect(Records.milestone_line(10) == "Milestone: First Ten Skies, 10 courses cleared.", "milestone line for ten")
	expect(Records.milestone_line(7) == "", "no milestone line for seven")
	var empty: Dictionary = Progress.fresh()
	expect(Records.summary(empty) == "Cleared 0 of 60. First milestone at 10.", "summary with no milestones")
	var twelve: Dictionary = empty
	for level in range(12):
		twelve = Progress.record_clear(twelve, level)
	expect(Records.summary(twelve) == "Cleared 12 of 60. Milestones: First Ten Skies.", "summary with one milestone")


func _check_hidden_words() -> void:
	var samples: Array = [
		Records.clear_line(30, -1), Records.clear_line(20, 30), Records.clear_line(40, 30),
		Records.milestone_line(10), Records.milestone_line(25), Records.milestone_line(50), Records.milestone_line(60),
		Records.summary(Progress.fresh()), Records.summary(Progress.record_clear(Progress.fresh(), 0, 10)),
		Records.course_state(Progress.fresh(), 0), Records.course_state(Progress.record_clear(Progress.fresh(), 0, 18), 0),
		Records.course_state(Progress.fresh(), 1), Records.course_state(Progress.record_clear(Progress.fresh(), 0), 0),
	]
	for m in Records.MILESTONES:
		samples.append(Records.summary(_with_cleared(int(m))))
	for text in samples:
		var lower: String = String(text).to_lower()
		for word in HIDDEN_WORDS:
			expect(not lower.contains(word), "no player-facing text uses the hidden word '%s': %s" % [word, text])


## A save where the first count courses are cleared.
func _with_cleared(count: int) -> Dictionary:
	var state: Dictionary = Progress.fresh()
	for level in range(count):
		state = Progress.record_clear(state, level)
	return state


func _check_haptics() -> void:
	var state: Dictionary = Progress.fresh()
	expect(state["haptics"] == true, "haptics is on by default")
	var off: Dictionary = Progress.set_haptics(state, false)
	expect(off["haptics"] == false, "haptics can be turned off")
	expect(state["haptics"] == true, "set_haptics does not mutate its input")
	expect(off != state, "set_haptics returns a new dictionary")
