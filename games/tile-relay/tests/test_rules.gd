extends SceneTree
const Rules = preload("res://scripts/rules.gd")
func _initialize() -> void:
	var boards := Rules.load_boards()
	if boards.size() != 24:
		quit(1)
		return
	for item in boards:
		var g := Rules.padded(item["tiles"])
		var s = Rules.solve(g,{})
		if s == null or s.size() != 8:
			push_error("FAIL solver")
			quit(1)
			return
		for pair in item["solution"]:
			var a := int(pair[0])
			var b := int(pair[1])
			if Rules.route(g,a,b).is_empty():
				push_error("FAIL route fixture")
				quit(1)
				return
			g[a]=0
			g[b]=0
		if g.count(0) != 36:
			quit(1)
			return
	var full := Rules.padded([1,2,2,1,3,4,3,4,3,4,3,4,1,2,2,1])
	if Rules.route(full,7,10).is_empty() or not Rules.route(full,14,27).is_empty() or not Rules.route(full,7,8).is_empty():
		push_error("FAIL perimeter / blocked / mismatch")
		quit(1)
		return
	print("PASS: 24 boards, 192 replayed removals")
	quit(0)
