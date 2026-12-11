extends SceneTree

const R = preload("res://rules.gd")
const SAVE := "user://twin_target_v1.cfg"

var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", reason)


func _initialize() -> void:
	call_deferred("run")


# Every complete route for the current values that reaches the goal, as move lists.
func all_routes(values: Array, goal: int) -> Array:
	var routes: Array = []
	for i in range(values.size()):
		for j in range(values.size()):
			if i == j:
				continue
			for op in R.OPS:
				var next := R.after_move(values, i, j, op)
				if next.is_empty():
					continue
				var tail := R.solve(next, goal)
				if tail.is_empty():
					continue
				var moves: Array = [{"i": i, "j": j, "op": op}]
				for m in tail:
					if m.has("i"):
						moves.append(m)
				routes.append(moves)
	return routes


func play(game, moves: Array) -> void:
	for m in moves:
		game.tap_card(int(m["i"]))
		game.tap_op(str(m["op"]))
		game.tap_card(int(m["j"]))


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	var game = load("res://main.tscn").instantiate()
	root.add_child(game)
	await process_frame

	game.index = 0
	game.target = 0
	game.reset_hand()
	var routes := all_routes(game.values, game.goal())
	check(game.goal() == 14, "hand 1 target 0 should be 14, got %d" % game.goal())
	# Two routes whose first moves differ.
	var first: Array = routes[0] if not routes.is_empty() else []
	var second: Array = []
	for r in routes:
		if not first.is_empty() and (r[0]["i"] != first[0]["i"] or r[0]["j"] != first[0]["j"] or r[0]["op"] != first[0]["op"]):
			second = r
			break
	check(not first.is_empty(), "no route found for hand 1 target 14")
	check(not second.is_empty(), "no second distinct-first-move route found for hand 1 target 14")

	if not first.is_empty():
		game.reset_hand()
		play(game, first)
		check(game.solved, "first route should solve hand 1 target 14")
	if not second.is_empty():
		game.reset_hand()
		play(game, second)
		check(game.solved, "second distinct route should solve hand 1 target 14")

	# A route ending at a wrong value must not solve and must say so.
	game.reset_hand()
	game.tap_card(0)
	game.tap_op("×")
	game.tap_card(1)
	game.tap_card(0)
	game.tap_op("×")
	game.tap_card(1)
	game.tap_card(0)
	game.tap_op("+")
	game.tap_card(1)
	check(not game.solved, "wrong final value 26 must not solve target 14")
	check("Not quite" in game.status.text, "wrong value should report 'Not quite', got '%s'" % game.status.text)

	game.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Twin Target grader failures: ", failures)
	quit(1 if failures else 0)
