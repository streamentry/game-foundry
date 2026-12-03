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
	print("Phraseframe rule failures: ", errors)
	quit(1 if errors else 0)
