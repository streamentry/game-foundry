extends SceneTree
const Rules=preload("res://scripts/rules.gd")
const PuzzleNames=preload("res://scripts/puzzle_names.gd")
const Main=preload("res://scripts/main.gd")
func _initialize() -> void:
	call_deferred("run")
func equation_text(key: String, op: String) -> String:
	return "%s %s %s = %s" % [key.substr(0,1), op, key.substr(1,1), key.substr(2,1)]
func run() -> void:
	var failures := 0
	# Names
	var names: Array = PuzzleNames.NAMES
	if names.size() != 28:
		failures+=1
	var seen := {}
	var rx := RegEx.new()
	rx.compile("^[A-Za-z]+( [A-Za-z]+)*$")
	for n in names:
		var s := str(n)
		if seen.has(s):
			failures+=1
		seen[s]=true
		if s.length()<3 or s.length()>16:
			failures+=1
		if rx.search(s)==null:
			failures+=1
	if PuzzleNames.name_for(1)!=names[0]:
		failures+=1
	if PuzzleNames.name_for(99)!="Postcard 99":
		failures+=1
	# Ledger lines
	var puzzles: Array = Rules.load_puzzles()
	if puzzles.size()!=28:
		failures+=1
	for p in puzzles:
		var answers: Array = p["answers"]
		var op := str(p["op"])
		var empty_lines: Array = Main.ledger_lines([],op,answers.size())
		if empty_lines.size()!=answers.size():
			failures+=1
		var joined := "\n".join(PackedStringArray(empty_lines))
		for a in answers:
			if joined.contains(equation_text(str(a),op)):
				failures+=1
		var one: Array = Main.ledger_lines([answers[0]],op,answers.size())
		if one.size()!=answers.size():
			failures+=1
		var found_one := 0
		var missing_one := 0
		for line in one:
			if str(line).begins_with("Found: ") and str(line).contains(equation_text(str(answers[0]),op)):
				found_one+=1
			if str(line).begins_with("Missing: "):
				missing_one+=1
		if found_one!=1 or missing_one!=answers.size()-1:
			failures+=1
		var all_lines: Array = Main.ledger_lines(answers,op,answers.size())
		for line in all_lines:
			if str(line).begins_with("Missing"):
				failures+=1
		if all_lines.size()!=answers.size():
			failures+=1
		if Main.ledger_lines([],op,0).size()!=0:
			failures+=1
		if Main.ledger_lines([answers[0]],op,0).size()!=1:
			failures+=1
	# Scene
	var game = load("res://scenes/main.tscn").instantiate()
	root.add_child(game)
	await process_frame
	game.found.clear()
	game.open_puzzle(1)
	var pid := int(game.puzzle()["id"])
	if not game.caption.text.contains(PuzzleNames.name_for(pid)):
		failures+=1
	if not game.ledger.text.contains("Missing"):
		failures+=1
	print("Ledger failures: ",failures)
	quit(1 if failures else 0)
