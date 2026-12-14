extends RefCounted
## Backgammon rules: pure, seeded, no UI.
##
## Every side counts its own pips: its checkers run from point 24 down to point 1,
## then bear off. A side's row b[side] has 26 cells: [0] borne off, [1..24] points,
## [25] the bar. A point p of side s is the same place as point 25 - p of the other
## side. Side 0 is you, side 1 is the computer.
##
## One state is a Dictionary: b, turn, phase ("roll" | "move" | "over"), dice (as
## rolled), left (dice still to play, four for doubles), seed, rolls (how many
## rolls have been drawn), winner, result, number. Functions return new states;
## they never change the one they are given.

const POINTS := 24
const BAR := 25
const CHECKERS := 15
const START := {24: 2, 13: 5, 8: 3, 6: 5}
const PHASES := ["roll", "move", "over"]


# ── setup and dice ──────────────────────────────────────────────────────────
static func initial_side() -> Array:
	var row: Array = []
	row.resize(26)
	row.fill(0)
	for p in START:
		row[p] = START[p]
	return row


## The same seed and roll number always give the same two dice.
static func roll_at(seed_no: int, n: int) -> Array:
	var rng := RandomNumberGenerator.new()
	rng.seed = hash([seed_no, n, 20261213])
	return [rng.randi_range(1, 6), rng.randi_range(1, 6)]


static func new_game(number: int) -> Dictionary:
	var st := {"b": [initial_side(), initial_side()], "turn": 0, "phase": "roll", "dice": [], "left": [],
		"seed": number, "rolls": 0, "winner": -1, "result": {}, "number": number}
	# Opening roll: each side throws one die; the higher plays both. Ties throw again.
	var d: Array = roll_at(number, 0)
	var n := 1
	while d[0] == d[1]:
		d = roll_at(number, n)
		n += 1
	st["rolls"] = n
	st["turn"] = 0 if d[0] > d[1] else 1
	st["dice"] = d
	st["left"] = d.duplicate()
	st["phase"] = "move"
	return st


## Draws the next roll for the side to move.
static func roll(st: Dictionary) -> Dictionary:
	if st["phase"] != "roll":
		return copy(st)
	var d: Array = roll_at(int(st["seed"]), int(st["rolls"]))
	return with_roll(st, d[0], d[1], int(st["rolls"]) + 1)


## The state after the side to move rolls a and b (used by roll and by the computer's look-ahead).
static func with_roll(st: Dictionary, a: int, b: int, rolls: int = -1) -> Dictionary:
	var n := copy(st)
	n["phase"] = "move"
	n["dice"] = [a, b]
	n["left"] = [a, a, a, a] if a == b else [a, b]
	if rolls >= 0:
		n["rolls"] = rolls
	return n


static func copy(st: Dictionary) -> Dictionary:
	var b: Array = st["b"]
	return {"b": [(b[0] as Array).duplicate(), (b[1] as Array).duplicate()], "turn": st["turn"], "phase": st["phase"],
		"dice": (st["dice"] as Array).duplicate(), "left": (st["left"] as Array).duplicate(), "seed": st["seed"],
		"rolls": st["rolls"], "winner": st["winner"], "result": (st["result"] as Dictionary).duplicate(true),
		"number": st["number"]}


static func key(st: Dictionary) -> String:
	return _k(st["b"][0], st["b"][1], st["left"]) + "|%d|%s" % [st["turn"], st["phase"]]


static func _k(me: Array, opp: Array, left: Array) -> String:
	var bytes := PackedByteArray()
	bytes.resize(52 + left.size())
	for i in 26:
		bytes[i] = me[i]
		bytes[26 + i] = opp[i]
	for i in left.size():
		bytes[52 + i] = left[i]
	return bytes.hex_encode()


# ── queries ─────────────────────────────────────────────────────────────────
static func pips(row: Array) -> int:
	var t := 0
	for p in range(1, 26):
		t += p * int(row[p])
	return t


## Pips still to go for each side: [yours, computer's]. Bar checkers already count 25 each;
## borne-off checkers count nothing. Reads the state only.
static func pip_summary(st: Dictionary) -> Array:
	var b: Array = st["b"]
	return [pips(b[0]), pips(b[1])]


static func all_home(row: Array) -> bool:
	if int(row[25]) > 0:
		return false
	for p in range(7, 25):
		if int(row[p]) > 0:
			return false
	return true


## Checkers of side s that are still in play (not borne off).
static func on_board(row: Array) -> int:
	return CHECKERS - int(row[0])


