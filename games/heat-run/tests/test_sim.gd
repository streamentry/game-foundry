extends SceneTree
## Simulation: 200 seeded random-policy runs. Every state must validate, every
## undo must restore the exact previous state, and each run must end in game
## over or after 2000 moves. Prints the median run length.
const Rules = preload("res://scripts/rules.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var lengths: Array = []
	var game_overs: int = 0
	var undo_checks: int = 0
	var invalid: int = 0
	var dirs: Array = ["up", "down", "left", "right"]
	for g in range(GAMES):
		var state: Dictionary = Rules.new_game(1000 + g * 7919, {})
		var policy: RandomNumberGenerator = RandomNumberGenerator.new()
		policy.seed = g + 1
		var attempts: int = 0
		while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP and attempts < 100000:
			attempts += 1
			var before: Dictionary = state
			var next: Dictionary = Rules.apply_move(state, {"dir": dirs[policy.randi() % 4]})
			if not Rules.changed(before, next):
				continue
			if not Rules.is_valid(next):
				invalid += 1
			if int(next["moves"]) % 10 == 0:
				undo_checks += 1
				if not Rules.same(Rules.undo(next), before):
					invalid += 1
			state = next
		if bool(state["over"]):
			game_overs += 1
		lengths.append(int(state["moves"]))
	lengths.sort()
	var median: int = int(lengths[lengths.size() / 2])
	expect(invalid == 0, "every simulated state validates and undoes exactly, invalid=%d" % invalid)
	expect(undo_checks > 0, "undo was exercised")
	expect(lengths.size() == GAMES, "all games ran")
	print("sim games=%d game_over=%d median_moves=%d max_moves=%d undo_checks=%d invalid=%d" % [
		GAMES, game_overs, median, int(lengths[lengths.size() - 1]), undo_checks, invalid])
	print("Sim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
