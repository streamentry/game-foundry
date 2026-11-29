extends SceneTree
## Rule coverage for Orbit Decay. Geometry uses preview() (no spawn, no drift);
## spawn, drift, fuel and game-over tests use the public API.
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func blank() -> Array:
	var a: Array = []
	for i in 24:
		a.append(0)
	return a


func at(ring: int, sector: int) -> int:
	return ring * 8 + sector


func json(state: Dictionary) -> String:
	return JSON.stringify(state)


func count_nonzero(cells: Array) -> int:
	var n: int = 0
	for v in cells:
		if int(v) != 0:
			n += 1
	return n


## Full board where a thrust merge is reachable only after 4 turns (either direction).
func reach_board() -> Array:
	var reach: Array = []
	for ring in 3:
		for sector in 8:
			if ring == 0:
				reach.append(3 if sector == 4 else (1 if sector % 2 == 0 else 2))
			elif ring == 1:
				reach.append(3 if sector == 0 else 5)
			else:
				reach.append(4)
	return reach


## Full board with a thrust merge available now (ring 1 sector 0 pairs with ring 0 sector 0).
func merge_board() -> Array:
	var merge: Array = []
	for ring in 3:
		for sector in 8:
			if ring == 0:
				merge.append(1 if sector % 2 == 0 else 2)
			elif ring == 1:
				merge.append(1 if sector == 0 else 3)
			else:
				merge.append(4)
	return merge


func locked_board() -> Array:
	var locked: Array = []
	for ring in 3:
		for sector in 8:
			if ring == 0:
				locked.append(1 if sector % 2 == 0 else 2)
			elif ring == 1:
				locked.append(3)
			else:
				locked.append(4)
	return locked


func _initialize() -> void:
	_test_rotation()
	_test_radial_merge()
	_test_kessler()
	_test_debris_and_broom()
	_test_spawns()
	_test_moves_and_game_over()
	_test_immutability_determinism()
	_test_game_over_rule()
	_test_fuel()
	_test_saved_fields()
	_test_game_over_sees_drift()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_rotation() -> void:
	var c: Array = blank()
	c[at(0, 0)] = 1
	var p: Dictionary = Rules.preview(c, "left")
	expect(bool(p["changed"]) and p["cells"][at(0, 6)] == 1, "left turns ring 0 counter-clockwise by 2")
	expect(Rules.preview(c, "right")["cells"][at(0, 2)] == 1, "right turns ring 0 clockwise by 2")
	c = blank()
	c[at(1, 0)] = 5
	expect(Rules.preview(c, "left")["cells"][at(1, 7)] == 5, "ring 1 turns by one sector counter-clockwise")
	expect(Rules.preview(c, "right")["cells"][at(1, 1)] == 5, "ring 1 turns by one sector clockwise")
	c = blank()
	c[at(2, 3)] = 4
	var r2: Dictionary = Rules.preview(c, "left")
	expect(not bool(r2["changed"]) and r2["cells"] == c, "ring 2 never rotates; no change means no move")
	c = blank()
	c[at(0, 0)] = 1
	c[at(0, 1)] = 1
	var p2: Dictionary = Rules.preview(c, "right")
	expect(p2["cells"][at(0, 2)] == 1 and p2["cells"][at(0, 3)] == 1 and int(p2["gain"]) == 0,
		"rotation never merges equal neighbours")
	c = blank()
	c[at(0, 0)] = -2
	expect(Rules.preview(c, "left")["cells"][at(0, 6)] == -2, "broom rotates like a tile")
	c = blank()
	c[at(0, 4)] = -1
	expect(Rules.preview(c, "right")["cells"][at(0, 6)] == -1, "debris is carried by a turning ring")


func _test_radial_merge() -> void:
	var c: Array = blank()
	c[at(0, 3)] = 2
	var p: Dictionary = Rules.preview(c, "up")
	expect(p["cells"][at(2, 3)] == 2 and p["cells"][at(0, 3)] == 0, "up thrusts a piece outward to the free ring")
	c = blank()
	c[at(2, 3)] = 2
	expect(Rules.preview(c, "down")["cells"][at(0, 3)] == 2, "down thrusts a piece inward")
	# Leading-first line [3,2,2]: the trailing pair merges once into 3,3.
	c = blank()
	c[at(2, 0)] = 3
	c[at(1, 0)] = 2
	c[at(0, 0)] = 2
	var m: Dictionary = Rules.preview(c, "up")
	expect(m["cells"][at(2, 0)] == 3 and m["cells"][at(1, 0)] == 3 and m["cells"][at(0, 0)] == 0,
		"up: [3,2,2] merges the trailing pair once only")
	expect(int(m["gain"]) == 8, "merge adds the new tile value (8)")
	c = blank()
	c[at(0, 2)] = 1
	c[at(1, 2)] = 1
	c[at(2, 2)] = 1
	m = Rules.preview(c, "up")
	expect(m["cells"][at(2, 2)] == 2 and m["cells"][at(1, 2)] == 1 and m["cells"][at(0, 2)] == 0,
		"three equal tiles: only one merge per move")
	c = blank()
	c[at(2, 5)] = 8
	c[at(1, 5)] = 8
	expect(not bool(Rules.preview(c, "up")["changed"]), "tier 8 does not merge")


