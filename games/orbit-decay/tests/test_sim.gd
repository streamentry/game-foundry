extends SceneTree
## 200 seeded random-policy games: every state must stay valid until game over or 2000 moves.
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var lengths: Array = []
	var kessler_total: int = 0
	var invalid: int = 0
	var capped: int = 0
	var stalled: int = 0
	var rng := RandomNumberGenerator.new()
	for g in 200:
		rng.seed = 1000 + g
		var state: Dictionary = Rules.new_game(1000 + g)
		var steps: int = 0
		while not bool(state["over"]) and steps < 2000:
			var legal: Array = Rules.legal_moves(state["cells"], int(state["fuel"]))
			if legal.is_empty():
				break
			var pick: String = String(legal[rng.randi() % legal.size()])
			state = Rules.apply_move(state, pick)
			steps += 1
			if not Rules.is_valid(state) or Rules.debris_count(state) > 24:
				invalid += 1
				break
		if not bool(state["over"]):
			if steps >= 2000:
				capped += 1
			else:
				stalled += 1
		kessler_total += int(state["kessler"])
		lengths.append(int(state["moves"]))
	lengths.sort()
	var median: int = int(lengths[lengths.size() / 2])
	expect(invalid == 0, "every simulated state stays valid (invalid: %d)" % invalid)
	print("Sim: median moves %d, min %d, max %d over 200 games" % [median, lengths[0], lengths[lengths.size() - 1]])
	print("Sim: games capped at 2000 moves %d, stalled without a legal move %d" % [capped, stalled])
	print("Sim: Kessler collisions %d total" % kessler_total)
	print("Sim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
