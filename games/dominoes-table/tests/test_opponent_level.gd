extends SceneTree
## The computer levels: Sharp beats Relaxed over seeded rounds in both modes with the seats
## swapped, Sharp never reads the opponent's hand, and Sharp always plays a legal tile.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


## One seeded round. Seat `sharp_seat` uses choose_sharp, the other seat uses choose.
func play_round(n: int, mode: String, sharp_seat: int) -> Dictionary:
	var st := R.deal(n, mode)
	var guard := 0
	while st["phase"] == "play" and guard < 2000:
		guard += 1
		var who: int = st["turn"]
		while R.can_draw(st, who):
			st = R.draw(st, who)
		var p: Dictionary = AI.choose_sharp(st, who) if who == sharp_seat else AI.choose(st, who)
		if p.is_empty():
			st = R.pass_turn(st, who)
		else:
			st = R.play(st, who, p["tile"], p["end"])
	return st


func _run() -> void:
	var total := {"sharp_points": 0, "relaxed_points": 0, "sharp_wins": 0, "relaxed_wins": 0}
	for mode in R.MODES:
		var m := {"sharp_points": 0, "relaxed_points": 0, "sharp_wins": 0, "relaxed_wins": 0, "bad": 0}
		for sharp_seat in [1, 0]:
			for n in range(1, 401):
				var st := play_round(n, mode, sharp_seat)
				if st["phase"] != "over" or not R.valid(st):
					m["bad"] += 1
					continue
				var w: int = st["result"]["winner"]
				if w < 0:
					continue
				var pts: int = st["result"]["points"]
				var key := "sharp" if w == sharp_seat else "relaxed"
				m[key + "_points"] += pts
				m[key + "_wins"] += 1
		expect(m["bad"] == 0, "%s: every seeded round ends legally (%d bad)" % [mode, m["bad"]])
		print("%s, 800 rounds (seats swapped): sharp %d points / %d rounds, relaxed %d points / %d rounds" % [
			mode, m["sharp_points"], m["sharp_wins"], m["relaxed_points"], m["relaxed_wins"]])
		for k in ["sharp_points", "relaxed_points", "sharp_wins", "relaxed_wins"]:
			total[k] += m[k]
	print("combined: sharp %d points / %d rounds, relaxed %d points / %d rounds" % [
		total["sharp_points"], total["sharp_wins"], total["relaxed_points"], total["relaxed_wins"]])
	expect(total["sharp_points"] > total["relaxed_points"], "Sharp scores more points than Relaxed (%d vs %d)" % [total["sharp_points"], total["relaxed_points"]])
	expect(total["sharp_wins"] > total["relaxed_wins"], "Sharp wins more rounds than Relaxed (%d vs %d)" % [total["sharp_wins"], total["relaxed_wins"]])

	# Positions where the computer is to move, sampled from seeded rounds of both modes.
	var positions: Array = []
	for mode in R.MODES:
		for n in range(1, 121):
			var st := R.deal(n, mode)
			var guard := 0
			while st["phase"] == "play" and guard < 2000 and positions.size() < 400:
				guard += 1
				var who: int = st["turn"]
				while R.can_draw(st, who):
					st = R.draw(st, who)
				if not R.legal_plays(st, who).is_empty():
					positions.append({"st": R.copy(st), "who": who})
				var p := AI.choose(st, who)
				if p.is_empty():
					st = R.pass_turn(st, who)
				else:
					st = R.play(st, who, p["tile"], p["end"])
	positions = positions.slice(0, 200)

	var legal_bad := 0
	var hidden_bad := 0
	for pos in positions:
		var st: Dictionary = pos["st"]
		var who: int = pos["who"]
		var p := AI.choose_sharp(st, who)
		if p.is_empty() or not _is_legal(st, who, p):
			legal_bad += 1
		# Same position with the opponent's hand swapped for boneyard tiles (sizes kept).
		var other := R.copy(st)
		var opp: Array = other["hands"][1 - who]
		var yard: Array = other["boneyard"]
		if yard.size() >= opp.size():
			for i in opp.size():
				var a: int = opp[i]
				opp[i] = yard[i]
				yard[i] = a
		else:
			var pool: Array = opp + yard
			pool.reverse()
			other["hands"][1 - who] = pool.slice(0, opp.size())
			other["boneyard"] = pool.slice(opp.size())
		var q := AI.choose_sharp(other, who)
		if p != q:
			hidden_bad += 1
	expect(positions.size() == 200, "200 sampled positions (%d)" % positions.size())
	expect(legal_bad == 0, "choose_sharp returns a legal play in every position with one (%d bad)" % legal_bad)
	expect(hidden_bad == 0, "choose_sharp ignores the opponent's hand (%d of 200 changed)" % hidden_bad)
	var stuck := {"mode": "block", "number": 1, "hands": [[R.tile_id(1, 2)], [R.tile_id(3, 4)]], "boneyard": [],
		"chain": [{"t": R.tile_id(6, 6), "l": 6, "r": 6}], "turn": 0, "phase": "play", "passes": 0, "result": {}}
	expect(AI.choose_sharp(stuck, 0).is_empty(), "choose_sharp returns {} with no legal play")

	print("test_opponent_level: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _is_legal(st: Dictionary, who: int, p: Dictionary) -> bool:
	for q in R.legal_plays(st, who):
		if q["tile"] == p["tile"] and q["end"] == p["end"]:
			return true
	return false
