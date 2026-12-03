extends SceneTree
const R = preload("res://rules.gd")
func _initialize() -> void:
	var failures := 0
	var hands := R.hands()
	if hands.size() != 24:
		failures += 1
	for h in hands:
		for t in h["targets"]:
			var values: Array = h["numbers"].duplicate()
			var route := R.solve(values, int(t))
			if route.size() != 4:
				failures += 1
				continue
			for move in route.slice(0, 3):
				values = R.after_move(values, move["i"], move["j"], move["op"])
			if values.size() != 1 or int(values[0]) != int(t):
				failures += 1
	if R.combine(3, 2, "÷") != 0 or R.combine(2, 3, "-") != 0 or not R.after_move([2, 3], 0, 0, "+").is_empty():
		failures += 1
	if R.daily_index(-1, 24) != 23:
		failures += 1
	print("Twin Target rule failures: ", failures)
	quit(1 if failures else 0)
