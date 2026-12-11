extends SceneTree
const R = preload("res://rules.gd")

var failures := 0

func _fail(msg: String) -> void:
	failures += 1
	print("FAIL: ", msg)

func _initialize() -> void:
	for h in R.hands():
		var hid := int(h["id"])
		for t in h["targets"]:
			var target := int(t)
			var n := R.count_routes(h["numbers"].duplicate(), target)
			print("hand %d target %d routes %d" % [hid, target, n])
			if n < 1:
				_fail("hand %d target %d has no routes" % [hid, target])
	if R.count_routes([1, 1], 7) != 0:
		_fail("[1,1] to 7 should have 0 routes")
	if R.count_routes([2, 3], 5) != 2:
		_fail("[2,3] to 5 should have 2 routes")
	print("Twin Target route failures: ", failures)
	quit(1 if failures else 0)