func _test_kessler() -> void:
	var c: Array = blank()
	c[at(2, 2)] = 6
	c[at(0, 2)] = 5
	var p: Dictionary = Rules.preview(c, "up")
	expect(int(p["kessler"]) == 1, "tier 5 slides into tier 6: one Kessler collision")
	expect(p["cells"][at(2, 2)] == -1 and p["cells"][at(1, 2)] == -1 and p["cells"][at(0, 2)] == 0,
		"both shattered cells become debris and the mover is gone")
	c = blank()
	c[at(0, 4)] = 4
	c[at(2, 4)] = 5
	expect(int(Rules.preview(c, "down")["kessler"]) == 1, "inward Kessler collision also triggers")
	c = blank()
	c[at(2, 6)] = 6
	c[at(1, 6)] = 3
	expect(int(Rules.preview(c, "up")["kessler"]) == 0, "mover tier below 4 never triggers")
	c = blank()
	c[at(2, 1)] = 5
	c[at(0, 1)] = 5
	var eq: Dictionary = Rules.preview(c, "up")
	expect(int(eq["kessler"]) == 0 and eq["cells"][at(2, 1)] == 6, "equal tiers merge, no Kessler")
	c = blank()
	c[at(2, 7)] = -1
	c[at(0, 7)] = 5
	expect(int(Rules.preview(c, "up")["kessler"]) == 0 and Rules.preview(c, "up")["cells"][at(1, 7)] == 5,
		"debris blocks a mover without collision")
	# Only one free cell: the collision still happens, but fewer than two extra debris appear.
	var full: Array = []
	for ring in 3:
		for sector in 8:
			full.append(1 + (ring % 2))
	full[at(0, 2)] = 5
	full[at(1, 2)] = 0
	full[at(2, 2)] = 6
	var after: Dictionary = Rules.apply_move(Rules.state_from_cells(full, 99), "up")
	expect(int(after["last_kessler"]) == 1 and Rules.debris_count(after) == 3,
		"full-board collision reported; only one free cell so fewer extra debris")
	var open: Array = blank()
	open[at(2, 2)] = 6
	open[at(0, 2)] = 5
	var ap: Dictionary = Rules.apply_move(Rules.state_from_cells(open, 7), "up")
	expect(Rules.debris_count(ap) == 4 and int(ap["kessler"]) == 1, "a collision leaves four debris in total")


func _test_debris_and_broom() -> void:
	var c: Array = blank()
	c[at(2, 0)] = -1
	expect(Rules.drift_debris(c)[at(2, 1)] == -1 and Rules.drift_debris(c)[at(2, 0)] == 0,
		"debris drifts one sector clockwise")
	c[at(2, 1)] = 2
	var d: Array = Rules.drift_debris(c)
	expect(d[at(2, 1)] == -1 and d[at(2, 0)] == 0, "debris destroys a tier 2 tile")
	c = blank()
	c[at(2, 0)] = -1
	c[at(2, 1)] = 3
	d = Rules.drift_debris(c)
	expect(d[at(2, 0)] == -1 and d[at(2, 1)] == 3, "tier 3 blocks debris")
	c = blank()
	c[at(2, 0)] = -1
	c[at(2, 1)] = -1
	d = Rules.drift_debris(c)
	expect(d[at(2, 0)] == -1 and d[at(2, 1)] == 0 and d[at(2, 2)] == -1, "debris blocked by debris")
	# A broom entering debris in a radial slide clears all debris in that ring only.
	c = blank()
	c[at(1, 2)] = -1
	c[at(2, 2)] = -2
	c[at(0, 6)] = -1
	var b: Dictionary = Rules.preview(c, "down")
	expect(bool(b["changed"]) and int(b["broom"]) == 1, "broom slides into debris and is used up")
	expect(b["cells"][at(1, 2)] == 0 and b["cells"][at(2, 2)] == 0, "that ring's debris cleared, broom gone")
	expect(b["cells"][at(0, 6)] == -1, "debris in other rings survive the sweep")
	c = blank()
	c[at(2, 0)] = -2
	c[at(1, 0)] = -2
	var bb: Dictionary = Rules.preview(c, "down")
	expect(bb["cells"][at(0, 0)] == -2 and bb["cells"][at(1, 0)] == -2 and bb["cells"][at(2, 0)] == 0,
		"brooms never merge")


