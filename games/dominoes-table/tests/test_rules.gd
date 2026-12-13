extends SceneTree
## Pure Dominoes rules: the set, the seeded deal, the chain and its open ends, doubles,
## Draw and Block play, going out, blocked rounds, scoring, save validation, the computer
## and whole computer-vs-computer rounds in both modes.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## A crafted table. `links` are [left, right] pairs in chain order; hands are [a, b] pairs.
func table(links: Array, mine: Array, theirs: Array, mode: String = "draw", turn: int = 0) -> Dictionary:
	var chain: Array = []
	var used := {}
	for lk in links:
		var t := R.tile_id(lk[0], lk[1])
		chain.append({"t": t, "l": lk[0], "r": lk[1]})
		used[t] = true
	var hands: Array = [[], []]
	for pr in mine:
		hands[0].append(R.tile_id(pr[0], pr[1]))
	for pr in theirs:
		hands[1].append(R.tile_id(pr[0], pr[1]))
	for h in hands:
		for t in h:
			used[t] = true
	var yard: Array = []
	for t in 28:
		if not used.has(t):
			yard.append(t)
	return {"mode": mode, "number": 1, "hands": hands, "boneyard": yard, "chain": chain,
		"turn": turn, "phase": "play", "passes": 0, "result": {}}


func tid(a: int, b: int) -> int:
	return R.tile_id(a, b)


func all_tiles(st: Dictionary) -> Array:
	var out: Array = []
	out.append_array(st["hands"][0])
	out.append_array(st["hands"][1])
	out.append_array(st["boneyard"])
	for l in st["chain"]:
		out.append(l["t"])
	out.sort()
	return out


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_set_and_deal()
	_chain_and_places()
	_play_rules()
	_draw_and_pass()
	_round_end()
	_scoring()
	_validation()
	_ai()
	_whole_rounds()
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _set_and_deal() -> void:
	var seen := {}
	var total := 0
	for t in 28:
		seen["%d-%d" % [R.low(t), R.high(t)]] = true
		total += R.pips(t)
		expect(R.low(t) <= R.high(t) and R.tile_id(R.low(t), R.high(t)) == t and R.tile_id(R.high(t), R.low(t)) == t, "tile %d round-trips" % t)
	expect(seen.size() == 28, "the double-six set has 28 different tiles")
	expect(total == 168, "all pips add to 168 (got %d)" % total)
	var doubles := 0
	for t in 28:
		doubles += 1 if R.is_double(t) else 0
	expect(doubles == 7, "seven doubles")
	expect(R.name_of(tid(4, 6)) == "6-4" and R.spoken(tid(5, 5)) == "double five" and R.spoken(tid(0, 3)) == "three-blank", "names read well")
	var d := R.deal(1)
	expect((d["hands"][0] as Array).size() == 7 and (d["hands"][1] as Array).size() == 7 and (d["boneyard"] as Array).size() == 14, "7 tiles each and a boneyard of 14")
	expect(all_tiles(d) == range(28), "every tile is dealt exactly once")
	expect(R.key(R.deal(9)) == R.key(R.deal(9)), "a round number always deals the same")
	expect(R.key(R.deal(9)) != R.key(R.deal(11)), "different rounds deal differently")
	expect(R.key(R.deal(9, "draw")) != R.key(R.deal(9, "block")), "mode is part of the state")
	expect(R.deal(1)["turn"] == 0 and R.deal(2)["turn"] == 1 and R.deal(7)["turn"] == 0, "odd rounds you lead, even rounds the computer")
	expect(R.deal(3, "nonsense")["mode"] == "draw", "an unknown mode falls back to draw")
	expect(R.valid(d), "a fresh deal is valid")
	var moved := R.copy(d)
	(moved["hands"][0] as Array).clear()
	expect((d["hands"][0] as Array).size() == 7, "copy is deep")


