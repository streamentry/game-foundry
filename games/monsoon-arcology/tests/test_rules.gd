extends SceneTree
## Pure rule checks for Monsoon Arcology (spec section 3.10).
const Rules = preload("res://scripts/rules.gd")
const Climate = preload("res://scripts/climate.gd")
const B = preload("res://tests/board_text.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	_test_slides()
	_test_merges()
	_test_climate()
	_test_wilt()
	_test_monsoon()
	_test_solar_and_cap()
	_test_win()
	_test_spawns()
	_test_no_change()
	_test_game_over()
	_test_immutability_and_determinism()
	_test_canonical()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_slides() -> void:
	var g: Array = B.grid(["1 1 . .", ". . . .", ". . . .", ". . . ."])
	var r: Dictionary = Rules.slide(g, "left", Climate.TEMPERATE)
	expect(B.text(r["grid"]) == "2 . . . | . . . . | . . . . | . . . .", "standard left slide merges a pair")
	expect(int(r["gained"]) == 4, "merging two seeds scores 2^2")
	g = B.grid(["1 1 1 1", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.slide(g, "left", Climate.TEMPERATE)["grid"]).begins_with("2 2 . . |"), "each tile merges at most once per move (left)")
	expect(B.text(Rules.slide(g, "right", Climate.TEMPERATE)["grid"]).begins_with(". . 2 2 |"), "right merges the trailing pair toward the edge")
	g = B.grid(["2 2 2 .", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.slide(g, "left", Climate.TEMPERATE)["grid"]).begins_with("3 2 . . |"), "leading cells merge first")
	g = B.grid(["1 1 2 2", ". . . .", ". . . .", ". . . ."])
	var chain: Dictionary = Rules.slide(g, "left", Climate.TEMPERATE)
	expect(B.text(chain["grid"]).begins_with("2 3 . . |"), "1 1 2 2 slides to 2 3 with merge-once")
	expect(int(chain["gained"]) == 12, "chain merge scores 4 + 8")
	g = B.grid(["1 2 . .", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.slide(g, "left", Climate.TEMPERATE)["grid"]).begins_with("1 2 . . |"), "unequal tiers do not merge")
	g = B.grid([". . . 1", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.slide(g, "left", Climate.TEMPERATE)["grid"]).begins_with("1 . . . |"), "a single tile slides to the edge")
	g = B.grid([". . . w", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.slide(g, "left", Climate.TEMPERATE)["grid"]).begins_with("w . . . |"), "water slides like a plant")


func _test_merges() -> void:
	var g: Array = B.grid(["w w . .", ". . . .", ". . . .", ". . . ."])
	var r: Dictionary = Rules.slide(g, "left", Climate.TEMPERATE)
	expect(B.text(r["grid"]).begins_with("w . . . |"), "Water + Water merges into one Water")
	expect(int(r["gained"]) == 4, "Water + Water scores +4")
	g = B.grid(["1 w . .", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.slide(g, "left", Climate.TEMPERATE)["grid"]).begins_with("1 w . . |"), "Water never merges with a plant (plant first)")
	g = B.grid(["w 1 . .", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.slide(g, "left", Climate.TEMPERATE)["grid"]).begins_with("w 1 . . |"), "Water never merges with a plant (water first)")
	var pair: Dictionary = Rules.merge_pair({"kind": "plant", "tier": 1}, {"kind": "plant", "tier": 1}, Climate.TEMPERATE)
	expect(int(pair["tile"]["tier"]) == 2, "temperate seed + seed makes a sprout")


func _test_climate() -> void:
	expect(Climate.season_at(0) == "temperate" and Climate.season_at(14) == "temperate", "moves 0-14 are Temperate")
	expect(Climate.season_at(15) == "heatwave" and Climate.season_at(29) == "heatwave", "moves 15-29 are Heatwave")
	expect(Climate.season_at(30) == "monsoon" and Climate.season_at(44) == "monsoon", "moves 30-44 are Monsoon")
	expect(Climate.season_at(45) == "solar" and Climate.season_at(59) == "solar", "moves 45-59 are Solar Bloom")
	expect(Climate.season_at(60) == "temperate" and Climate.season_at(75) == "heatwave", "the cycle repeats every 60 moves")
	var f: Dictionary = Climate.forecast(12)
	expect(f["name"] == "Heatwave" and int(f["moves_until"]) == 3, "forecast at 12 says Heatwave in 3 moves")
	f = Climate.forecast(0)
	expect(f["name"] == "Heatwave" and int(f["moves_until"]) == 15, "forecast at 0 says Heatwave in 15 moves")
	f = Climate.forecast(27)
	expect(f["name"] == "Monsoon" and int(f["moves_until"]) == 3, "forecast at 27 says Monsoon in 3 moves")
	f = Climate.forecast(59)
	expect(f["name"] == "Temperate" and int(f["moves_until"]) == 1, "forecast at 59 says Temperate in 1 move")


func _test_wilt() -> void:
	var g: Array = B.grid(["1 . . .", ". . . .", ". . . .", ". . . ."])
	var r: Dictionary = Rules.wilt_top_row(g)
	expect(B.text(r["grid"]).begins_with(". . . . |"), "unprotected top-row seed dies in Heatwave")
	expect(int(r["count"]) == 1, "wilt reports one plant")
	g = B.grid(["2 . . .", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.wilt_top_row(g)["grid"]).begins_with("1 . . . |"), "a sprout wilts to a seed")
	g = B.grid(["7 . . .", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.wilt_top_row(g)["grid"]).begins_with("7 . . . |"), "tier 7 and above is immune")
	g = B.grid(["1 w . .", ". . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.wilt_top_row(g)["grid"]).begins_with("1 w . . |"), "a seed touching Water on its side survives")
	g = B.grid(["1 . . .", ". . w .", ". . . .", ". . . ."])
	expect(B.text(Rules.wilt_top_row(g)["grid"]).begins_with(". . . . |"), "Water diagonal to a seed does not protect it")
	g = B.grid([". . . .", "1 . . .", ". . . .", ". . . ."])
	expect(B.text(Rules.wilt_top_row(g)["grid"]).begins_with(". . . . | 1"), "only row 0 wilts")
	var state: Dictionary = B.state_with(B.grid(["1 . . .", ". . . 2", ". . . .", ". . . ."]), 15)
	var res: Dictionary = Rules.apply_move(state, "left")
	expect(res["changed"] and int(res["events"]["wilted"]) == 1, "a Heatwave move wilts the top row")
	state = B.state_with(B.grid(["1 . . .", ". . . 2", ". . . .", ". . . ."]), 14)
	res = Rules.apply_move(state, "left")
	expect(int(res["events"]["wilted"]) == 0, "the same move in Temperate (move 14) does not wilt")


func _test_monsoon() -> void:
	var g: Array = B.grid(["3 . . .", "1 . . .", ". . . .", ". . . ."])
	var state: Dictionary = B.state_with(g, 30)
	var res: Dictionary = Rules.apply_move(state, "down")
	var out: Array = res["state"]["grid"]
	expect(res["changed"] and int(res["events"]["crushed"]) == 1, "mudslide crushes the seed below a tier 3 plant")
	expect(int(out[12]["tier"]) == 3, "after the mudslide the 3 settles on the bottom row")
	res = Rules.apply_move(B.state_with(B.grid(["3 . . .", "2 . . .", "2 . . .", ". . . ."]), 30), "down")
	out = res["state"]["grid"]
	expect(int(out[12]["tier"]) == 4, "second mudslide pass merges tiles made by the first pass")
	expect(int(res["state"]["score"]) == 24, "double-pass merges score 8 + 16")
	g = B.grid(["3 . . .", "1 . . 2", ". . . .", ". . . ."])
	var left: Dictionary = Rules.apply_move(B.state_with(g, 30), "left")
	var left_grid: Array = left["state"]["grid"]
	expect(int(left["events"]["crushed"]) == 0 and left_grid[4] != null and int(left_grid[4]["tier"]) == 1, "Monsoon non-Down swipes do not crush")


func _test_solar_and_cap() -> void:
	var p1: Dictionary = {"kind": "plant", "tier": 1}
	var t: Dictionary = Rules.merge_pair(p1, p1, Climate.SOLAR)
	expect(int(t["tile"]["tier"]) == 3 and int(t["gain"]) == 8, "Solar Bloom skips a tier (1+1 -> 3, scores 8)")
	var p10: Dictionary = {"kind": "plant", "tier": 10}
	t = Rules.merge_pair(p10, p10, Climate.SOLAR)
	expect(int(t["tile"]["tier"]) == 11 and int(t["gain"]) == 2048, "Solar Bloom caps at tier 11")
	t = Rules.merge_pair(p10, p10, Climate.TEMPERATE)
	expect(int(t["tile"]["tier"]) == 11, "Temperate 10+10 makes tier 11")
	var p11: Dictionary = {"kind": "plant", "tier": 11}
	expect(Rules.merge_pair(p11, p11, Climate.TEMPERATE).is_empty(), "tier 11 never merges")
	expect(Rules.merge_pair(p11, p11, Climate.SOLAR).is_empty(), "tier 11 never merges in Solar Bloom")
	var g: Array = B.grid(["1 1 . .", ". . . .", ". . . .", ". . . ."])
	var solar: Dictionary = Rules.apply_move(B.state_with(g, 45), "left")
	expect(B.text(solar["state"]["grid"]).begins_with("3 . . . |"), "Solar Bloom move produces a tier 3")


func _test_win() -> void:
	var g: Array = B.grid(["9 9 . .", ". . . .", ". . . .", ". . . ."])
	var first: Dictionary = Rules.apply_move(B.state_with(g, 0), "left")
	expect(bool(first["state"]["won"]) and bool(first["events"]["won_now"]), "first Arcology sets the win flag")
	var second: Dictionary = Rules.apply_move(first["state"], "right")
	expect(second["changed"] and bool(second["state"]["won"]) and not bool(second["events"]["won_now"]), "win flag persists and does not repeat")
	var lower: Dictionary = Rules.apply_move(B.state_with(B.grid(["8 8 . .", ". . . .", ". . . .", ". . . ."]), 0), "left")
	expect(not bool(lower["state"]["won"]), "tier 9 is not a win")


func _test_spawns() -> void:
	expect(Climate.spawn_kind("temperate", 79) == "seed" and Climate.spawn_kind("temperate", 80) == "sprout", "temperate seed/sprout boundary")
	expect(Climate.spawn_kind("temperate", 89) == "sprout" and Climate.spawn_kind("temperate", 90) == "water", "temperate sprout/water boundary")
	expect(Climate.spawn_kind("monsoon", 69) == "seed" and Climate.spawn_kind("monsoon", 70) == "sprout", "monsoon seed/sprout boundary")
	expect(Climate.spawn_kind("monsoon", 79) == "sprout" and Climate.spawn_kind("monsoon", 80) == "water", "monsoon sprout/water boundary")
	var water: int = 0
	var seeds: int = 0
	var total: int = 2000
	for i in range(total):
		var g: Array = B.grid([". . . 1", ". . . .", ". . . .", ". . . ."])
		var res: Dictionary = Rules.apply_move(B.state_with(g, 30, (i + 1) * 2654435), "left")
		var kind: String = str(res["events"]["spawned"])
		if kind == "water":
			water += 1
		elif kind == "seed":
			seeds += 1
	var water_rate: float = float(water) / total
	var seed_rate: float = float(seeds) / total
	expect(water_rate > 0.15 and water_rate < 0.25, "monsoon water spawn rate near 20 percent (%.3f)" % water_rate)
	expect(seed_rate > 0.66 and seed_rate < 0.74, "monsoon seed spawn rate near 70 percent (%.3f)" % seed_rate)


func _test_no_change() -> void:
	var state: Dictionary = B.state_with(B.grid(["1 2 . .", ". . . .", ". . . .", ". . . ."]), 14, 999)
	var before: String = JSON.stringify(state)
	var res: Dictionary = Rules.apply_move(state, "left")
	expect(not res["changed"], "a move that changes nothing reports changed=false")
	expect(JSON.stringify(res["state"]) == before, "a no-change move returns an identical state")
	expect(str(res["events"]["spawned"]) == "", "a no-change move spawns nothing")
	expect(int(res["state"]["moves"]) == 14, "a no-change move does not advance the season counter")
	expect(not Rules.apply_move(state, "sideways")["changed"], "an unknown direction changes nothing")


func _test_game_over() -> void:
	var full: Array = B.grid(["1 2 1 2", "2 1 2 1", "1 2 1 2", "2 1 2 1"])
	var state: Dictionary = B.state_with(full, 0)
	expect(bool(state["over"]) and not Rules.has_legal_move(state), "a full board with no merges is game over")
	for d in ["up", "down", "left", "right"]:
		expect(not Rules.apply_move(state, d)["changed"], "game-over board ignores %s" % d)
	var open: Array = B.grid(["1 2 1 2", "2 1 2 1", "1 2 1 2", "2 1 2 2"])
	expect(not bool(B.state_with(open, 0)["over"]), "a board with one merge is not game over")


func _test_immutability_and_determinism() -> void:
	var state: Dictionary = Rules.new_game(77)
	var snapshot: String = JSON.stringify(state)
	var a: Dictionary = Rules.apply_move(state, "left")
	expect(JSON.stringify(state) == snapshot, "apply_move never changes its input")
	var b: Dictionary = Rules.apply_move(state, "left")
	expect(JSON.stringify(a) == JSON.stringify(b), "same state and move give the same result")
	expect(JSON.stringify(Rules.new_game(42)) == JSON.stringify(Rules.new_game(42)), "same seed gives the same game")
	expect(JSON.stringify(Rules.new_game(42)) != JSON.stringify(Rules.new_game(43)), "different seeds give different games")
	var sequence: Array = ["left", "down", "right", "up", "left", "down"]
	var s1: Dictionary = Rules.new_game(5)
	var s2: Dictionary = Rules.new_game(5)
	for d in sequence:
		s1 = Rules.apply_move(s1, d)["state"]
		s2 = Rules.apply_move(s2, d)["state"]
	expect(JSON.stringify(s1) == JSON.stringify(s2), "a seeded move sequence replays exactly")


func _test_canonical() -> void:
	var state: Dictionary = Rules.new_game(9)
	expect(not Rules.canonical(state).is_empty(), "a fresh game is valid")
	var text: String = JSON.stringify(state)
	var reparsed: Variant = JSON.parse_string(text)
	var clean: Dictionary = Rules.canonical(reparsed)
	expect(not clean.is_empty() and JSON.stringify(clean) == JSON.stringify(state), "a JSON round trip is canonical")
	var bad: Dictionary = state.duplicate(true)
	bad["grid"] = bad["grid"].slice(0, 15)
	expect(Rules.canonical(bad).is_empty(), "a short grid is rejected")
	bad = state.duplicate(true)
	bad["grid"][0] = {"kind": "plant", "tier": 12}
	expect(Rules.canonical(bad).is_empty(), "tier 12 is rejected")
	bad = state.duplicate(true)
	bad["rng"] = 0
	expect(Rules.canonical(bad).is_empty(), "a zero RNG state is rejected")
	bad = B.state_with(B.grid(["10 . . .", ". . . .", ". . . .", ". . . ."]), 3)
	bad["won"] = false
	expect(Rules.canonical(bad).is_empty(), "an Arcology without a win flag is rejected")
	bad = state.duplicate(true)
	bad["moves"] = 2.5
	expect(Rules.canonical(bad).is_empty(), "a fractional move count is rejected")