func _test_spawns() -> void:
	var c: Array = blank()
	for sector in 8:
		c[at(0, sector)] = 1
	c[at(0, 4)] = 0
	for sector in 8:
		c[at(1, sector)] = 1
		c[at(2, sector)] = 1
	expect(Rules.spawn_piece(Rules.state_from_cells(c, 5))["cells"][at(0, 4)] != 0,
		"spawn prefers the empty ring 0 cell")
	c[at(1, 6)] = 0
	c[at(0, 4)] = 1
	expect(Rules.spawn_piece(Rules.state_from_cells(c, 5))["cells"][at(1, 6)] != 0,
		"spawn falls back to ring 1 when ring 0 is full")
	c = blank()
	for sector in 8:
		c[at(0, sector)] = 1
		c[at(1, sector)] = 1
		c[at(2, sector)] = 1
	c[at(2, 0)] = 0
	expect(Rules.spawn_piece(Rules.state_from_cells(c, 5))["cells"][at(2, 0)] != 0,
		"spawn falls back to ring 2 last")
	var tier2: int = 0
	var seed_value: int = 1234567
	var total: int = 4000
	for i in total:
		var st: Dictionary = Rules.spawn_piece(Rules.state_from_cells(blank(), seed_value))
		seed_value = int(st["rng"])
		if int(st["cells"].max()) == 2:
			tier2 += 1
	var share: float = float(tier2) / float(total)
	expect(share > 0.07 and share < 0.13, "MicroSat share near 10%% (got %.3f)" % share)
	var brooms: int = 0
	var base: Array = blank()
	base[at(2, 0)] = -1
	seed_value = 7654321
	for i in total:
		var st2: Dictionary = Rules.spawn_piece(Rules.state_from_cells(base, seed_value))
		seed_value = int(st2["rng"])
		if st2["cells"].has(-2):
			brooms += 1
	var broom_share: float = float(brooms) / float(total)
	expect(broom_share > 0.05 and broom_share < 0.11, "broom share near 8%% while debris exists (got %.3f)" % broom_share)
	var no_debris_brooms: int = 0
	seed_value = 42
	for i in total:
		var st3: Dictionary = Rules.spawn_piece(Rules.state_from_cells(blank(), seed_value))
		seed_value = int(st3["rng"])
		if st3["cells"].has(-2):
			no_debris_brooms += 1
	expect(no_debris_brooms == 0, "no brooms spawn without debris on the board")


func _test_moves_and_game_over() -> void:
	var c: Array = blank()
	c[at(2, 0)] = 1
	var st: Dictionary = Rules.state_from_cells(c, 77)
	var nothing: Dictionary = Rules.apply_move(st, "left")
	expect(not bool(nothing["last_changed"]), "move that changes nothing reports changed=false")
	expect(nothing["rng"] == st["rng"] and nothing["moves"] == st["moves"] and nothing["cells"] == st["cells"],
		"no-change move spawns nothing and keeps the rng")
	var lk: Dictionary = Rules.state_from_cells(locked_board(), 3)
	expect(bool(lk["over"]), "fully locked board is game over")
	expect(Rules.legal_moves(locked_board()).is_empty(), "no legal moves on locked board")
	var lo: Dictionary = Rules.apply_move(lk, "up")
	expect(not bool(lo["last_changed"]) and bool(lo["over"]), "moves on a locked board change nothing")
	expect(not bool(Rules.state_from_cells(c, 1)["over"]), "sparse board with a movable tile is not over")
	var one: Dictionary = Rules.apply_move(Rules.state_from_cells(blank_with_tile(), 11), "left")
	expect(bool(one["last_changed"]) and int(one["moves"]) == 1, "a changing move counts one move")
	var fresh: Dictionary = Rules.new_game(12345)
	expect(count_nonzero(fresh["cells"]) == 2, "new game starts with two launches")
	expect(Rules.is_valid(fresh) and int(fresh["fuel"]) == Rules.FUEL_MAX, "new game is a valid state with full fuel")


func blank_with_tile() -> Array:
	var a: Array = blank()
	a[at(0, 0)] = 1
	return a


