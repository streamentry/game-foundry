extends SceneTree
## Seeded random-policy simulation: 200 games, each ends in game over or hits 2000
## moves. Every intermediate state must pass Rules.valid_state. Prints the median
## run length, which the research stop rule uses (median under 30 is too punishing).
const Rules = preload("res://scripts/rules.gd")
const GAMES: int = 200
const MAX_MOVES: int = 2000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var lengths: Array = []
	var capped: int = 0
	var axis_uses: int = 0
	var rng := RandomNumberGenerator.new()
	for g in GAMES:
		var s: Dictionary = Rules.new_game(1000 + g * 7919)
		expect(Rules.valid_state(s), "game %d opens in a valid state" % g)
		rng.seed = g + 1
		var moves: int = 0
		while not bool(s["over"]) and moves < MAX_MOVES:
			var legal: Array = Rules.legal_moves(s)
			if legal.is_empty():
				expect(false, "game %d has no legal move but is not over" % g)
				break
			var dir: String = str(legal[rng.randi_range(0, legal.size() - 1)])
			var before: Dictionary = s
			s = Rules.apply_move(s, dir)
			expect(bool(s["changed"]), "game %d chose a legal move that changed the board" % g)
			expect(Rules.valid_state(s), "game %d state invalid after %s" % [g, dir])
			expect(int(s["moves"]) == int(before["moves"]) + 1, "game %d counts moves" % g)
			if not s["blocked"].is_empty():
				axis_uses += 1
			moves += 1
		if not bool(s["over"]):
			capped += 1
		lengths.append(moves)
	lengths.sort()
	var median: int = int(lengths[lengths.size() / 2])
	var total: int = 0
	for m in lengths:
		total += int(m)
	print("Simulation: %d games, median %d moves, mean %.1f, capped %d, swipes that refused tiles %d" % [
		GAMES, median, float(total) / GAMES, capped, axis_uses])
	print("Sim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
