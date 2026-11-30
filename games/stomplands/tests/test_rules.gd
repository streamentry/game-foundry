extends SceneTree
## Rule coverage for Stomplands (spec section 3.4). Prints "Rules: N checks, M failures".
const Codes = preload("res://scripts/codes.gd")
const Rules = preload("res://scripts/rules.gd")
const Giants = preload("res://scripts/giants.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func idx(r: int, c: int) -> int:
	return r * 5 + c


func cells(pairs: Dictionary) -> Array:
	var out: Array = []
	out.resize(Codes.CELLS)
	out.fill(Codes.EMPTY)
	for key in pairs.keys():
		out[int(key)] = int(pairs[key])
	return out


func at(st: Dictionary, r: int, c: int) -> int:
	return int((st["cells"] as Array)[idx(r, c)])


func giant(r: int, c: int, power: int, wild: bool) -> Dictionary:
	return {"r": r, "c": c, "power": power, "wild": wild}


func strip(st: Dictionary) -> Dictionary:
	var copy: Dictionary = st.duplicate(true)
	copy.erase("changed")
	return copy


func count_giants(st: Dictionary, wild: bool) -> int:
	var n: int = 0
	for g: Dictionary in st["giants"]:
		if bool(g["wild"]) == wild:
			n += 1
	return n


func _initialize() -> void:
	_check_setup()
	_check_merges()
	_check_hatch()
	_check_giant_steps()
	_check_combat()
	_check_rubble_and_wild()
	_check_game_over_and_spawns()
	print("Rules: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_setup() -> void:
	var g: Dictionary = Rules.new_game(42)
	var n: int = 0
	for v in g["cells"]:
		if int(v) != 0:
			n += 1
	expect(n == 2 and (g["cells"] as Array).size() == 25, "new game starts with two buildings on 25 cells")
	expect(not bool(g["over"]) and int(g["score"]) == 0 and int(g["moves"]) == 0, "new game is fresh")
	expect(Rules.new_game(42)["cells"] == g["cells"] and Rules.new_game(42)["rng"] == g["rng"], "same seed gives the same start")
	expect(Rules.new_game(43)["rng"] != g["rng"] or Rules.new_game(43)["cells"] != g["cells"], "a different seed gives a different start")
	var a: Dictionary = g
	var b: Dictionary = g
	for i in range(30):
		var dir: String = Codes.DIRS[i % 4]
		a = Rules.apply_move(a, dir)
		b = Rules.apply_move(b, dir)
	expect(strip(a) == strip(b), "same seed and same moves give identical states")
	var snapshot: Dictionary = g.duplicate(true)
	Rules.apply_move(g, "left")
	expect(g == snapshot, "apply_move never changes its input (immutability)")
	var still: Dictionary = Rules.custom(cells({idx(0, 0): 1}))
	var same: Dictionary = Rules.apply_move(still, "left")
	expect(not bool(same["changed"]) and strip(same) == strip(still), "a no-change move returns an identical state with changed=false")
	expect(not bool(Rules.apply_move(still, "up")["changed"]), "a no-change move spawns nothing and keeps the rng")
	var base: Dictionary = Rules.custom(cells({idx(2, 0): 1, idx(3, 4): 1}), [], {"rng": 99})
	var first: Dictionary = Rules.apply_move(base, "right")
	var again: Dictionary = Rules.apply_move(base, "right")
	expect(first == again, "restoring a state and replaying a move gives the same spawn (undo keeps the rng)")
	expect(bool(first["changed"]) and int(first["rng"]) != 99, "a changing move advances the rng")
	expect(int(first["moves"]) == 1, "a changing move counts once")


func _check_merges() -> void:
	var t: Dictionary = Rules.turn_only(Rules.custom(cells({0: 1, 1: 1})), "left")
	expect(at(t, 0, 0) == 2 and at(t, 0, 1) == 0 and int(t["score"]) == 4, "two Huts merge into a Suburb for 4 points")
	t = Rules.turn_only(Rules.custom(cells({0: 1, 1: 1, 2: 1, 3: 1})), "left")
	expect(at(t, 0, 0) == 2 and at(t, 0, 1) == 2 and at(t, 0, 2) == 0 and int(t["score"]) == 8, "a row of four Huts makes two Suburbs")
	t = Rules.turn_only(Rules.custom(cells({0: 2, 1: 2, 2: 3})), "left")
	expect(at(t, 0, 0) == 3 and at(t, 0, 1) == 3 and at(t, 0, 2) == 0, "a tile merges at most once per move")
	expect(int(t["score"]) == 8, "merging two Suburbs scores the new tile value 8")
	var bump: Dictionary = Rules.turn_only(Rules.custom(cells({0: 1, 1: 2, 2: 3})), "left")
	expect(not bool(bump["changed"]) and at(bump, 0, 2) == 3, "unequal neighbours bump and nothing changes")
	t = Rules.turn_only(Rules.custom(cells({0: 4, 1: 4})), "left")
	expect(at(t, 0, 0) == 5 and int(t["score"]) == 32, "two Towers merge into a Skyscraper for 32 points")
	t = Rules.turn_only(Rules.custom(cells({0: 1, 1: 2})), "left")
	expect(not bool(t["changed"]) and int(t["score"]) == 0, "different tiers never merge")


func _check_hatch() -> void:
	var t: Dictionary = Rules.turn_only(Rules.custom(cells({0: 5, 1: 5})), "left")
	var gs: Array = t["giants"]
	expect(gs.size() == 1 and not bool(gs[0]["wild"]) and int(gs[0]["r"]) == 0 and int(gs[0]["c"]) == 0 and int(gs[0]["power"]) == 3, "two Skyscrapers hatch a player Giant at power 3")
	expect(at(t, 0, 0) == 0 and at(t, 0, 1) == 0 and int(t["score"]) == 32, "hatch clears its footprint and scores 32")
	expect(int(t["hatch_move"]) == 1 and int(Rules.apply_move(Rules.custom(cells({0: 5, 1: 5})), "left")["hatch_move"]) == 1, "the first hatch records its move number")
	t = Rules.turn_only(Rules.custom(cells({3: 5, 4: 5})), "right")
	gs = t["giants"]
	expect(gs.size() == 1 and int(gs[0]["r"]) == 0 and int(gs[0]["c"]) == 3, "hatch anchor clamps to column 3 at the right edge")
	t = Rules.turn_only(Rules.custom(cells({idx(3, 4): 5, idx(4, 4): 5, idx(3, 3): 3, idx(4, 3): 1}), []), "down")
	gs = t["giants"]
	expect(gs.size() == 1 and int(gs[0]["r"]) == 3 and int(gs[0]["c"]) == 3, "hatch anchor clamps to (3,3) at the bottom right")
	expect(int(t["score"]) == 32 + 8 + 2, "hatch absorbs the Downtown and the Hut under its footprint")
	var with_giant: Dictionary = Rules.custom(cells({0: 5, 1: 5}), [giant(2, 2, 3, false)])
	t = Rules.turn_only(with_giant, "left")
	expect(at(t, 0, 0) == 5 and at(t, 0, 1) == 5 and count_giants(t, false) == 1, "a second Skyscraper pair bumps while a player Giant exists")
	var blocked: Dictionary = Rules.turn_only(Rules.custom(cells({0: 5, 1: 5}), [giant(1, 3, 3, true)]), "right")
	expect(Giants.player_index(blocked) == -1, "a hatch whose footprint overlaps a Wild Giant is blocked")
	expect(count_giants(blocked, true) == 1, "the Wild Giant survives a blocked hatch")


func _check_giant_steps() -> void:
	var board: Array = cells({idx(1, 0): 1, idx(1, 1): 2, idx(2, 0): 1, idx(2, 1): 5})
	var t: Dictionary = Rules.turn_only(Rules.custom(board, [giant(1, 2, 3, false)]), "left")
	var g: Dictionary = (t["giants"] as Array)[0]
	expect(int(g["r"]) == 1 and int(g["c"]) == 1, "the player Giant steps one cell in the swipe direction")
	expect(int(g["power"]) == 4, "crushing one Skyscraper adds 1 power")
	expect(at(t, 1, 1) == 0 and at(t, 2, 1) == 0 and at(t, 1, 3) == 6 and at(t, 2, 3) == 6, "crushed buildings become Rubble in the cells the Giant left")
	expect(at(t, 1, 0) == 1 and at(t, 2, 0) == 1, "buildings outside the Giant's path are untouched")
	var jam: Dictionary = Rules.turn_only(Rules.custom(cells({idx(1, 0): 1, idx(1, 1): 6}), [giant(1, 2, 3, false)]), "left")
	g = (jam["giants"] as Array)[0]
	expect(int(g["c"]) == 2, "Rubble in the entering cell blocks the Giant")
	var corner: Dictionary = Rules.turn_only(Rules.custom(cells({}), [giant(0, 0, 3, false)]), "up")
	expect(not bool(corner["changed"]) and int(((corner["giants"] as Array)[0])["r"]) == 0, "the Giant cannot leave the board")
	var wild_move: Dictionary = Rules.turn_only(Rules.custom(cells({idx(4, 4): 5}), [giant(0, 0, 3, true)]), "right")
	var w: Dictionary = (wild_move["giants"] as Array)[0]
	expect(int(w["r"]) == 1 and int(w["c"]) == 0, "a Wild Giant steps along the row axis first, toward the highest building")
	var standoff: Dictionary = Rules.turn_only(Rules.custom(cells({idx(4, 0): 5}), [giant(2, 0, 3, false), giant(0, 0, 3, true)]), "right")
	var wild_now: Dictionary = (standoff["giants"] as Array)[1]
	var player_now: Dictionary = (standoff["giants"] as Array)[0]
	expect(int(wild_now["r"]) == 0 and int(wild_now["c"]) == 0, "a Wild Giant is blocked by the player's Giant")
	expect(int(player_now["c"]) == 1 and int(player_now["power"]) == 3 and int(standoff["wild_defeated"]) == 0, "no combat happens when the Wild Giant is blocked")


func _check_combat() -> void:
	var win: Dictionary = Rules.turn_only(Rules.custom(cells({}), [giant(1, 0, 3, false), giant(1, 2, 2, true)]), "right")
	var gs: Array = win["giants"]
	expect(gs.size() == 1 and int(gs[0]["power"]) == 2 and int(gs[0]["c"]) == 1 and not bool(gs[0]["wild"]), "higher power wins; the winner loses half the loser's power")
	expect(int(win["score"]) == 400 and int(win["wild_defeated"]) == 1, "winning scores 200 x the loser's power and counts one defeated Wild Giant")
	var lose: Dictionary = Rules.turn_only(Rules.custom(cells({}), [giant(1, 0, 2, false), giant(1, 2, 3, true)]), "right")
	gs = lose["giants"]
	expect(gs.size() == 1 and bool(gs[0]["wild"]) and int(gs[0]["power"]) == 2, "a lower-power Giant is removed and the Wild Giant keeps 3 - 1 = 2 power")
	expect(int(lose["score"]) == 0 and int(lose["moves"]) == 0, "losing scores nothing and the run goes on")
	var tie: Dictionary = Rules.turn_only(Rules.custom(cells({}), [giant(1, 0, 3, false), giant(1, 2, 3, true)]), "right")
	gs = tie["giants"]
	expect(gs.size() == 2 and int(gs[0]["c"]) == 0 and int(gs[0]["power"]) == 2 and int(gs[1]["power"]) == 2, "a tie bounces both Giants and costs each 1 power")


func _check_rubble_and_wild() -> void:
	var v: Dictionary = Rules.turn_only(Rules.custom(cells({0: 6, 1: 6})), "left")
	expect(at(v, 0, 0) == 0 and at(v, 0, 1) == 0 and int(v["score"]) == 10, "Rubble meeting Rubble vanishes for 10 points")
	var mixed: Dictionary = Rules.turn_only(Rules.custom(cells({0: 6, 1: 1})), "left")
	expect(at(mixed, 0, 0) == 6 and at(mixed, 0, 1) == 1, "Rubble never merges with buildings")
	var due: Dictionary = Rules.apply_move(Rules.custom(cells({0: 1}), [], {"moves": 25, "hatch_move": 1, "rng": 5}), "right")
	expect(count_giants(due, true) == 1, "a Wild Giant arrives on the 25th move after the first hatch")
	var arrived: Dictionary = (due["giants"] as Array)[0]
	var edge: bool = int(arrived["r"]) == 0 or int(arrived["r"]) == 3 or int(arrived["c"]) == 0 or int(arrived["c"]) == 3
	expect(edge and int(arrived["power"]) == 3, "a Wild Giant enters on an edge at power 3")
	var early: Dictionary = Rules.apply_move(Rules.custom(cells({0: 1}), [], {"moves": 24, "hatch_move": 1, "rng": 5}), "right")
	expect(count_giants(early, true) == 0 and int(early["moves"]) == 25, "no Wild Giant before the 25th move after the hatch")
	var ring: Dictionary = {}
	for i in range(5):
		ring[idx(0, i)] = 6
		ring[idx(4, i)] = 6
		ring[idx(i, 0)] = 6
		ring[idx(i, 4)] = 6
	var jammed: Dictionary = Rules.custom(cells(ring))
	expect(not Giants.try_spawn_wild(jammed), "no Wild Giant when every edge 2x2 is blocked")
	jammed["hatch_move"] = 1
	jammed["moves"] = 26
	Giants.maybe_spawn_wild(jammed)
	expect(bool(jammed["wild_due"]) and count_giants(jammed, true) == 0, "a due Wild Giant waits while the edge is blocked")
	(jammed["cells"] as Array)[2] = 0
	(jammed["cells"] as Array)[3] = 0
	Giants.maybe_spawn_wild(jammed)
	expect(not bool(jammed["wild_due"]) and count_giants(jammed, true) == 1, "the waiting Wild Giant arrives on the next free edge")
	var veteran: Dictionary = Rules.custom(cells({}), [], {"wild_defeated": 2})
	Giants.try_spawn_wild(veteran)
	expect(int(((veteran["giants"] as Array)[0])["power"]) == 5, "a Wild Giant's power is 3 plus the Wild Giants defeated")
	expect(Rules.wild_countdown(Rules.custom(cells({}), [], {"hatch_move": 1, "moves": 1})) == 25, "countdown starts at 25 right after a hatch")
	expect(Rules.wild_countdown(Rules.custom(cells({}))) == -1, "no countdown before the first hatch")


func _check_game_over_and_spawns() -> void:
	var checker: Dictionary = {}
	for r in range(5):
		for c in range(5):
			checker[idx(r, c)] = 1 if (r + c) % 2 == 0 else 2
	var full: Dictionary = Rules.custom(cells(checker))
	expect(bool(full["over"]), "a full board with no merges and no giants is game over")
	var ended: Dictionary = Rules.apply_move(full, "left")
	expect(not bool(ended["changed"]) and strip(ended) == strip(full), "no moves change anything after game over")
	var almost: Dictionary = checker.duplicate()
	almost.erase(idx(0, 0))
	expect(not bool(Rules.custom(cells(almost))["over"]), "a single empty cell keeps the game going")
	var rng_state: int = 12345
	var huts: int = 0
	var total: int = 0
	for i in range(2000):
		var pool: Dictionary = Rules.custom(cells({}), [], {"rng": rng_state})
		Rules.spawn_building(pool)
		rng_state = int(pool["rng"])
		for v in pool["cells"]:
			if int(v) == Codes.HUT:
				huts += 1
			if int(v) != 0:
				total += 1
	var share: float = float(huts) / float(total)
	expect(total == 2000 and share > 0.86 and share < 0.94, "Hut spawns are about 90 percent (got %.3f)" % share)
	var fenced: Dictionary = Rules.custom(cells({}), [giant(0, 0, 3, false)])
	var bad: int = 0
	for i in range(200):
		Rules.spawn_building(fenced)
	for f in [0, 1, 5, 6]:
		if int((fenced["cells"] as Array)[f]) != 0:
			bad += 1
	expect(bad == 0, "spawns never land under a Giant's footprint")