func _test_immutability_determinism() -> void:
	var st: Dictionary = Rules.new_game(2024)
	var before: String = json(st)
	var out: Dictionary = Rules.apply_move(st, "left")
	expect(json(st) == before, "apply_move never mutates its input")
	expect(json(out) != before, "apply_move returns a new state")
	expect(json(Rules.apply_move(st, "up")) == json(Rules.apply_move(st, "up")),
		"same state and move give the same result")
	var x: Dictionary = Rules.new_game(31337)
	var y: Dictionary = Rules.new_game(31337)
	var dirs: Array = ["left", "right", "up", "down"]
	var same: bool = true
	for step in 200:
		var pick: String = String(dirs[(step * 3) % 4])
		x = Rules.apply_move(x, pick)
		y = Rules.apply_move(y, pick)
		if json(x) != json(y):
			same = false
	expect(same, "same seed and same moves stay identical for 200 steps")
	expect(Rules.is_valid(JSON.parse_string(json(x))), "state survives a JSON round trip")
	var first: Dictionary = Rules.apply_move(x, "right")
	var replay: Dictionary = Rules.apply_move(x, "right")
	expect(json(first) == json(replay), "repeating a move from the same state cannot reroll the spawn")
	expect(Rules.from_json({"version": 1}).is_empty(), "malformed state is rejected")


func _test_game_over_rule() -> void:
	var reach: Array = reach_board()
	# Fuel 2 cannot reach the merge (4 turns): game over. Fuel 4 can: not over.
	expect(bool(Rules.state_from_cells(reach, 5)["over"]), "reach board with 2 fuel is game over")
	expect(not Rules.is_over(reach, 4), "reach board with 4 fuel (not reachable in play) is not game over")
	var turned: Array = reach
	for k in 4:
		turned = Rules.preview(turned, "right")["cells"]
	expect(bool(Rules.preview(turned, "up")["changed"]), "after four turns the thrust merge is available")
	expect(bool(Rules.state_from_cells(locked_board(), 6)["over"]), "full board with no thrust at any alignment is game over")
	var holed: Array = locked_board()
	holed[0] = 0
	expect(not bool(Rules.state_from_cells(holed, 6)["over"]), "a non-full board is never game over")
	var over_state: Dictionary = Rules.state_from_cells(locked_board(), 6)
	expect(not bool(Rules.apply_move(over_state, "left")["last_changed"]), "no move is applied after game over")
	var rot: Dictionary = Rules.apply_move(Rules.state_from_cells(merge_board(), 5, 2), "left")
	expect(bool(rot["last_changed"]) and count_nonzero(rot["cells"]) == 24, "full-board rotation with fuel is legal and spawns nothing")


