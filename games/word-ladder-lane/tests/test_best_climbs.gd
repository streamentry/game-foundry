extends SceneTree
## Best climbs: the fewest steps per ladder survive a restart; a damaged or tampered file loses
## only the entries it cannot read.
const BestClimbs = preload("res://scripts/best_climbs.gd")
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _write(text: String) -> void:
	var file := FileAccess.open(BestClimbs.PATH, FileAccess.WRITE)
	file.store_string(text)
	file.close()


func _initialize() -> void:
	BestClimbs.clear_all()
	expect(BestClimbs.steps_for(5) == 0, "no file: nothing climbed")
	expect(BestClimbs.record(5, 4), "a first climb is recorded as new")
	expect(BestClimbs.steps_for(5) == 4, "the climb is kept")
	expect(not BestClimbs.record(5, 6), "a longer climb is not a better one")
	expect(not BestClimbs.record(5, 4), "an equal climb is not new")
	expect(BestClimbs.record(5, 3) and BestClimbs.steps_for(5) == 3, "a shorter climb replaces the best")
	expect(BestClimbs.record(199, 12) and BestClimbs.steps_for(199) == 12, "the last ladder and the longest allowed climb")
	BestClimbs.reload()
	expect(BestClimbs.steps_for(5) == 3 and BestClimbs.steps_for(199) == 12, "best climbs come back from the file")

	expect(not BestClimbs.record(-1, 3), "a ladder below 0 is refused")
	expect(not BestClimbs.record(200, 3), "a ladder above 199 is refused")
	expect(not BestClimbs.record(3, 0), "zero steps is refused")
	expect(not BestClimbs.record(3, 13), "more than 12 steps is refused")
	expect(BestClimbs.steps_for(3) == 0, "refused climbs are not kept")

	for text in ["{", "", "[1,2]", "7", "null", '{"best": "x"}', '{"best": [3]}', '{"other": {"0": 2}}']:
		_write(text)
		BestClimbs.reload()
		expect(BestClimbs.steps_for(0) == 0 and BestClimbs.steps_for(5) == 0, "a damaged file is ignored: %s" % text)
	_write('{"best": {"0": 1}')
	BestClimbs.reload()
	expect(BestClimbs.steps_for(0) == 0 and BestClimbs.record(0, 2), "a file cut short can be written again")

	_write('{"best":{"0":3,"1":3.5,"2":"4","3":0,"4":13,"5":12,"6":1.0,"7":true,"07":2,"200":2,"-1":2,"8":null,"9":[1]}}')
	BestClimbs.reload()
	expect(BestClimbs.steps_for(0) == 3, "a whole number in range is kept")
	expect(BestClimbs.steps_for(1) == 0, "a fraction is ignored")
	expect(BestClimbs.steps_for(2) == 0, "text is ignored")
	expect(BestClimbs.steps_for(3) == 0 and BestClimbs.steps_for(4) == 0, "zero and 13 steps are ignored")
	expect(BestClimbs.steps_for(5) == 12, "12 steps is the highest value kept")
	expect(BestClimbs.steps_for(6) == 1, "1.0 is a whole number and kept")
	expect(BestClimbs.steps_for(7) == 0 and BestClimbs.steps_for(8) == 0 and BestClimbs.steps_for(9) == 0, "booleans, null and lists are ignored")
	expect(not BestClimbs.record(6, 2), "a tampered file cannot hide a better climb from being compared")
	expect(BestClimbs.record(7, 2) and BestClimbs.steps_for(7) == 2, "an unreadable entry is recorded afresh")

	BestClimbs.clear_all()
	expect(BestClimbs.steps_for(0) == 0 and not FileAccess.file_exists(BestClimbs.PATH), "clear_all removes the file")
	print("Best climbs: %d checks, %d failures" % [checks, failures])
	quit(1 if failures else 0)
