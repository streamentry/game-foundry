extends SceneTree
const Rules=preload("res://scripts/rules.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var failures := 0
	game.found.clear()
	game.open_puzzle(1)
	var p: Dictionary = game.puzzle()
	var all := Rules.solutions(p["digits"],p["op"])
	game.hint()
	if game.feedback.text.is_empty():
		failures+=1
	for k in all:
		game.reset_move()
		var s: int = all[k][0]
		var t: int = all[k][1]
		game.tap_board(s)
		game.tap_board(s)
		if game.source!=-1:
			failures+=1
		game.tap_board(s)
		game.tap_board(t)
		if not game.showing_result or not game.discovered().has(k):
			failures+=1
	if game.discovered().size()!=all.size():
		failures+=1
	game.reset_move()
	var first: Array = all[all.keys()[0]]
	game.tap_board(first[0])
	game.tap_board(first[1])
	if game.discovered().size()!=all.size():
		failures+=1
	game.toggle_daily()
	if not game.daily:
		failures+=1
	game.toggle_daily()
	if game.daily or game.index!=1:
		failures+=1
	game.advance()
	if game.index!=2:
		failures+=1
	game.toggle_text()
	print("Matchstick scene failures: ",failures)
	quit(1 if failures else 0)