func _test_fuel() -> void:
	var reach: Array = reach_board()
	var merge: Array = merge_board()
	# Fuel is spent only by a rotation on a full board, and the rotation spawns nothing.
	var full: Dictionary = Rules.state_from_cells(merge, 5, 2)
	var turned: Dictionary = Rules.apply_move(full, "left")
	expect(bool(turned["last_changed"]) and int(turned["fuel"]) == 1 and int(turned["moves"]) == 1,
		"a full-board rotation costs 1 fuel")
	expect(count_nonzero(turned["cells"]) == 24, "a fuelled rotation spawns nothing")
	var open: Array = blank()
	open[at(0, 0)] = 1
	var free_turn: Dictionary = Rules.apply_move(Rules.state_from_cells(open, 5, 0), "left")
	expect(bool(free_turn["last_changed"]) and int(free_turn["fuel"]) == 0, "a rotation on a board with space is free")
	# At 0 fuel a full-board rotation is refused, while thrust still works.
	var empty_tank: Dictionary = Rules.state_from_cells(merge, 6, 0)
	expect(not bool(empty_tank["over"]), "a full board with a thrust merge now is not over, even with no fuel")
	expect(not bool(Rules.apply_move(empty_tank, "left")["last_changed"]), "no fuel refuses a full-board rotation")
	expect(bool(Rules.apply_move(empty_tank, "up")["last_changed"]), "thrust still works with no fuel")
	expect(Rules.rotation_blocked(empty_tank) and not Rules.rotation_blocked(Rules.state_from_cells(merge, 6, 1)),
		"rotation_blocked means a full board with no fuel")
	expect(not Rules.legal_moves(merge, 0).has("left") and Rules.legal_moves(merge, 1).has("left"),
		"legal_moves allows a full-board rotation only with fuel")
	# A merge gives 1 fuel back, capped at FUEL_MAX; a move without a merge does not.
	var m1: Dictionary = Rules.state_from_cells(merge, 6, 1)
	var merged: Dictionary = Rules.apply_move(m1, "up")
	expect(int(merged["last_gain"]) > 0 and int(merged["fuel"]) == 2, "a merge gives 1 fuel back")
	var m2: Dictionary = Rules.state_from_cells(merge, 6, 2)
	expect(int(Rules.apply_move(m2, "up")["fuel"]) == Rules.FUEL_MAX, "refuel never exceeds FUEL_MAX")
	var thrust: Dictionary = Rules.state_from_cells(open, 5, 0)
	var plain: Dictionary = Rules.apply_move(thrust, "up")
	expect(bool(plain["last_changed"]) and int(plain["last_gain"]) == 0 and int(plain["fuel"]) == 0,
		"a thrust without a merge does not refuel")
	# Game over searches within the remaining fuel.
	expect(Rules.is_over(reach, 3) and Rules.is_over(reach, 2), "reach board: no merge within 3 turns, so game over")
	expect(not Rules.is_over(reach, 4), "reach board: a merge within 4 turns, so not game over")
	expect(not Rules.is_over(merge, 0), "a thrust merge now means not game over at any fuel")
	expect(Rules.FUEL_MAX == 2, "the shipped tank is 2")
	# Determinism with the tank in use.
	var jx: Dictionary = Rules.new_game(909)
	var jy: Dictionary = Rules.new_game(909)
	var moves: Array = ["left", "right", "up", "down"]
	var same: bool = true
	for step in 300:
		var pick: String = String(moves[(step * 7) % 4])
		jx = Rules.apply_move(jx, pick)
		jy = Rules.apply_move(jy, pick)
		if json(jx) != json(jy):
			same = false
	expect(same, "games with the same seed and moves are identical for 300 steps")


func _test_saved_fields() -> void:
	var state: Dictionary = Rules.new_game(4242)
	var back: Dictionary = Rules.from_json(JSON.parse_string(json(state)))
	expect(not back.is_empty() and int(back["fuel"]) == int(state["fuel"]), "fuel survives a JSON round trip")
	var old: Dictionary = state.duplicate(true)
	old.erase("fuel")
	expect(int(Rules.from_json(old)["fuel"]) == Rules.FUEL_MAX, "a save without fuel gets FUEL_MAX")
	var legacy: Dictionary = state.duplicate(true)
	legacy["junk_every"] = 20
	legacy["broom_percent"] = 5
	legacy["jam_full"] = true
	legacy["junk_static"] = true
	legacy["fuel_max"] = 6
	var parsed: Dictionary = Rules.from_json(legacy)
	expect(not parsed.is_empty() and int(parsed["fuel"]) == int(state["fuel"]), "removed fields are ignored, not rejected")
	var bad: Dictionary = state.duplicate(true)
	bad["fuel"] = Rules.FUEL_MAX + 1
	expect(Rules.from_json(bad).is_empty(), "fuel above FUEL_MAX is rejected")
	bad["fuel"] = -1
	expect(Rules.from_json(bad).is_empty(), "negative fuel is rejected")


## A turn is a real move, so debris drifts after it. On a full board where no
## thrust ever changes anything, a turn that lets debris destroy a CubeSat frees a
## cell (the next launch then fills it), so the run is not over while fuel remains.
func _test_game_over_sees_drift() -> void:
	var c: Array = []
	c.resize(Rules.CELLS)
	var low: Array = [3, 3, 6, 6, 3, 3, 6, 6]
	for s in range(Rules.SECTORS):
		c[at(0, s)] = low[s]
		c[at(1, s)] = 4
		c[at(2, s)] = 5
	c[at(2, 0)] = Rules.DEBRIS
	c[at(2, 1)] = 1
	expect(Rules.is_full(c), "drift case: board is full")
	expect(Rules.is_over(c, 0), "drift case: with no fuel the run is over")
	expect(not Rules.is_over(c, 1), "drift case: one turn lets debris free a cell, so not over")
	var state: Dictionary = Rules.state_from_cells(c, 12345, 1)
	expect(not bool(state["over"]), "drift case: state with fuel is not over")
	var turned: Dictionary = Rules.apply_move(state, "right")
	expect(bool(turned["last_changed"]) and int(turned["cells"][at(2, 1)]) == Rules.DEBRIS,
		"drift case: the turn is legal and the debris destroys the CubeSat")
	expect(int(turned["fuel"]) == 0, "drift case: the turn on a full board spent its fuel")

