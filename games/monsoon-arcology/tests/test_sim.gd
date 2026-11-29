extends SceneTree
## 200 seeded random-policy games: every state stays valid, every game ends,
## and the reported stats are printed for playtest planning.
const Rules = preload("res://scripts/rules.gd")
const Climate = preload("res://scripts/climate.gd")
const GAMES: int = 200
const MOVE_CAP: int = 2000
const ATTEMPT_CAP: int = 20000
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var lengths: Array = []
	var top_tiers: Dictionary = {}
	var wins: int = 0
	var over_count: int = 0
	var invalid: int = 0
	var seasons_seen: Dictionary = {}
	var rng: int = 0x2545F491
	for game_index in range(GAMES):
		var state: Dictionary = Rules.new_game(game_index * 7919 + 17)
		var attempts: int = 0
		while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP and attempts < ATTEMPT_CAP:
			attempts += 1
			rng = Rules.xorshift(rng)
			var direction: String = Rules.SWIPE_DIRECTIONS[rng % 4]
			var before: String = JSON.stringify(state)
			var result: Dictionary = Rules.apply_move(state, direction)
			if JSON.stringify(state) != before:
				invalid += 1
			if not bool(result["changed"]):
				continue
			state = result["state"]
			seasons_seen[Climate.season_at(int(state["moves"]) - 1)] = true
			if Rules.canonical(state).is_empty():
				invalid += 1
		if bool(state["over"]):
			over_count += 1
		if bool(state["won"]):
			wins += 1
		lengths.append(int(state["moves"]))
		var top: int = int(state["max_tier"])
		top_tiers[top] = int(top_tiers.get(top, 0)) + 1
	lengths.sort()
	var median: float = float(lengths[GAMES / 2])
	expect(invalid == 0, "every state in every game is valid and immutable (%d problems)" % invalid)
	expect(over_count == GAMES, "every game ends in game over or the move cap")
	expect(seasons_seen.size() == 4, "random play reaches all four seasons")
	print("Sim: %d games, median changing moves %.0f, min %d, max %d" % [GAMES, median, lengths[0], lengths[GAMES - 1]])
	print("Sim: game over %d of %d, Arcology reached in %d games" % [over_count, GAMES, wins])
	var tiers: Array = top_tiers.keys()
	tiers.sort()
	var parts: Array = []
	for t in tiers:
		parts.append("tier %d: %d" % [t, top_tiers[t]])
	print("Sim: best tier distribution: " + ", ".join(PackedStringArray(parts)))
	print("Sim checks: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
