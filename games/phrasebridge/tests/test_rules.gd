extends SceneTree
const Rules = preload("res://scripts/rules.gd")

func _initialize() -> void:
	var puzzles := Rules.load_puzzles()
	var failures: Array = []
	if puzzles.size() != 21:
		failures.append("expected 21 puzzles")
	for p in puzzles:
		var solutions := Rules.solutions(p)
		if p.bank.size() != 6 or solutions.size() != 1 or solutions[0] != p.answer:
			failures.append(p.id + ": unique accepted answer")
		if not Rules.solved(p, p.answer) or Rules.score(p, p.answer) != 4:
			failures.append(p.id + ": score")
		if Rules.valid_slots(p, [p.answer[0], p.answer[0], ""]):
			failures.append(p.id + ": repeated tile")
		if Rules.solved(p, ["", "", ""]):
			failures.append(p.id + ": empty solved")
		if not Rules.challenge_text(p).contains("? → ? → ?"):
			failures.append(p.id + ": challenge format")
		var answer_status := Rules.link_status(p, p.answer)
		if answer_status.size() != 4 or answer_status.has(false):
			failures.append(p.id + ": link status for answer")
		var empty_status := Rules.link_status(p, ["", "", ""])
		if empty_status.size() != 4 or empty_status.has(true):
			failures.append(p.id + ": link status for empty slots")
		var reversed := [p.answer[2], p.answer[1], p.answer[0]]
		var true_count := 0
		for held in Rules.link_status(p, reversed):
			if held:
				true_count += 1
		if true_count != Rules.score(p, reversed):
			failures.append(p.id + ": link status count matches score")
	# Bridges built: practice records that hold a valid solved bridge.
	var none_built: Array = Rules.built(puzzles, {})
	if none_built.size() != puzzles.size() or none_built.has(true) or Rules.built_count(puzzles, {}) != 0:
		failures.append("built with empty records")
	var one := {"practice:3": {"slots": puzzles[3].answer.duplicate(), "attempts": 1, "hints": 0}}
	var one_built: Array = Rules.built(puzzles, one)
	if one_built[3] != true or Rules.built_count(puzzles, one) != 1:
		failures.append("built only index 3 for its answer record")
	var bad_type := {"practice:4": {"slots": "nope"}}
	var bad_words := {"practice:4": {"slots": ["bogus", "x", "y"]}}
	if Rules.built(puzzles, bad_type)[4] or Rules.built(puzzles, bad_words)[4]:
		failures.append("built rejects invalid records")
	var most := {}
	for i in range(puzzles.size()):
		if i != 2 and i != 9:
			most["practice:%d" % i] = {"slots": puzzles[i].answer.duplicate()}
	if Rules.next_unbuilt(puzzles, most, 0) != 2 or Rules.next_unbuilt(puzzles, most, 2) != 9 or Rules.next_unbuilt(puzzles, most, 9) != 2:
		failures.append("next_unbuilt skips built puzzles and wraps")
	var every := {}
	for i in range(puzzles.size()):
		every["practice:%d" % i] = {"slots": puzzles[i].answer.duplicate()}
	if Rules.next_unbuilt(puzzles, every, 4) != 5 or Rules.next_unbuilt(puzzles, every, puzzles.size() - 1) != 0:
		failures.append("next_unbuilt when all others are built")
	if Rules.next_unbuilt([], {}, 0) != 0:
		failures.append("next_unbuilt with no puzzles")
	if Rules.daily_index(21, 21) != 0 or Rules.daily_index(-1, 21) != 20:
		failures.append("daily index")
	if failures.is_empty():
		print("PASS 21 editorial graphs, score, tile rules, daily rotation, share format")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL ", f)
		quit(1)
