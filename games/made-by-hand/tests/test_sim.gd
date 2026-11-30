extends SceneTree
## Seeded random-policy simulation: 200 games, each ends in game over or 2000 moves.
## Every intermediate state is validated. Prints the median run length.
const Rules = preload("res://scripts/rules.gd")
const GAMES: int = 200
const LIMIT: int = 2000

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var policy: RandomNumberGenerator = RandomNumberGenerator.new()
	policy.seed = 20261129
	var lengths: Array = []
	var events: Dictionary = {"merge": 0, "bait": 0, "bloat": 0, "eject": 0}
	for g in range(GAMES):
		var state: Dictionary = Rules.new_game(1000 + g)
		expect(Rules.valid_state(state), "game %d opens valid" % g)
		var steps: int = 0
		while not bool(state["over"]) and steps < LIMIT:
			var start: int = policy.randi() % Rules.DIRECTIONS.size()
			var applied: bool = false
			for k in range(Rules.DIRECTIONS.size()):
				var dir: String = Rules.DIRECTIONS[(start + k) % Rules.DIRECTIONS.size()]
				var result: Dictionary = Rules.apply_move(state, dir)
				if bool(result["changed"]):
					for event in result["events"]:
						events[event["type"]] += 1
					state = result["state"]
					applied = true
					break
			if not applied:
				break
			steps += 1
			expect(Rules.valid_state(state, false), "game %d step %d is valid" % [g, steps])
		expect(bool(state["over"]) or steps >= LIMIT, "game %d ended by game over or the move limit" % g)
		expect(Rules.valid_state(state, true), "game %d final state valid with history" % g)
		lengths.append(int(state["moves"]))
	lengths.sort()
	var median: float = (float(lengths[GAMES / 2 - 1]) + float(lengths[GAMES / 2])) / 2.0
	print("Sim: %d games, median moves %.1f, min %d, max %d" % [GAMES, median, lengths[0], lengths[GAMES - 1]])
	print("Sim events: merges %d, bait %d, bloats %d, ejections %d" % [events["merge"], events["bait"], events["bloat"], events["eject"]])
	print("Sim: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
