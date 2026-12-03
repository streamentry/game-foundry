extends SceneTree
const Rules = preload("res://scripts/rules.gd")
func _initialize() -> void:
	var errors := 0
	var items := Rules.load_puzzles()
	if items.size() != 24 or Rules.count_squares(Rules.FULL) != 14 or Rules.count_squares(0) != 0:
		errors += 1
	var edges: Dictionary = {}
	for r in range(7):
		for c in range(7):
			var id := Rules.edge_at(r,c)
			if id >= 0:
				edges[id] = true
	if edges.size() != 24:
		errors += 1
	for p in items:
		var mask := int(p["mask"])
		var target := int(p["target"])
		var moves := Rules.solutions(mask,target)
		if Rules.count_squares(mask) != int(p["start"]) or moves.size() != 1:
			errors += 1
			continue
		if moves[0] != Vector2i(int(p["solution"][0]),int(p["solution"][1])):
			errors += 1
		var changed := Rules.move(mask,moves[0].x,moves[0].y)
		if Rules.count_squares(changed) != target or Rules.move(mask,moves[0].x,moves[0].x) != -1:
			errors += 1
		if not Rules.challenge(p).contains("exactly %d squares" % target):
			errors += 1
	if Rules.daily_index(-1,24) != 23 or Rules.daily_index(86400,24) != 1 or Rules.daily_index(0,0) != -1:
		errors += 1
	print("Stickwright rule failures: ",errors)
	quit(1 if errors else 0)
