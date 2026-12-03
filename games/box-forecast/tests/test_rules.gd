extends SceneTree
const Rules = preload("res://scripts/rules.gd")

func _initialize() -> void:
	var puzzles := Rules.load_puzzles()
	if puzzles.size() != 24:
		push_error("wrong fixture count")
		quit(1)
		return
	for p in puzzles:
		var rolls: Array = p["rolls"]
		if Rules.count(511, rolls, 0, {}) != int(p["solutions"]):
			push_error("solution count mismatch")
			quit(1)
			return
		var opening: Array[int] = Rules.safe_count(511, rolls, 0)
		var legal_openings: Array[int] = Rules.legal(511, int(rolls[0]))
		var brute_safe := 0
		for subset in legal_openings:
			if Rules.count(511 ^ subset, rolls, 1, {}) > 0:
				brute_safe += 1
		if opening[1] != legal_openings.size() or opening[0] != brute_safe:
			push_error("safe_count mismatch")
			quit(1)
			return
		if not (opening[0] > 0 and opening[0] < opening[1]):
			push_error("opening should have both safe and losing choices")
			quit(1)
			return
		var mask := 511
		for i in range(rolls.size()):
			var move := Rules.hint(mask, rolls, i)
			if move == 0 or Rules.tile_sum(move) != int(rolls[i]) or (mask & move) != move:
				push_error("invalid hint")
				quit(1)
				return
			mask ^= move
		if mask != 0:
			push_error("not solved")
			quit(1)
			return
	print("PASS 24 perfect forecasts")
	quit(0)
