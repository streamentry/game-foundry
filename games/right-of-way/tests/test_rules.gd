extends SceneTree
## Rule tests for Right of Way. Boards use the fixture notation from rules.gd:
## "H1" vehicle axis H tier 1, "X" override, "." empty. Roundabout is cell 5
## unless a test says otherwise. Run: godot --headless --path . --script res://tests/test_rules.gd
const Rules = preload("res://scripts/rules.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


## Sixteen tokens, all empty, with the given cell -> token overrides.
func tokens_of(spec: Dictionary) -> Array:
	var out: Array = []
	for _i in 16:
		out.append(".")
	for k in spec.keys():
		out[int(k)] = spec[k]
	return out


func state_of(spec: Dictionary, roundabout: int = 5) -> Dictionary:
	return Rules.state_from(Rules.parse_board(tokens_of(spec)), roundabout)


func result_tokens(spec: Dictionary, dir: String, roundabout: int = 5) -> Array:
	return Rules.to_tokens(Rules.preview(state_of(spec, roundabout), dir)["cells"])


func json_of(value: Variant) -> String:
	return JSON.stringify(value)


func _initialize() -> void:
	_axis_filter()
	_v_tiles_are_walls()
	_free_moves_both_ways()
	_merges_ignore_axis()
	_merge_once()
	_override_consumed()
	_roundabout()
	_cap_and_score()
	_game_over()
	_spawns()
	_immutable_and_deterministic()
	_validity()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _axis_filter() -> void:
	# H tile moves only sideways; V tile on the same row is a wall for a horizontal swipe.
	var wall: Dictionary = Rules.preview(state_of({0: "H1", 1: "V2"}), "right")
	expect(not bool(wall["changed"]), "H1 next to V2 cannot move right into a wall")
	expect(wall["blocked"] == [0, 1], "H1 and off-axis V2 are both reported blocked: %s" % str(wall["blocked"]))
	expect(not bool(Rules.preview(state_of({0: "H1", 1: "V2"}), "left")["changed"]), "H1 at the left edge does not move left")
	# H tile moves both left and right along an empty row, never up or down.
	expect(result_tokens({5: "H1"}, "up") == tokens_of({5: "H1"}), "H tile ignores an up swipe")
	expect(result_tokens({5: "H1"}, "left") == tokens_of({4: "H1"}), "H tile slides left")
	expect(result_tokens({5: "H1"}, "right") == tokens_of({7: "H1"}), "H tile slides right")


func _v_tiles_are_walls() -> void:
	# A V tile does not move sideways, but it moves up or down on its own column.
	expect(result_tokens({1: "V2"}, "right") == tokens_of({1: "V2"}), "V tile ignores a right swipe")
	expect(result_tokens({1: "V2"}, "down") == tokens_of({13: "V2"}), "V tile slides down its column")
	var mixed: Array = result_tokens({0: "H1", 1: "V2"}, "down")
	expect(mixed == tokens_of({0: "H1", 13: "V2"}), "down swipe moves V2 and leaves H1 blocked: %s" % str(mixed))


func _free_moves_both_ways() -> void:
	# F tile (cell 6) moves left, right, up and down.
	expect(result_tokens({6: "F2"}, "left") == tokens_of({4: "F2"}), "F tile slides left")
	expect(result_tokens({6: "F2"}, "right") == tokens_of({7: "F2"}), "F tile slides right")
	expect(result_tokens({6: "F2"}, "up") == tokens_of({2: "F2"}), "F tile slides up")
	expect(result_tokens({6: "F2"}, "down") == tokens_of({14: "F2"}), "F tile slides down")


func _merges_ignore_axis() -> void:
	# The moving H1 merges into the stationary V1 wall. The survivor keeps V (the blocker's axis).
	var into_v: Dictionary = Rules.preview(state_of({0: "V1", 1: "H1"}), "left")
	expect(Rules.to_tokens(into_v["cells"]) == tokens_of({0: "V2"}), "H1 merges into V1 and keeps V")
	expect(int(into_v["score"]) == 4, "merge into tier 2 scores 4")
	# Blocker nearer the trailing edge: H1 on the left merges into V1 on the right, keeping V.
	expect(result_tokens({0: "H1", 1: "V1"}, "right") == tokens_of({1: "V2"}), "right swipe: survivor keeps the V blocker axis")
	# Free tile in place keeps Free.
	expect(result_tokens({0: "F1", 1: "H1"}, "left") == tokens_of({0: "F2"}), "merge into F keeps F")


func _merge_once() -> void:
	# H1 H1 H2: the first pair merges to H2, and the new H2 must not merge again.
	var once: Dictionary = Rules.preview(state_of({0: "H1", 1: "H1", 2: "H2"}), "left")
	expect(Rules.to_tokens(once["cells"]) == tokens_of({0: "H2", 1: "H2"}), "merged tile does not merge twice in one swipe")
	expect(int(once["score"]) == 4, "only the one merge scores")
	expect(result_tokens({0: "H1", 1: "H1", 2: "H1"}, "left") == tokens_of({0: "H2", 1: "H1"}), "third tile waits behind the merged tile")


func _override_consumed() -> void:
	# The vehicle reaches the override, uses it up, becomes Free and stops in that cell.
	var used: Array = result_tokens({0: "H1", 1: "X"}, "right")
	expect(used == tokens_of({1: "F1"}), "vehicle consumes override, becomes F, stops there: %s" % str(used))
	# The nearer H2 consumes the override and stops; H1 then slides up to the cell beside it.
	var chain: Array = result_tokens({0: "H1", 1: "H2", 2: "X"}, "right")
	expect(chain == tokens_of({1: "H1", 2: "F2"}), "first vehicle through the override blocks the one behind: %s" % str(chain))
	# Overrides never move on their own.
	expect(not bool(Rules.preview(state_of({0: "X"}), "right")["changed"]), "override alone never moves")
	expect(result_tokens({2: "X"}, "left") == tokens_of({2: "X"}), "override does not slide left")


func _roundabout() -> void:
	# H2 blocks at cell 4. H1 from cell 7 stops on the roundabout (cell 5) and flips H -> V.
	expect(result_tokens({4: "H2", 7: "H1"}, "left") == tokens_of({4: "H2", 5: "V1"}), "tile ending on roundabout flips H to V")
	# Vertical: V1 from cell 13 stops on the roundabout (cell 5) under H3 and flips V -> H.
	expect(result_tokens({1: "H3", 13: "V1"}, "up") == tokens_of({1: "H3", 5: "H1"}), "tile ending on roundabout flips V to H")
	# A tile already on the roundabout that does not move keeps its axis.
	expect(result_tokens({5: "H1", 13: "V2"}, "up") == tokens_of({5: "H1", 9: "V2"}), "unmoved roundabout tile does not flip")
	# Free stays Free on the roundabout.
	expect(result_tokens({4: "H2", 7: "F1"}, "left") == tokens_of({4: "H2", 5: "F1"}), "F is not flipped on the roundabout")
	# Passing over the roundabout does not flip: the tile ends past it.
	var passing: Array = result_tokens({1: "V2"}, "down")
	expect(passing == tokens_of({13: "V2"}), "a V tile passing over the roundabout keeps V when it ends past it")


func _cap_and_score() -> void:
	var top: Dictionary = Rules.preview(state_of({0: "H7", 1: "H7"}), "left")
	expect(Rules.to_tokens(top["cells"]) == tokens_of({0: "H8"}), "tier 7 pair merges into tier 8")
	expect(int(top["score"]) == 256, "tier 8 merge scores 2^8")
	expect(not bool(Rules.preview(state_of({0: "H8", 1: "H8"}), "left")["changed"]), "tier 8 never merges")


func _game_over() -> void:
	var full: Array = Rules.parse_board([
		"H1", "H2", "H1", "H2",
		"H2", "H1", "H2", "H1",
		"H1", "H2", "H1", "H2",
		"H2", "H1", "H2", "H1",
	])
	var stuck: Dictionary = Rules.state_from(full, 5)
	expect(bool(stuck["over"]), "full board with no merges is game over")
	var after: Dictionary = Rules.apply_move(stuck, "left")
	expect(not bool(after["changed"]) and json_of(after) == json_of(stuck), "game-over board ignores swipes")
	var gap: Array = full.duplicate(true)
	gap[15] = null
	expect(not bool(Rules.state_from(gap, 5)["over"]), "one empty cell with a legal slide is not game over")


func _spawns() -> void:
	# A swipe that changes nothing spawns nothing and leaves the RNG alone.
	var still: Dictionary = state_of({0: "H1"})
	var same: Dictionary = Rules.apply_move(still, "left")
	expect(json_of(same) == json_of(still), "no-change move returns identical state")
	expect(not bool(same["changed"]), "no-change move reports changed=false")
	# A changing swipe spawns exactly one tile.
	var moved: Dictionary = Rules.apply_move(state_of({0: "H1"}), "right")
	expect(bool(moved["changed"]) and Rules.to_tokens(moved["cells"]).count(".") == 14, "changing swipe spawns exactly one tile")
	# Spawn odds over 20000 draws: Scooter 85, E-Bike 9, Override 6 (percent), axis split 50/50.
	var s: Dictionary = Rules.state_from(Rules.parse_board(tokens_of({})), 5, 99)
	var scooter: int = 0
	var ebike: int = 0
	var override: int = 0
	var horizontal: int = 0
	var vehicles: int = 0
	var n: int = 20000
	for _i in n:
		s["cells"] = Rules.parse_board(tokens_of({}))
		Rules.spawn(s)
		for c in s["cells"]:
			if c == null:
				continue
			if c["kind"] == "override":
				override += 1
				continue
			vehicles += 1
			if c["axis"] == "H":
				horizontal += 1
			if int(c["tier"]) == 1:
				scooter += 1
			else:
				ebike += 1
	expect(absf(float(scooter) / n - 0.85) < 0.015, "Scooter share near 85%%: %.4f" % (float(scooter) / n))
	expect(absf(float(ebike) / n - 0.09) < 0.01, "E-Bike share near 9%%: %.4f" % (float(ebike) / n))
	expect(absf(float(override) / n - 0.06) < 0.01, "Override share near 6%%: %.4f" % (float(override) / n))
	expect(absf(float(horizontal) / vehicles - 0.5) < 0.02, "H/V axis split near 50/50: %.4f" % (float(horizontal) / vehicles))


func _immutable_and_deterministic() -> void:
	var start: Dictionary = Rules.new_game(42)
	var before: String = json_of(start)
	var one: Dictionary = Rules.apply_move(start, "left")
	expect(json_of(start) == before, "apply_move does not change its input")
	expect(json_of(one) != before or not bool(one["changed"]), "a changing move produces a new state")
	var moves: Array = ["left", "up", "right", "down", "left", "up", "right", "down", "left", "down"]
	var a: Dictionary = start
	var b: Dictionary = start
	for m in moves:
		a = Rules.apply_move(a, str(m))
		b = Rules.apply_move(b, str(m))
	expect(json_of(a) == json_of(b), "same seed and moves give the same game")
	# Undo restores the whole state, RNG included: re-applying from the saved state gives the same spawn.
	var first: Dictionary = Rules.apply_move(start, "right")
	var again: Dictionary = Rules.apply_move(start, "right")
	expect(json_of(first) == json_of(again), "re-applying a move after undo does not reroll the spawn")
	expect(int(first["rng"]) != int(start["rng"]) or not bool(first["changed"]), "a changing move advances the RNG")


func _validity() -> void:
	var seen: Dictionary = {}
	for seed_value in range(1, 61):
		var g: Dictionary = Rules.new_game(seed_value)
		expect(Rules.valid_state(g), "new game %d is valid" % seed_value)
		expect(Rules.CENTRE_CELLS.has(int(g["roundabout"])), "roundabout is a centre cell")
		seen[int(g["roundabout"])] = true
		var placed: int = 0
		for c in g["cells"]:
			if c != null:
				placed += 1
		expect(placed == 2, "new game starts with two tiles")
	expect(seen.size() == 4, "roundabout choice covers all four centre cells over 60 seeds")
	var good: Dictionary = Rules.new_game(7)
	var bad: Dictionary = good.duplicate(true)
	bad["cells"][0] = Rules.tile("vehicle", 9, "H")
	expect(not Rules.valid_state(bad), "tier 9 rejected")
	bad = good.duplicate(true)
	bad["roundabout"] = 0
	expect(not Rules.valid_state(bad), "roundabout off the centre rejected")
	bad = good.duplicate(true)
	bad["cells"][1] = Rules.tile("override", 1, "F")
	expect(not Rules.valid_state(bad), "override with a tier rejected")
	bad = good.duplicate(true)
	bad["rng"] = 0
	expect(not Rules.valid_state(bad), "zero RNG state rejected")
	bad = good.duplicate(true)
	bad["over"] = true
	expect(not Rules.valid_state(bad), "game-over flag must match the board")
