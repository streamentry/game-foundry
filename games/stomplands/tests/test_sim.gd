extends SceneTree
## 200 seeded random-policy games. Every state is checked for validity and each game
## must end in game over (or hit the move cap). Prints median moves and hatch count.
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Giants = preload("res://scripts/giants.gd")
const Prng = preload("res://scripts/prng.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Returns "" when the state is valid, otherwise a description of the problem.
func invalid_reason(st: Dictionary) -> String:
	var cells: Array = st["cells"]
	if cells.size() != Codes.CELLS:
		return "cell count"
	for v in cells:
		if int(v) < 0 or int(v) > Codes.RUBBLE:
			return "cell code %d" % int(v)
	var taken: Dictionary = {}
	var players: int = 0
	for g: Dictionary in st["giants"]:
		var r: int = int(g["r"])
		var c: int = int(g["c"])
		if r < 0 or c < 0 or r > 3 or c > 3:
			return "footprint out of bounds"
		if not bool(g["wild"]):
			players += 1
		for f in Giants.footprint(r, c):
			if taken.has(f):
				return "overlapping footprints"
			if int(cells[f]) != Codes.EMPTY:
				return "giant on top of a cell"
			taken[f] = true
	if players > 1:
		return "more than one player Giant"
	if players > 0 and int(st["hatch_move"]) < 0:
		return "player Giant without hatch"
	return ""


func _initialize() -> void:
	var lengths: Array = []
	var hatched: int = 0
	var capped: int = 0
	var invalid: int = 0
	var total_moves: int = 0
	for game_index in range(GAMES):
		var st: Dictionary = Rules.new_game(1000 + game_index * 7919)
		var policy: Dictionary = {"rng": Prng.seed_value(game_index + 99)}
		var moves: int = 0
		while not bool(st["over"]) and moves < MOVE_CAP:
			var order: Array = Codes.DIRS.duplicate()
			for i in range(order.size() - 1, 0, -1):
				var j: int = Prng.below(policy, i + 1)
				var tmp: Variant = order[i]
				order[i] = order[j]
				order[j] = tmp
			var moved: bool = false
			for dir in order:
				var next: Dictionary = Rules.apply_move(st, String(dir))
				if bool(next["changed"]):
					st = next
					moved = true
					break
			if not moved:
				break
			moves += 1
			var reason: String = invalid_reason(st)
			if reason != "":
				invalid += 1
				push_error("invalid state in game %d after move %d: %s" % [game_index, moves, reason])
		lengths.append(moves)
		total_moves += moves
		if int(st["hatch_move"]) >= 0:
			hatched += 1
		if not bool(st["over"]):
			capped += 1
	lengths.sort()
	var median: float = float(lengths[GAMES / 2 - 1] + lengths[GAMES / 2]) / 2.0
	expect(invalid == 0, "every state in every game is valid (%d invalid)" % invalid)
	expect(capped == 0, "every game ends in game over (%d hit the move cap)" % capped)
	print("Sim: median moves %.1f, mean %.1f, games that hatched a Giant %d of %d, capped %d" % [
		median, float(total_moves) / float(GAMES), hatched, GAMES, capped])
	print("Sim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
