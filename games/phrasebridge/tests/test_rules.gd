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
	if Rules.daily_index(21, 21) != 0 or Rules.daily_index(-1, 21) != 20:
		failures.append("daily index")
	if failures.is_empty():
		print("PASS 21 editorial graphs, score, tile rules, daily rotation, share format")
		quit(0)
	else:
		for f in failures:
			printerr("FAIL ", f)
		quit(1)
