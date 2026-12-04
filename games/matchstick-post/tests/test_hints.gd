extends SceneTree
const Rules=preload("res://scripts/rules.gd")
func _initialize() -> void:
	call_deferred("run")
func run() -> void:
	var failures := 0
	var puzzles := Rules.load_puzzles()
	for p in puzzles:
		var all := Rules.solutions(p["digits"],p["op"])
		var keys: Array = all.keys()
		keys.sort()
		var s: int = all[keys[0]][0]
		var stick: String = Rules.NAMES[s%7].to_lower()
		var role: String = Rules.ROLES[Rules.digit_index(s)].to_lower()
		var step0 := Rules.hint_text(p["digits"],p["op"],[],0)
		if step0.is_empty() or step0.contains("stick") or not step0.contains(role):
			failures+=1
		var step1 := Rules.hint_text(p["digits"],p["op"],[],1)
		if not step1.contains("stick") or not step1.contains(stick) or not step1.contains(role):
			failures+=1
		var step2 := Rules.hint_text(p["digits"],p["op"],[],2)
		if not step2.contains("place it as") or not step2.contains(stick):
			failures+=1
		if Rules.hint_text(p["digits"],p["op"],[],5) != step2:
			failures+=1
		for text in [step0,step1,step2]:
			if text.contains("!"):
				failures+=1
		if Rules.hint_text(p["digits"],p["op"],keys,0) != "":
			failures+=1
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.found.clear()
	game.open_puzzle(2)
	if game.hint_step!=0 or game.hint_button.text!="Hint 1/3":
		failures+=1
	game.hint()
	if game.hint_step!=1 or game.hint_button.text!="Hint 2/3" or game.feedback.text.is_empty():
		failures+=1
	game.hint()
	if game.hint_step!=2 or game.hint_button.text!="Hint 3/3":
		failures+=1
	game.hint()
	if game.hint_step!=2 or game.hint_button.text!="Hint 3/3":
		failures+=1
	game.open_puzzle(3)
	if game.hint_step!=0:
		failures+=1
	print("Hint failures: ",failures)
	quit(1 if failures else 0)
