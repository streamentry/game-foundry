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
			var values: Array = h["numbers"].duplicate()
			var label := "hand %d target %d" % [hid, target]
			var stone: Dictionary = R.hint_for(values, target, 1)
			var step: Dictionary = R.hint_for(values, target, 2)
			if stone.get("kind") != "stone":
				_fail(label + " level 1 kind is not stone")
				continue
			if step.get("kind") != "step":
				_fail(label + " level 2 kind is not step")
				continue
			if int(step["value"]) != int(stone["value"]):
				_fail(label + " stone and step values differ")
			var a := int(step["a"])
			var b := int(step["b"])
			var op := str(step["op"])
			if int(step["value"]) != R.combine(a, b, op):
				_fail(label + " step value does not match combine")
			if a != int(values[int(step["i"])]) or b != int(values[int(step["j"])]):
				_fail(label + " step operands do not match the hand")
			var next := R.after_move(values, int(step["i"]), int(step["j"]), op)
			if next.is_empty():
				_fail(label + " hinted move is not legal")
			elif R.solve(next, target).is_empty():
				_fail(label + " position after hinted move is not solvable")
			if R.hint_for(values, target, 2) != step:
				_fail(label + " hint is not deterministic")
	if R.hint_for([5], 5, 1).get("kind") != "none":
		_fail("single value should give kind none")
	if R.hint_for([1, 1], 7, 1).get("kind") != "none":
		_fail("dead position should give kind none")
	print("Twin Target hint failures: ", failures)
	quit(1 if failures else 0)