func _chain_and_places() -> void:
	var empty := R.deal(1)
	expect(R.ends(empty)["l"] == -1, "an empty chain has no open numbers")
	var first: int = empty["hands"][0][0]
	expect(R.places(empty, first) == ["r"], "any tile can lead, in one place")
	expect(R.legal_plays(empty, 0).size() == 7, "all seven tiles can lead")
	var st := table([[3, 3], [3, 5], [5, 1], [1, 4]], [[4, 2], [3, 6], [0, 0]], [[6, 6]])
	expect(R.ends(st)["l"] == 3 and R.ends(st)["r"] == 4, "open numbers are 3 and 4")
	expect(R.places(st, tid(4, 2)) == ["r"], "the 4-2 fits only the right end")
	expect(R.places(st, tid(3, 6)) == ["l"], "the 3-6 fits only the left end")
	expect(R.places(st, tid(0, 0)).is_empty(), "the 0-0 fits nowhere")
	var both := table([[3, 3], [3, 4]], [[3, 4 + 1]], [])
	both["chain"] = [{"t": tid(3, 3), "l": 3, "r": 3}]
	expect(R.ends(both)["l"] == 3 and R.ends(both)["r"] == 3, "a lone double has the same number on both ends")
	expect(R.places(both, tid(3, 5)) == ["r"], "when both ends show the same number there is one place")
	var both2 := table([[2, 5], [5, 4]], [[4, 2], [4, 4], [1, 5]], [])
	expect(R.places(both2, tid(4, 2)) == ["l", "r"], "a tile that fits both ends offers both places")
	expect(R.places(both2, tid(4, 4)) == ["r"], "the double 4 fits only the right")
	expect(R.playable_tiles(both2, 0).size() == 2 and R.legal_plays(both2, 0).size() == 3, "playable tiles are listed once each, plays once per place")


func _play_rules() -> void:
	var st := table([[3, 3], [3, 5], [5, 1], [1, 4]], [[4, 2], [3, 6], [0, 0]], [[6, 6]])
	var r := R.play(st, 0, tid(4, 2), "r")
	expect((r["chain"] as Array).size() == 5 and r["chain"][4]["l"] == 4 and r["chain"][4]["r"] == 2, "4-2 on the right shows 4 then 2")
	expect(R.ends(r)["r"] == 2 and r["turn"] == 1 and not tid(4, 2) in r["hands"][0], "the new open number is 2 and the turn passes")
	expect((st["chain"] as Array).size() == 4, "play does not change the old state")
	var l := R.play(st, 0, tid(3, 6), "l")
	expect(l["chain"][0]["l"] == 6 and l["chain"][0]["r"] == 3 and R.ends(l)["l"] == 6, "3-6 on the left shows 6 then 3")
	var l2 := R.play(st, 0, tid(3, 3), "l")
	expect(R.key(l2) == R.key(st), "a tile you do not hold changes nothing")
	var bad := R.play(st, 0, tid(0, 0), "r")
	expect(R.key(bad) == R.key(st), "an illegal play changes nothing")
	var wrong_turn := R.play(st, 1, tid(6, 6), "r")
	expect(R.key(wrong_turn) == R.key(st), "playing out of turn changes nothing")
	var wrong_end := R.play(st, 0, tid(4, 2), "l")
	expect(R.key(wrong_end) == R.key(st), "the wrong end changes nothing")
	# Doubles go on end to end: 4-4 on a 4.
	var dbl := table([[2, 4]], [[4, 4], [5, 5]], [[1, 1]])
	var d2 := R.play(dbl, 0, tid(4, 4), "r")
	expect(d2["chain"][1]["l"] == 4 and d2["chain"][1]["r"] == 4 and R.ends(d2)["r"] == 4, "a double leaves the same number open")
	# Chain stays linked across a mix of plays.
	var st2 := R.deal(5)
	var who := 0
	for i in 40:
		var plays := R.legal_plays(st2, st2["turn"])
		if st2["phase"] != "play" or plays.is_empty():
			break
		who = st2["turn"]
		st2 = R.play(st2, who, plays[0]["tile"], plays[0]["end"])
		var ok := true
		for j in range(1, (st2["chain"] as Array).size()):
			ok = ok and st2["chain"][j - 1]["r"] == st2["chain"][j]["l"]
		expect(ok, "the chain stays linked after play %d" % i)


