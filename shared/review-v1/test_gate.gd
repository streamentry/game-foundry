extends SceneTree

const Gate = preload("res://review_gate.gd")
var disk := {}
var failures := 0


func save(data: Dictionary) -> bool:
	disk = data
	return true


func check(ok: bool, label: String) -> void:
	if not ok:
		push_error(label)
		failures += 1


func _initialize() -> void:
	var gate := Gate.new()
	check(not gate.restore({"days": 3}), "bad data")
	check(gate.restore({}), "fresh install")
	check(not gate.reserve(1, 1, true, save), "launch")
	for i in [1, 2, 3]:
		check(gate.completed(i, 1, save), "same day")
		check(not gate.reserve(1, 1, true, save), "one day")
	check(not gate.completed(3, 2, save), "duplicate")
	check(gate.completed(4, 2, save), "second day")
	check(not gate.reserve(2, 1, true, save), "two days")
	check(gate.completed(5, 3, save), "third day")
	check(not gate.reserve(3, 1, false, save), "unsafe pause")
	check(not gate.reserve(3, 1, true, save), "no retry")
	check(gate.completed(6, 4, save), "next round")
	check(not gate.reserve(4, 1, true, func(_d): return false), "save failure")
	check(not gate.reserve(4, 1, true, save), "no retry on error")
	check(gate.completed(7, 5, save), "eligible")
	check(gate.reserve(5, 1, true, save), "first reservation")
	check(not gate.reserve(5, 1, true, save), "already consumed")
	gate = Gate.new()
	check(gate.restore(disk), "restart")
	check(not gate.reserve(125, 2, true, save), "no launch request")
	check(not gate.completed(8, 4, save), "clock rollback")
	check(gate.completed(8, 124, save), "day 119")
	check(not gate.reserve(124, 2, true, save), "cooldown")
	check(gate.completed(9, 125, save), "day 120")
	check(not gate.reserve(125, 1, true, save), "same release")
	check(gate.completed(10, 125, save), "later session")
	check(gate.reserve(125, 2, true, save), "both limits clear")
	print("Review gate failures = ", failures)
	quit(1 if failures else 0)
