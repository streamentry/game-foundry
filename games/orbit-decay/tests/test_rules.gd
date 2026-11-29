extends SceneTree
## Rule coverage for Orbit Decay. Geometry uses preview() (no spawn, no drift);
## spawn, drift and game-over tests use the public API.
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


func _initialize() -> void:
	_test_rotation()
	_test_radial_merge()
	_test_kessler()
	_test_debris_and_broom()
	_test_spawns()
	_test_moves_and_game_over()
	_test_immutability_determinism()
	_test_game_over_rule()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_rotation() -> void:
	var c: Array = blank()
	c[at(0, 0)] = 1
	var p: Dictionary = Rules.preview(c, "left")
	expect(bool(p["changed"]) and p["cells"][at(0, 6)] == 1, "left turns ring 0 counter-clockwise by 2")
	p = Rules.preview(c, "right")
	expect(p["cells"][at(0, 2)] == 1, "right turns ring 0 clockwise by 2")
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
	c[at(0, 1)] = 3
	c[at(1, 1)] = 2
	c[at(2, 1)] = 2
	m = Rules.preview(c, "down")
	expect(m["cells"][at(0, 1)] == 3 and m["cells"][at(1, 1)] == 3 and m["cells"][at(2, 1)] == 0,
		"down: merges work inward as well")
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
	p = Rules.preview(c, "down")
	expect(int(p["kessler"]) == 1, "inward Kessler collision also triggers")
	c = blank()
	c[at(2, 6)] = 6
	c[at(1, 6)] = 3
	p = Rules.preview(c, "up")
	expect(int(p["kessler"]) == 0, "mover tier below 4 never triggers")
	c = blank()
	c[at(2, 0)] = 6
	c[at(1, 0)] = 5
	p = Rules.preview(c, "up")
	expect(int(p["kessler"]) == 0 and not bool(p["changed"]), "adjacent tiers that cannot move do not collide")
	c = blank()
	c[at(2, 1)] = 5
	c[at(0, 1)] = 5
	p = Rules.preview(c, "up")
	expect(int(p["kessler"]) == 0 and p["cells"][at(2, 1)] == 6, "equal tiers merge, no Kessler")
	c = blank()
	c[at(2, 7)] = -1
	c[at(0, 7)] = 5
	p = Rules.preview(c, "up")
	expect(int(p["kessler"]) == 0 and p["cells"][at(1, 7)] == 5, "debris blocks a mover without collision")
	c = blank()
	c[at(2, 7)] = -2
	c[at(0, 7)] = 5
	p = Rules.preview(c, "up")
	expect(int(p["kessler"]) == 0 and p["cells"][at(1, 7)] == 5, "broom blocks a mover without collision")
	# Kessler extras: a board full of low tiers except the collision leaves one empty cell.
	var full: Array = []
	for ring in 3:
		for sector in 8:
			full.append(1 + (ring % 2))
	full[at(0, 2)] = 5
	full[at(1, 2)] = 0
	full[at(2, 2)] = 6
	var st: Dictionary = Rules.state_from_cells(full, 99)
	var after: Dictionary = Rules.apply_move(st, "up")
	expect(int(after["last_kessler"]) == 1, "full-board collision reported")
	expect(Rules.debris_count(after) == 3, "only one free cell: fewer than two extra debris appear")
	var open: Array = blank()
	open[at(2, 2)] = 6
	open[at(0, 2)] = 5
	var st2: Dictionary = Rules.state_from_cells(open, 7)
	var ap: Dictionary = Rules.apply_move(st2, "up")
	expect(Rules.debris_count(ap) == 4, "a collision leaves four debris in total")
	expect(int(ap["kessler"]) == 1, "state counts Kessler events")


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
	c = blank()
	c[at(2, 0)] = -1
	c[at(2, 1)] = -2
	d = Rules.drift_debris(c)
	expect(d[at(2, 0)] == -1 and d[at(2, 1)] == -2, "debris blocked by a broom")
	# Broom enters debris in a radial slide: clears all debris in that ring only.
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
	expect(Rules.preview(c, "down")["cells"][at(0, 0)] == -2, "broom with no debris just slides")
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
	var s: Dictionary = Rules.spawn_piece(Rules.state_from_cells(c, 5))
	expect(s["cells"][at(0, 4)] != 0, "spawn prefers the empty ring 0 cell")
	c = blank()
	for sector in 8:
		c[at(0, sector)] = 1
		c[at(1, sector)] = 1
		c[at(2, sector)] = 1
	c[at(1, 6)] = 0
	s = Rules.spawn_piece(Rules.state_from_cells(c, 5))
	expect(s["cells"][at(1, 6)] != 0, "spawn falls back to ring 1 when ring 0 is full")
	c = blank()
	for sector in 8:
		c[at(0, sector)] = 1
		c[at(1, sector)] = 1
		c[at(2, sector)] = 1
	c[at(2, 0)] = 0
	s = Rules.spawn_piece(Rules.state_from_cells(c, 5))
	expect(s["cells"][at(2, 0)] != 0, "spawn falls back to ring 2 last")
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
		if int(st2["cells"].max()) == 0 or st2["cells"].has(-2):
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
	# Only a high-ring tile at sector 0: up and down are blocked, left and right are no-ops.
	var c: Array = blank()
	c[at(2, 0)] = 1
	var st: Dictionary = Rules.state_from_cells(c, 77)
	var nothing: Dictionary = Rules.apply_move(st, "left")
	expect(not bool(nothing["last_changed"]), "move that changes nothing reports changed=false")
	expect(nothing["rng"] == st["rng"] and nothing["moves"] == st["moves"] and nothing["cells"] == st["cells"],
		"no-change move spawns nothing and keeps the rng")
	# Locked board: ring 0 alternates 1/2 (invariant under a 2-sector turn), ring 1 all 3, ring 2 all 4.
	var locked: Array = []
	for ring in 3:
		for sector in 8:
			if ring == 0:
				locked.append(1 if sector % 2 == 0 else 2)
			elif ring == 1:
				locked.append(3)
			else:
				locked.append(4)
	var lk: Dictionary = Rules.state_from_cells(locked, 3)
	expect(bool(lk["over"]), "fully locked board is game over")
	expect(Rules.legal_moves(locked).is_empty(), "no legal moves on locked board")
	var lo: Dictionary = Rules.apply_move(lk, "up")
	expect(not bool(lo["last_changed"]) and bool(lo["over"]), "moves on a locked board change nothing")
	var open_state: Dictionary = Rules.state_from_cells(blank(), 3)
	expect(not bool(Rules.state_from_cells(c, 1)["over"]), "sparse board with a movable tile is not over")
	var one: Dictionary = Rules.apply_move(Rules.state_from_cells(blank_with_tile(), 11), "left")
	expect(bool(one["last_changed"]) and int(one["moves"]) == 1, "a changing move counts one move")
	expect(Rules.debris_count(open_state) == 0, "fresh board has no debris")
	var fresh: Dictionary = Rules.new_game(12345)
	expect(count_nonzero(fresh["cells"]) == 2, "new game starts with two launches")
	expect(Rules.is_valid(fresh), "new game is a valid state")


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
	var a: Dictionary = Rules.apply_move(st, "up")
	var b: Dictionary = Rules.apply_move(st, "up")
	expect(json(a) == json(b), "same state and move give the same result")
	var x: Dictionary = Rules.new_game(31337)
	var y: Dictionary = Rules.new_game(31337)
	var dirs: Array = ["left", "right", "up", "down"]
	var same: bool = true
	for step in 200:
		var pick: String = String(dirs[step % 4])
		x = Rules.apply_move(x, pick)
		y = Rules.apply_move(y, pick)
		if json(x) != json(y):
			same = false
	expect(same, "same seed and same moves stay identical for 200 steps")
	var parsed: Variant = JSON.parse_string(json(x))
	expect(Rules.is_valid(parsed), "state survives a JSON round trip")
	# Undo semantics: keeping the old state and re-applying a move reproduces the same spawn.
	var first: Dictionary = Rules.apply_move(x, "right")
	var replay: Dictionary = Rules.apply_move(x, "right")
	expect(json(first) == json(replay), "undoing and repeating a move cannot reroll the spawn")
	expect(Rules.from_json({"version": 1}).is_empty(), "malformed state is rejected")


