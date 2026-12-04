extends SceneTree
const Rules=preload("res://scripts/rules.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var failures := 0
	var puzzles: Array = Rules.load_puzzles()
	# 1. completed_count: only complete practice puzzles count.
	if Rules.completed_count({},puzzles)!=0:
		failures+=1
	var first: Dictionary = puzzles[0]
	if Rules.completed_count({"practice:%s" % str(first["id"]): first["answers"].duplicate()},puzzles)!=1:
		failures+=1
	var multi: Dictionary = {}
	for p in puzzles:
		if p["answers"].size()>=2:
			multi=p
			break
	if multi.is_empty():
		failures+=1
	else:
		var partial: Array = [multi["answers"][0]]
		if Rules.completed_count({"practice:%s" % str(multi["id"]): partial},puzzles)!=0:
			failures+=1
	if Rules.completed_count({"daily:3:%s" % str(first["id"]): first["answers"].duplicate()},puzzles)!=0:
		failures+=1
	if Rules.completed_count({"practice:%s" % str(first["id"]): "123"},puzzles)!=0:
		failures+=1
	# 2. milestone_for returns the highest milestone crossed, else 0.
	var cases := [[4,5,5],[5,6,0],[9,10,10],[19,28,28],[0,0,0]]
	for c in cases:
		if Rules.milestone_for(c[0],c[1])!=c[2]:
			failures+=1
	# 3. milestone_text: no exclamation pressure, empty for 0.
	var full := Rules.milestone_text(28)
	if full.is_empty() or full.contains("!"):
		failures+=1
	if Rules.milestone_text(0)!="":
		failures+=1
	if Rules.milestone_text(5)!="Postmark collection: 5 stamps.":
		failures+=1
	# 4. Scene: completing the fifth practice puzzle shows the milestone note.
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.reduce_motion=true
	game.found.clear()
	for i in range(4):
		var done: Dictionary = puzzles[i]
		game.found["practice:%s" % str(done["id"])] = done["answers"].duplicate()
	game.open_puzzle(4)
	var p: Dictionary = game.puzzle()
	var all := Rules.solutions(p["digits"],p["op"])
	if all.size()!=p["answers"].size():
		failures+=1
	for k in all:
		game.reset_move()
		game.tap_board(all[k][0])
		game.tap_board(all[k][1])
		if not game.showing_result or not game.discovered().has(k):
			failures+=1
	if not game.feedback.text.contains("Postmark collection: 5 stamps."):
		failures+=1
	if not game.route.text.begins_with("Route: 5 of 28"):
		failures+=1
	game.found.clear()
	game.persist()
	print("Journey failures: ",failures)
	quit(1 if failures else 0)