func _draw_and_pass() -> void:
	var stuck := table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1], [2, 4]])
	expect(R.playable_tiles(stuck, 0).is_empty(), "no tile fits")
	expect(R.can_draw(stuck, 0) and not R.can_pass(stuck, 0), "draw mode: with nothing to play you draw")
	var drawn := R.draw(stuck, 0)
	expect((drawn["hands"][0] as Array).size() == 3 and (drawn["boneyard"] as Array).size() == (stuck["boneyard"] as Array).size() - 1, "drawing moves one tile to your hand")
	expect(drawn["turn"] == 0, "drawing does not end the turn")
	expect(all_tiles(drawn) == range(28), "drawing keeps all 28 tiles")
	expect(R.key(R.draw(stuck, 1)) == R.key(stuck), "you cannot draw on the computer's turn")
	var fits := table([[6, 6], [6, 0]], [[6, 2], [3, 3]], [[1, 1]])
	expect(not R.can_draw(fits, 0) and not R.can_pass(fits, 0), "with a tile to play you neither draw nor pass")
	expect(R.key(R.draw(fits, 0)) == R.key(fits), "an illegal draw changes nothing")
	var block := table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1], [2, 4]], "block")
	expect(not R.can_draw(block, 0) and R.can_pass(block, 0), "block mode: you pass instead of drawing")
	var dry := table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1], [2, 4]])
	dry["boneyard"] = []
	expect(not R.can_draw(dry, 0) and R.can_pass(dry, 0), "draw mode with an empty boneyard: you pass")
	var lead := R.deal(1)
	expect(not R.can_draw(lead, 0) and not R.can_pass(lead, 0), "you cannot draw or pass before the first tile")
	var passed := R.pass_turn(block, 0)
	expect(passed["turn"] == 1 and passed["passes"] == 1 and passed["phase"] == "play", "a pass hands the turn over")


func _round_end() -> void:
	var win := table([[3, 3], [3, 5], [5, 1], [1, 4]], [[4, 2]], [[6, 6], [5, 5], [2, 6], [0, 0]])
	var out := R.play(win, 0, tid(4, 2), "r")
	expect(out["phase"] == "over" and out["result"]["kind"] == "domino" and out["result"]["winner"] == 0, "emptying your hand ends the round")
	expect(out["result"]["points"] == 30, "you score the pips left in the other hand (got %s)" % out["result"]["points"])
	expect(R.add_score([10, 20], out["result"]) == [40, 20], "the points go to the winner")
	var cwin := table([[3, 3], [3, 5]], [[6, 6], [5, 5]], [[5, 4]], "draw", 1)
	var c_out := R.play(cwin, 1, tid(5, 4), "r")
	expect(c_out["result"]["winner"] == 1 and c_out["result"]["points"] == 22, "the computer going out scores your pips")
	# Blocked: both pass in a row.
	var block := table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1], [2, 4]], "block")
	var b1 := R.pass_turn(block, 0)
	var b2 := R.pass_turn(b1, 1)
	expect(b2["phase"] == "over" and b2["result"]["kind"] == "block", "two passes in a row block the round")
	expect(b2["result"]["winner"] == 1 and b2["result"]["points"] == 1, "the lower hand wins the difference (computer 8 vs 9)")
	var tie := table([[6, 6], [6, 0]], [[1, 2], [1, 1]], [[2, 3]], "block")
	var t2 := R.pass_turn(R.pass_turn(tie, 0), 1)
	expect(t2["result"]["kind"] == "tie" and t2["result"]["winner"] == -1 and t2["result"]["points"] == 0, "equal hands tie with no score")
	# A play between passes resets the count.
	var mid := table([[6, 6], [6, 0]], [[1, 2], [6, 4]], [[1, 1], [2, 4]], "block")
	mid["hands"][0] = [tid(1, 2)]
	mid["hands"][1] = [tid(0, 3), tid(1, 1)]
	var m1 := R.pass_turn(mid, 0)
	var m2 := R.play(m1, 1, tid(0, 3), "r")
	expect(m2["passes"] == 0 and m2["phase"] == "play", "a play resets the pass count")


