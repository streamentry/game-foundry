extends SceneTree
## Rule checks for Made by Hand. Every rule in spec section 3.3 has a case here.
const Rules = preload("res://scripts/rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Codes: r1..r7 real, s1..s3 slop (shown tier), b2 bait, x2 bloat, "." empty.
## Four rows of four space-separated codes.
func board_from(rows: Array) -> Array:
	var board: Array = []
	for row in rows:
		for code in str(row).split(" ", false):
			board.append(_tile(code))
	return board


func _tile(code: String) -> Variant:
	if code == ".":
		return null
	var kinds: Dictionary = {"r": "real", "s": "slop", "b": "bait", "x": "bloat"}
	return {"kind": kinds[code.substr(0, 1)], "tier": int(code.substr(1))}


func code_of(tile: Variant) -> String:
	if tile == null:
		return "."
	var letters: Dictionary = {"real": "r", "slop": "s", "bait": "b", "bloat": "x"}
	return letters[tile["kind"]] + str(tile["tier"])


func codes_of(board: Array) -> Array:
	var out: Array = []
	for tile in board:
		out.append(code_of(tile))
	return out


func row_codes(board: Array, r: int) -> Array:
	return codes_of(board).slice(r * 4, r * 4 + 4)


func state_with(rows: Array, moves: int = 0, score: int = 0, rng: int = 12345) -> Dictionary:
	var board: Array = board_from(rows)
	return {
		"version": Rules.VERSION, "seed": 7, "board": board, "score": score,
		"moves": moves, "rng": rng, "over": not Rules.has_legal_move(board), "history": [],
	}


func slide(rows: Array, dir: String) -> Dictionary:
	return Rules.slide_board(board_from(rows), dir)


func json(value: Variant) -> String:
	return JSON.stringify(value)


func _initialize() -> void:
	_test_slide_merges()
	_test_slide_bait_and_bloat()
	_test_all_directions()
	_test_spawns_and_cadence()
	_test_moves_and_undo()
	_test_game_over_and_immutability()
	_test_determinism()
	_test_validation_and_values()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _test_slide_merges() -> void:
	var a: Dictionary = slide(["r1 r1 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(a["board"], 0) == ["r2", ".", ".", "."], "two equal real tiles merge up one tier")
	expect(int(a["gain"]) == 4 and a["events"][0]["type"] == "merge", "merge scores the new tile value 2^2")
	var b: Dictionary = slide(["r1 r1 r1 r1", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(b["board"], 0) == ["r2", "r2", ".", "."], "row of four pairs merges left-first")
	expect(int(b["gain"]) == 8, "two merges in one row score 8")
	var c: Dictionary = slide(["r2 r1 r1 .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(c["board"], 0) == ["r2", "r2", ".", "."], "a tile merges at most once per move")
	expect(int(c["gain"]) == 4, "single merge in a mixed row scores 4")
	var d: Dictionary = slide(["r7 r7 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(not bool(d["gain"] != 0) and row_codes(d["board"], 0) == ["r7", "r7", ".", "."], "Masterpiece does not merge past the cap")


func _test_slide_bait_and_bloat() -> void:
	var e: Dictionary = slide(["r2 s2 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(e["board"], 0) == ["b2", ".", ".", "."], "real plus slop of the same shown tier makes bait")
	expect(int(e["gain"]) == -20 and e["events"][0]["type"] == "bait", "bait scores -20")
	var f: Dictionary = slide(["r2 s1 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(f["board"], 0) == ["r2", "s1", ".", "."] and int(f["gain"]) == 0, "real plus slop of a different shown tier bumps")
	var g: Dictionary = slide(["s1 s3 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(g["board"], 0) == ["x1", ".", ".", "."], "two slop tiles with different mimic tiers make a bloat")
	expect(int(g["gain"]) == 0 and g["events"][0]["type"] == "bloat", "bloat creation scores nothing")
	var h: Dictionary = slide(["b2 . . r1", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(h["board"], 0) == ["b2", "r1", ".", "."], "bait never moves; tiles behind it slide up to it")
	var i: Dictionary = slide(["b2 r1 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(i["board"], 0) == ["b2", "r1", ".", "."], "bait does not merge with the tile beside it")
	var j: Dictionary = slide(["r1 b2 r1 .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(j["board"], 0) == ["r1", "b2", "r1", "."], "bait blocks a merge across it")
	var k: Dictionary = slide(["x2 r1 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(k["board"], 0) == ["r1", ".", ".", "."] and int(k["gain"]) == 30, "bloat on the swipe-facing edge is ejected for +30")
	expect(k["events"][0]["type"] == "eject", "ejection is reported as an event")
	var l: Dictionary = slide([". x2 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(l["board"], 0) == ["x2", ".", ".", "."] and int(l["gain"]) == 0, "bloat not yet on the edge slides, not ejected")
	var step: Dictionary = Rules.slide_board(l["board"], "left")
	expect(row_codes(step["board"], 0) == ["."
		, ".", ".", "."] and int(step["gain"]) == 30, "the same bloat is ejected on the next swipe")
	var m: Dictionary = slide(["x2 x2 . .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(m["board"], 0) == ["x2", ".", ".", "."] and int(m["gain"]) == 30, "only the edge bloat is ejected; the bloat behind it slides into the gap")
	var n: Dictionary = slide([". x2 x2 .", ". . . .", ". . . .", ". . . ."], "left")
	expect(row_codes(n["board"], 0) == ["x2", "x2", ".", "."] and int(n["gain"]) == 0, "bloats never merge with each other")


func _test_all_directions() -> void:
	var right: Dictionary = slide(["r1 r1 . .", ". . . .", ". . . .", ". . . ."], "right")
	expect(row_codes(right["board"], 0) == [".", ".", ".", "r2"], "right merges toward the right edge")
	var up: Dictionary = slide(["r1 . . .", "r1 . . .", ". . . .", ". . . ."], "up")
	expect(code_of(up["board"][0]) == "r2" and up["board"][4] == null, "up merges a column toward the top")
	var down: Dictionary = slide(["r1 . . .", "r1 . . .", ". . . .", ". . . ."], "down")
	expect(code_of(down["board"][12]) == "r2" and down["board"][0] == null, "down merges a column toward the bottom")
	var none: Dictionary = slide(["r1 r2 r3 r4", "r5 r6 r7 r1", "r2 r3 r4 r5", "r6 r7 r1 r2"], "left")
	expect(int(none["gain"]) == 0 and Rules.same_board(none["board"], board_from(["r1 r2 r3 r4", "r5 r6 r7 r1", "r2 r3 r4 r5", "r6 r7 r1 r2"])), "a board with no pairs does not change under left")


func _test_spawns_and_cadence() -> void:
	var real_spawn: Dictionary = Rules.spawn(Rules.empty_board(), 99, false)
	var placed_real: Variant = real_spawn["board"][Rules.empty_cells(real_spawn["board"])[0]]
	expect(placed_real == null and Rules.empty_cells(real_spawn["board"]).size() == 15, "spawn adds exactly one tile")
	var counts: Dictionary = {"real": 0}
	for seed in range(1, 200):
		var s: Dictionary = Rules.spawn(Rules.empty_board(), seed * 7919, false)
		for tile in s["board"]:
			if tile != null:
				expect(tile["kind"] == "real" and (tile["tier"] == 1 or tile["tier"] == 2), "non-slop spawn is Sketch or Zine")
				counts["real"] += 1
	expect(int(counts["real"]) == 199, "every seeded non-slop spawn is one real tile")
	var slop_board: Dictionary = Rules.spawn(board_from([". . . .", ". r3 . .", ". . . .", ". . . ."]), 4242, true)
	var slop_tiles: Array = []
	for tile in slop_board["board"]:
		if tile != null and tile["kind"] == "slop":
			slop_tiles.append(tile)
	expect(slop_tiles.size() == 1 and int(slop_tiles[0]["tier"]) >= 1 and int(slop_tiles[0]["tier"]) <= 3, "slop spawn copies a tier 1 to 3")
	var before: Dictionary = state_with(["r1 . . .", ". . . .", ". . . .", ". . . ."], 2)
	var third: Dictionary = Rules.apply_move(before, "right")
	expect(bool(third["changed"]) and int(third["state"]["moves"]) == 3, "changing move increments the counter")
	var slop_count: int = 0
	for tile in third["state"]["board"]:
		if tile != null and tile["kind"] == "slop":
			slop_count += 1
	expect(slop_count == 1, "third changing move spawns a slop tile")
	var first: Dictionary = Rules.apply_move(state_with(["r1 . . .", ". . . .", ". . . .", ". . . ."], 0), "right")
	var first_slop: int = 0
	for tile in first["state"]["board"]:
		if tile != null and tile["kind"] == "slop":
			first_slop += 1
	expect(first_slop == 0, "first changing move spawns no slop")
	# Cadence over a real run: each changing move's spawn is slop exactly when its number is a multiple of 3.
	var state: Dictionary = Rules.new_game(31337)
	var seen: int = 0
	var rng_guard: int = 0
	while seen < 12 and rng_guard < 20000:
		rng_guard += 1
		for dir in Rules.DIRECTIONS:
			var attempt: Dictionary = Rules.apply_move(state, dir)
			if not bool(attempt["changed"]):
				continue
			var slid: Dictionary = Rules.slide_board(state["board"], dir)
			var spawned: int = -1
			for cell in range(16):
				if slid["board"][cell] == null and attempt["state"]["board"][cell] != null:
					spawned = cell
			var wants_slop: bool = (int(state["moves"]) + 1) % 3 == 0
			var kind: String = attempt["state"]["board"][spawned]["kind"] if spawned >= 0 else ""
			expect(spawned >= 0 and (kind == "slop") == wants_slop, "spawn %d kind matches the cadence" % (int(state["moves"]) + 1))
			state = attempt["state"]
			seen += 1
			break
		if bool(state["over"]):
			break
	expect(seen >= 9 or bool(state["over"]), "cadence check ran enough moves")


func _test_moves_and_undo() -> void:
	var still: Dictionary = state_with(["r1 r2 r3 r4", "r5 r6 r7 r1", "r2 r3 r4 r5", "r6 r7 r1 r2"], 4, 10)
	var nothing: Dictionary = Rules.apply_move(still, "left")
	expect(not bool(nothing["changed"]) and int(nothing["state"]["moves"]) == 4, "no-change move does not advance the counter")
	expect(json(nothing["state"]) == json(still), "no-change move returns an identical state")
	expect(json(nothing["state"]["rng"]) == json(still["rng"]), "no-change move leaves the RNG alone")
	var s0: Dictionary = state_with(["r1 . . .", ". r1 . .", ". . . .", ". . . ."], 0)
	var s1: Dictionary = Rules.apply_move(s0, "left")["state"]
	expect(int(s1["moves"]) == 1 and int(s1["rng"]) != int(s0["rng"]), "a changing move advances the RNG")
	var back: Dictionary = Rules.undo(s1)
	expect(json(back) == json(s0), "undo restores the whole previous state, RNG included")
	var replay: Dictionary = Rules.apply_move(back, "left")["state"]
	expect(json(replay) == json(s1), "replaying after undo gives the same spawn")
	expect(json(Rules.undo(Rules.new_game(3))) == json(Rules.new_game(3)), "undo with no history changes nothing")


func _test_game_over_and_immutability() -> void:
	var rows: Array = ["r1 r2 r1 r2", "r2 r1 r2 r1", "r1 r2 r1 r2", "r2 r1 r2 r1"]
	var stuck: Dictionary = state_with(rows)
	expect(bool(stuck["over"]) and not Rules.has_legal_move(stuck["board"]), "a full board with no pairs is game over")
	for dir in Rules.DIRECTIONS:
		expect(not bool(Rules.apply_move(stuck, dir)["changed"]), "no move changes a game-over board")
	var open: Dictionary = state_with(["r1 r1 . .", ". . . .", ". . . .", ". . . ."])
	expect(not bool(open["over"]), "a board with a pair is not game over")
	var source: Dictionary = state_with(["r1 . r1 .", "r2 . . .", ". . . .", ". . . ."], 2)
	var before: String = json(source)
	var result: Dictionary = Rules.apply_move(source, "left")
	expect(json(source) == before, "apply_move never mutates its input")
	expect(bool(result["changed"]) and json(result["state"]) != before, "apply_move returns a new state")
	var with_history: Dictionary = result["state"]
	var history_before: String = json(with_history)
	Rules.apply_move(with_history, "right")
	expect(json(with_history) == history_before, "a second move leaves the earlier state untouched")


func _test_determinism() -> void:
	var sequence: Array = ["left", "up", "right", "down", "left", "left", "up", "right", "down", "up", "right", "left"]
	var first: Dictionary = Rules.new_game(2026)
	var second: Dictionary = Rules.new_game(2026)
	expect(json(first) == json(second), "same seed gives the same opening")
	expect(json(Rules.new_game(2027)) != json(first), "different seed gives a different opening")
	for dir in sequence:
		first = Rules.apply_move(first, dir)["state"]
		second = Rules.apply_move(second, dir)["state"]
	expect(json(first) == json(second), "same seed and same moves give the same game")
	expect(json(Rules.normalize(JSON.parse_string(json(first)))) == json(first), "state survives a JSON round trip")


func _test_validation_and_values() -> void:
	var good: Dictionary = Rules.new_game(9)
	expect(Rules.valid_state(good), "a new game validates")
	var tier9: Dictionary = good.duplicate(true)
	tier9["board"][0] = {"kind": "real", "tier": 9}
	expect(not Rules.valid_state(tier9, false), "tier 9 real tile is rejected")
	var unknown: Dictionary = good.duplicate(true)
	unknown["board"][0] = {"kind": "gold", "tier": 1}
	expect(not Rules.valid_state(unknown, false), "unknown kind is rejected")
	var short: Dictionary = good.duplicate(true)
	short["board"].pop_back()
	expect(not Rules.valid_state(short, false), "a board with 15 cells is rejected")
	var rng0: Dictionary = good.duplicate(true)
	rng0["rng"] = 0
	expect(not Rules.valid_state(rng0, false), "zero RNG is rejected")
	var over_wrong: Dictionary = good.duplicate(true)
	over_wrong["over"] = true
	expect(not Rules.valid_state(over_wrong, false), "an over flag that contradicts the board is rejected")
	var bait_high: Array = board_from([". . . .", ". . . .", ". . . .", ". . . ."])
	bait_high[0] = {"kind": "bait", "tier": 5}
	var bad_bait: Dictionary = good.duplicate(true)
	bad_bait["board"] = bait_high
	bad_bait["over"] = not Rules.has_legal_move(bait_high)
	expect(not Rules.valid_state(bad_bait, false), "bait with a tier above 3 is rejected")
	expect(Rules.value(1) == 2 and Rules.value(7) == 128, "tile value is 2 to the tier")
	expect(Rules.real_name(7) == "Masterpiece" and Rules.REAL_NAMES.size() == 7, "seven real tier names")
	expect(Rules.moves_until_slop(0) == 3 and Rules.moves_until_slop(2) == 1 and Rules.moves_until_slop(3) == 3, "forecast counts down to the next Slop")