static func uniq(vals: Array) -> Array:
	var out: Array = []
	for v in vals:
		if not v in out:
			out.append(v)
	return out


# ── legal moves ─────────────────────────────────────────────────────────────
## Every single-die step the rules allow for these dice, ignoring the "use as many
## dice as you can" rule. Step: {from, to, die, hit}. to == 0 means bearing off.
static func raw_steps(me: Array, opp: Array, vals: Array) -> Array:
	var out: Array = []
	var home := all_home(me)
	var froms: Array = []
	if int(me[25]) > 0:
		froms = [25]
	else:
		for p in range(24, 0, -1):
			if int(me[p]) > 0:
				froms.append(p)
	for f in froms:
		for d in vals:
			var to: int = f - int(d)
			if to >= 1:
				var o: int = opp[25 - to]
				if o >= 2:
					continue
				out.append({"from": f, "to": to, "die": d, "hit": o == 1})
			elif home:
				if to < 0:
					var higher := false
					for p in range(f + 1, 7):
						if int(me[p]) > 0:
							higher = true
							break
					if higher:
						continue
				out.append({"from": f, "to": 0, "die": d, "hit": false})
	return out


## Applies one step to the two rows in place (hits send the other side's checker to its bar).
static func do_step(me: Array, opp: Array, s: Dictionary) -> void:
	me[s["from"]] -= 1
	if int(s["to"]) >= 1:
		me[s["to"]] += 1
		if s["hit"]:
			opp[25 - int(s["to"])] -= 1
			opp[25] += 1
	else:
		me[0] += 1


static func _depth(me: Array, opp: Array, left: Array, memo: Dictionary) -> int:
	if left.is_empty():
		return 0
	var k := _k(me, opp, left)
	if memo.has(k):
		return memo[k]
	var best := 0
	for s in raw_steps(me, opp, uniq(left)):
		var m2 := me.duplicate()
		var o2 := opp.duplicate()
		do_step(m2, o2, s)
		var l2 := left.duplicate()
		l2.erase(s["die"])
		var d := 1 + _depth(m2, o2, l2, memo)
		if d > best:
			best = d
			if best == left.size():
				break
	memo[k] = best
	return best


## The steps you may play now. A step is legal when it begins some way of playing as
## many dice as possible; when only one die can be played at all, it must be the larger.
static func legal(st: Dictionary, memo: Dictionary = {}) -> Array:
	if st["phase"] != "move" or (st["left"] as Array).is_empty():
		return []
	var side: int = st["turn"]
	var me: Array = st["b"][side]
	var opp: Array = st["b"][1 - side]
	var left: Array = st["left"]
	var steps: Array = raw_steps(me, opp, uniq(left))
	if steps.is_empty():
		return []
	var depths: Array = []
	var best := 0
	for s in steps:
		var m2 := me.duplicate()
		var o2 := opp.duplicate()
		do_step(m2, o2, s)
		var l2 := left.duplicate()
		l2.erase(s["die"])
		var d := 1 + _depth(m2, o2, l2, memo)
		depths.append(d)
		best = maxi(best, d)
	var out: Array = []
	for i in steps.size():
		if depths[i] == best:
			out.append(steps[i])
	if best == 1 and left.size() == 2 and left[0] != left[1]:
		var big: int = maxi(left[0], left[1])
		var only_big: Array = out.filter(func(s: Dictionary) -> bool: return s["die"] == big)
		if not only_big.is_empty():
			out = only_big
	return out


static func is_legal(st: Dictionary, s: Dictionary) -> bool:
	for c in legal(st):
		if c["from"] == s.get("from") and c["to"] == s.get("to") and c["die"] == s.get("die"):
			return true
	return false


## The state after one step. Winning (all 15 off) ends the game at once.
static func apply_step(st: Dictionary, s: Dictionary) -> Dictionary:
	var n := copy(st)
	var side: int = n["turn"]
	do_step(n["b"][side], n["b"][1 - side], s)
	(n["left"] as Array).erase(s["die"])
	if int(n["b"][side][0]) == CHECKERS:
		n["phase"] = "over"
		n["winner"] = side
		n["left"] = []
		n["result"] = result_of(n, side)
	return n


