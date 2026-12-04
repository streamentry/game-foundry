extends SceneTree
const Rules=preload("res://scripts/rules.gd")
const SAVE_PATH := "user://matchstick_post_v1.cfg"
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	var failures := 0
	game.found.clear()
	game.reduce_motion=false
	game.open_puzzle(0)
	var p: Dictionary = game.puzzle()
	var all := Rules.solutions(p["digits"],p["op"])
	var keys := all.keys()
	# 1. Motion on: the fix animates, input during the slide is ignored.
	var first: Array = all[keys[0]]
	game.tap_board(first[0])
	game.tap_board(first[1])
	if not game.board.is_animating():
		failures+=1
	if game.discovered().size()!=1:
		failures+=1
	game.tap_board(first[0])
	if not game.showing_result or game.discovered().size()!=1:
		failures+=1
	# 2. Wait for the tween to finish; values must land exactly on 1.0.
	var started := Time.get_ticks_msec()
	while game.board.is_animating() and Time.get_ticks_msec()-started<3000:
		await process_frame
	if game.board.is_animating():
		failures+=1
	if game.board.slide!=1.0 or game.board.stamp!=1.0:
		failures+=1
	# 3. Reset clears the solved state with nothing left animating.
	game.reset_move()
	if game.board.success or game.board.is_animating() or game.board.slide_from!=-1:
		failures+=1
	# 4. Reduce motion on: the end state is immediate.
	game.reduce_motion=true
	var second: Array = all[keys[mini(1,keys.size()-1)]]
	game.tap_board(second[0])
	game.tap_board(second[1])
	if not game.showing_result or game.board.slide!=1.0 or game.board.stamp!=1.0 or game.board.is_animating():
		failures+=1
	game.reset_move()
	game.reduce_motion=false
	# 5. Save compatibility: old saves load with motion on; the toggle persists.
	var old := ConfigFile.new()
	old.set_value("state","version",1)
	old.set_value("state","found",{})
	old.set_value("state","index",0)
	old.set_value("state","large",false)
	if old.save(SAVE_PATH)!=OK:
		failures+=1
	game.reduce_motion=true
	game.restore()
	if game.reduce_motion:
		failures+=1
	game.reduce_motion=true
	game.persist()
	var reread := ConfigFile.new()
	if reread.load(SAVE_PATH)!=OK or reread.get_value("state","reduce_motion",false)!=true:
		failures+=1
	game.reduce_motion=false
	game.persist()
	# 6. Toggle flips twice back to the original value and keeps its label.
	var before: bool = game.reduce_motion
	game.toggle_motion()
	if game.reduce_motion==before or not game.motion_button.text.contains("Reduce motion"):
		failures+=1
	game.toggle_motion()
	if game.reduce_motion!=before or not game.motion_button.text.contains("Reduce motion"):
		failures+=1
	print("Motion failures: ",failures)
	quit(1 if failures else 0)