func _test_game_over_rule() -> void:
	# Full board where a radial merge is reachable only after turning: NOT game over.
	# Ring 0 is 1/2 alternating with a single 3 at sector 4; ring 1 is 3 at sector 0 and 5 elsewhere;
	# ring 2 is all 4. At k = 0 no thrust merges; after Right x4 the 3s align at sector 4 and merge.
	var reach: Array = []
	for ring in 3:
		for sector in 8:
			if ring == 0:
				reach.append(3 if sector == 4 else (1 if sector % 2 == 0 else 2))
			elif ring == 1:
				reach.append(3 if sector == 0 else 5)
			else:
				reach.append(4)
	var st: Dictionary = Rules.state_from_cells(reach, 5)
	expect(not bool(st["over"]), "full board with a merge reachable after turning is not game over")
	var turned: Array = reach
	for k in 4:
		turned = Rules.preview(turned, "right")["cells"]
	expect(bool(Rules.preview(turned, "up")["changed"]), "after four turns the thrust merge is available")
	# Full board with no thrust change at any alignment: game over.
	var locked: Array = []
	for ring in 3:
		for sector in 8:
			if ring == 0:
				locked.append(1 if sector % 2 == 0 else 2)
			elif ring == 1:
				locked.append(3)
			else:
				locked.append(4)
	expect(bool(Rules.state_from_cells(locked, 6)["over"]), "full board with no thrust at any alignment is game over")
	# Same locked board with one cell emptied: never game over.
	var holed: Array = locked.duplicate()
	holed[0] = 0
	expect(not bool(Rules.state_from_cells(holed, 6)["over"]), "a non-full board is never game over")
	var sparse: Array = blank()
	sparse[at(2, 0)] = 4
	expect(not bool(Rules.state_from_cells(sparse, 6)["over"]), "a sparse board is never game over")
	# Game over stops play: apply_move changes nothing on an over state.
	var over_state: Dictionary = Rules.state_from_cells(locked, 6)
	expect(not bool(Rules.apply_move(over_state, "left")["last_changed"]), "no move is applied after game over")
	# A full board with a legal rotation is still a legal move (spawns nothing: no empty cell).
	var rot: Dictionary = Rules.apply_move(Rules.state_from_cells(reach, 5), "left")
	expect(bool(rot["last_changed"]) and count_nonzero(rot["cells"]) == 24, "full-board rotation is legal and spawns nothing")