## "single", "gammon" (the loser has borne off none) or "backgammon" (a gammon and a
## loser checker on the bar or in the winner's home board).
static func result_of(st: Dictionary, winner: int) -> Dictionary:
	var lose: Array = st["b"][1 - winner]
	var kind := "single"
	if int(lose[0]) == 0:
		kind = "gammon"
		var stuck: bool = int(lose[25]) > 0
		for p in range(19, 25):
			stuck = stuck or int(lose[p]) > 0
		if stuck:
			kind = "backgammon"
	return {"winner": winner, "kind": kind, "off": [int(st["b"][0][0]), int(st["b"][1][0])]}


## Points a win is worth. Single game by default; gammons and backgammons count double
## only when the player turns that option on.
static func points(kind: String, gammon_double: bool) -> int:
	return 2 if gammon_double and kind != "single" else 1


## Ends the side's turn once its dice are used or nothing more can be played.
static func end_turn(st: Dictionary) -> Dictionary:
	var n := copy(st)
	if n["phase"] == "over":
		return n
	n["turn"] = 1 - int(n["turn"])
	n["phase"] = "roll"
	n["dice"] = []
	n["left"] = []
	return n


static func turn_finished(st: Dictionary) -> bool:
	return st["phase"] == "move" and legal(st).is_empty()


## Every distinct way to play the roll in full: [{steps, st}], one per final position.
static func plays(st: Dictionary) -> Array:
	var memo := {}
	var seen := {}
	var out := {}
	_walk(st, [], memo, seen, out)
	return out.values()


static func _walk(st: Dictionary, path: Array, memo: Dictionary, seen: Dictionary, out: Dictionary) -> void:
	var steps: Array = legal(st, memo)
	if steps.is_empty():
		var k := _k(st["b"][0], st["b"][1], [])
		if not out.has(k):
			out[k] = {"steps": path, "st": st}
		return
	for s in steps:
		var nx := apply_step(st, s)
		var sk := _k(nx["b"][0], nx["b"][1], nx["left"])
		if seen.has(sk):
			continue
		seen[sk] = true
		_walk(nx, path + [s], memo, seen, out)


# ── validation (for saves) ──────────────────────────────────────────────────
static func _is_num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


static func _row_ok(row: Variant) -> bool:
	if not (row is Array) or (row as Array).size() != 26:
		return false
	var total := 0
	for v in row:
		if not _is_num(v) or int(v) < 0 or int(v) > CHECKERS:
			return false
		total += int(v)
	return total == CHECKERS


static func _dice_ok(a: Variant, max_len: int) -> bool:
	if not (a is Array) or (a as Array).size() > max_len:
		return false
	for v in a:
		if not _is_num(v) or int(v) < 1 or int(v) > 6:
			return false
	return true


static func valid(st: Variant) -> bool:
	if not (st is Dictionary):
		return false
	for k in ["b", "turn", "phase", "dice", "left", "seed", "rolls", "winner", "number"]:
		if not st.has(k):
			return false
	var b: Variant = st["b"]
	if not (b is Array) or (b as Array).size() != 2 or not _row_ok(b[0]) or not _row_ok(b[1]):
		return false
	for p in range(1, 25):
		if int(b[0][p]) > 0 and int(b[1][25 - p]) > 0:
			return false
	if not _is_num(st["turn"]) or int(st["turn"]) < 0 or int(st["turn"]) > 1:
		return false
	if not (st["phase"] is String) or not st["phase"] in PHASES:
		return false
	if not _dice_ok(st["dice"], 2) or not _dice_ok(st["left"], 4):
		return false
	if not _is_num(st["seed"]) or not _is_num(st["rolls"]) or not _is_num(st["number"]) or not _is_num(st["winner"]):
		return false
	var w := int(st["winner"])
	if st["phase"] == "over":
		return w >= 0 and w <= 1 and int(b[w][0]) == CHECKERS
	return w == -1 and int(b[0][0]) < CHECKERS and int(b[1][0]) < CHECKERS


## A valid saved state rebuilt with integer values.
static func normalised(st: Dictionary) -> Dictionary:
	var n := {"b": [[], []], "turn": int(st["turn"]), "phase": str(st["phase"]), "dice": [], "left": [],
		"seed": int(st["seed"]), "rolls": maxi(0, int(st["rolls"])), "winner": int(st["winner"]),
		"result": {}, "number": int(st["number"])}
	for s in 2:
		for v in st["b"][s]:
			(n["b"][s] as Array).append(int(v))
	for v in st["dice"]:
		(n["dice"] as Array).append(int(v))
	for v in st["left"]:
		(n["left"] as Array).append(int(v))
	if n["phase"] == "over":
		n["result"] = result_of(n, int(n["winner"]))
	return n
