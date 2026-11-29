extends SceneTree
## Seeded random-policy simulation: 200 games per pace, each run to game over or
## 2000 changing moves. Every state must stay valid. Prints median moves per pace.
## Run with:
##   godot --headless --path games/attention-span --script res://tests/test_sim.gd
const Rules = preload("res://scripts/rules.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var summary: Dictionary = {}
	for pace in ["standard", "gentle"]:
		var lengths: Array = []
		var capped: int = 0
		var rejected: int = 0
		for g in GAMES:
			var seed_value: int = 1000003 * (g + 1) + (17 if pace == "gentle" else 0)
			var rng := RandomNumberGenerator.new()
			rng.seed = seed_value
			var s: Dictionary = Rules.new_game(seed_value, {"pace": pace})
			var valid: bool = Rules.valid_state(s)
			expect(valid, "opening state valid (%s game %d)" % [pace, g])
			var moves: int = 0
			var guard: int = 0
			while not bool(s["over"]) and moves < MOVE_CAP and guard < 200000:
				guard += 1
				var dir: String = Rules.DIRECTIONS[rng.randi() % Rules.DIRECTIONS.size()]
				var r: Dictionary = Rules.apply_move(s, dir)
				if not bool(r["changed"]):
					rejected += 1
					continue
				s = r["state"]
				moves += 1
				if not Rules.valid_state(s):
					expect(false, "state invalid after move %d (%s game %d)" % [moves, pace, g])
					break
			if moves >= MOVE_CAP:
				capped += 1
			expect(bool(s["over"]) or moves >= MOVE_CAP, "game ends in game over or the cap (%s game %d)" % [pace, g])
			lengths.append(moves)
		lengths.sort()
		var median: int = int(lengths[lengths.size() / 2])
		var mean: float = 0.0
		for n in lengths:
			mean += float(n)
		mean /= float(lengths.size())
		summary[pace] = {"median": median, "mean": mean, "capped": capped}
		print("%s pace: median %d changing moves, mean %.1f, capped %d, no-op swipes %d" % [
			pace, median, mean, capped, rejected])
	expect(int(summary["standard"]["median"]) > 0 and int(summary["gentle"]["median"]) > 0,
		"both paces produce playable runs")
	expect(int(summary["gentle"]["median"]) >= int(summary["standard"]["median"]),
		"gentle pace lasts at least as long as standard on the same policy")
	print("Sim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
