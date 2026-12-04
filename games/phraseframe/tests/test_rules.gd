extends SceneTree

const Rules = preload("res://scripts/rules.gd")

func _initialize() -> void:
	var items := Rules.load_puzzles()
	var errors := 0
	if items.size() != 18:
		errors += 1
	for p in items:
		var options := Rules.ordered_options(p)
		if options.size() != 3 or options.count(p["answer"]) != 1:
			errors += 1
		for choice in options:
			if Rules.is_correct(p, choice) != (choice == p["answer"]):
				errors += 1
		var shared := Rules.challenge(p)
		if not shared.contains(p["clue"]) or shared.contains(p["explanation"]):
			errors += 1
	if Rules.daily_index(86400, 18) != 1 or Rules.daily_index(-1, 18) != 17 or Rules.daily_index(0, 0) != -1:
		errors += 1
	var both := {"practice:3": true, "daily:20500:3": true, "practice:5": false}
	if Rules.solved_count(both) != 1 or not Rules.solved_ids(both).has(3) or Rules.solved_ids(both).has(5):
		errors += 1
	if Rules.solved_count({}) != 0:
		errors += 1
	var three := [{"id": 1}, {"id": 2}, {"id": 3}]
	var done := {"practice:1": true, "daily:4:2": true, "practice:9": false}
	if Rules.next_unsolved(three, 0, done) != 2:
		errors += 1
	if Rules.next_unsolved(three, 2, {"practice:3": true}) != 0:
		errors += 1
	if Rules.next_unsolved(three, 2, done) != 2:
		errors += 1
	var all_read := {"practice:1": true, "practice:2": true, "practice:3": true}
	if Rules.next_unsolved(three, 0, all_read) != 1 or Rules.next_unsolved(three, 2, all_read) != 0:
		errors += 1
	if Rules.next_unsolved([], 0, {}) != -1:
		errors += 1
	print("Phraseframe rule failures: ", errors)
	quit(1 if errors else 0)