func _scoring() -> void:
	expect(R.match_winner([99, 99]) == -1, "nobody has 100 yet")
	expect(R.match_winner([100, 40]) == 0 and R.match_winner([20, 105]) == 1, "first to 100 wins")
	expect(R.add_score([5, 5], {"winner": -1, "points": 0}) == [5, 5], "a tie scores nothing")
	var s := [0, 0]
	for i in 4:
		s = R.add_score(s, {"winner": 0, "points": 30})
	expect(s == [120, 0] and R.match_winner(s) == 0, "scores add up across rounds")


func _validation() -> void:
	var st := R.deal(4)
	var back: Variant = JSON.parse_string(JSON.stringify(st))
	expect(R.valid(back), "a state survives a JSON round trip")
	var norm := R.normalised(back)
	expect(R.key(norm) == R.key(st), "normalised turns floats back into ints")
	var played := R.play(R.deal(1), 0, R.deal(1)["hands"][0][0], "r")
	var back2: Variant = JSON.parse_string(JSON.stringify(played))
	expect(R.valid(back2) and R.key(R.normalised(back2)) == R.key(played), "a state with a chain survives a round trip")
	var dup := R.copy(st)
	dup["hands"][0][0] = dup["hands"][1][0]
	expect(not R.valid(dup), "a duplicated tile is invalid")
	var missing := R.copy(st)
	(missing["boneyard"] as Array).pop_back()
	expect(not R.valid(missing), "a missing tile is invalid")
	var bad_phase := R.copy(st)
	bad_phase["phase"] = "later"
	expect(not R.valid(bad_phase), "an unknown phase is invalid")
	var bad_mode := R.copy(st)
	bad_mode["mode"] = "rummy"
	expect(not R.valid(bad_mode), "an unknown mode is invalid")
	var bad_turn := R.copy(st)
	bad_turn["turn"] = 2
	expect(not R.valid(bad_turn), "a turn other than 0 or 1 is invalid")
	var nan := R.copy(st)
	nan["turn"] = NAN
	expect(not R.valid(nan), "NaN is invalid")
	var broken := R.copy(played)
	broken["chain"][0]["r"] = (int(broken["chain"][0]["r"]) + 1) % 7
	expect(not R.valid(broken), "a chain link that does not match its tile is invalid")
	var gap := table([[3, 3], [3, 5], [5, 1]], [[4, 2]], [[6, 6]])
	gap["chain"][2]["l"] = 4
	gap["chain"][2]["t"] = tid(4, 1)
	expect(not R.valid(gap), "links that do not join are invalid")
	var yard_dup := R.copy(st)
	(yard_dup["boneyard"] as Array)[0] = yard_dup["hands"][0][0]
	expect(not R.valid(yard_dup), "a boneyard tile that is also in a hand is invalid")
	var junk := {"mode": "draw", "number": 1, "hands": "x", "boneyard": [], "chain": [], "turn": 0, "phase": "play", "passes": 0}
	expect(not R.valid(junk) and not R.valid(null) and not R.valid([1, 2]), "junk is invalid")
	var oob := R.copy(st)
	oob["hands"][0][0] = 99
	expect(not R.valid(oob), "an out-of-range tile id is invalid")


func _ai() -> void:
	var st := table([[3, 3], [3, 5], [5, 1], [1, 4]], [], [[4, 2], [3, 6], [4, 4], [0, 4]], "draw", 1)
	var p := AI.choose(st, 1)
	expect(p["tile"] == tid(4, 4), "with more than three tiles it plays a double first")
	var small := table([[3, 3], [3, 5], [5, 1], [1, 4]], [], [[4, 2], [3, 6], [4, 4]], "draw", 1)
	var p2 := AI.choose(small, 1)
	expect(p2["tile"] == tid(3, 6), "with three tiles left it plays the heaviest tile (got %s)" % R.name_of(p2["tile"]))
	var none := table([[6, 6], [6, 0]], [], [[1, 1], [2, 4]], "block", 1)
	expect(AI.choose(none, 1).is_empty(), "no legal play gives an empty choice")
	var h := AI.hint(st, 1)
	expect(h["kind"] == "play" and h["why"].length() > 12 and "4-4" in h["why"], "the hint names the tile and why: %s" % h["why"])
	var hd := AI.hint(table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1]]), 0)
	expect(hd["kind"] == "draw" and "boneyard" in hd["why"], "with no match the hint says to draw")
	var hp := AI.hint(table([[6, 6], [6, 0]], [[1, 2], [3, 3]], [[1, 1]], "block"), 0)
	expect(hp["kind"] == "pass" and "Pass" in hp["why"], "in block mode the hint says to pass")
	var lead := AI.hint(R.deal(1), 0)
	expect(lead["kind"] == "play" and lead["why"].begins_with("Lead with"), "the opening hint says to lead: %s" % lead["why"])
	# Equal scores keep the end that leaves a number it holds more of.
	var ends := table([[2, 5], [5, 4]], [], [[4, 2], [2, 2]], "draw", 1)
	expect(AI.choose(ends, 1)["tile"] != -1, "the computer picks something with two ends")


## One computer-vs-computer round. Returns the final state, checking invariants every step.
func play_out(number: int, mode: String) -> Dictionary:
	var st := R.deal(number, mode)
	var steps := 0
	while st["phase"] == "play" and steps < 400:
		steps += 1
		var who: int = st["turn"]
		while R.can_draw(st, who):
			st = R.draw(st, who)
		var p := AI.choose(st, who)
		if p.is_empty():
			if not R.can_pass(st, who):
				push_error("stuck at step %d" % steps)
				break
			st = R.pass_turn(st, who)
		else:
			st = R.play(st, who, p["tile"], p["end"])
		if all_tiles(st) != range(28):
			push_error("tiles lost at step %d" % steps)
			break
	return st


func _whole_rounds() -> void:
	var outs := {"domino": 0, "block": 0, "tie": 0}
	var bad := 0
	for mode in R.MODES:
		for n in range(1, 121):
			var st := play_out(n, mode)
			if st["phase"] != "over" or not R.valid(st):
				bad += 1
				continue
			var kind: String = st["result"]["kind"]
			outs[kind] = outs.get(kind, 0) + 1
			var res: Dictionary = st["result"]
			var p: Array = [R.hand_pips(st["hands"][0]), R.hand_pips(st["hands"][1])]
			if kind == "domino":
				var w: int = res["winner"]
				if (st["hands"][w] as Array).size() != 0 or res["points"] != p[1 - w]:
					bad += 1
			elif kind == "block":
				var w2: int = res["winner"]
				if p[w2] >= p[1 - w2] or res["points"] != p[1 - w2] - p[w2]:
					bad += 1
			if mode == "draw" and kind == "block" and not (st["boneyard"] as Array).is_empty():
				bad += 1
	expect(bad == 0, "240 computer-vs-computer rounds all end legally with the right score (%d bad)" % bad)
	expect(outs["domino"] > 100, "most rounds end with someone going out (%s)" % outs)
	print("rounds: %s" % outs)
