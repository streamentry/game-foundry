extends SceneTree
## Pure Gin Rummy rules: deals, melds, deadwood, knock, gin, undercut, layoffs, scoring,
## the wash, save validation and whole computer-vs-computer hands.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## "7H" -> card id; "10S", "AC", "KD".
func c(code: String) -> int:
	var s: String = code.right(1)
	var r: String = code.left(code.length() - 1)
	return R.SUITS.find(s) * 13 + R.RANKS.find(r)


func hand(codes: String) -> Array:
	var out: Array = []
	for code in codes.split(" ", false):
		out.append(c(code))
	return out


## A discard-phase state for player 0 with the given 11 cards; the rest go to the
## computer and the stock in id order so all 52 cards appear once.
func state_with(mine: Array, theirs: Array) -> Dictionary:
	var used := {}
	for x in mine + theirs:
		used[x] = true
	var rest: Array = []
	for x in 52:
		if not used.has(x):
			rest.append(x)
	var top: int = rest.pop_back()
	return {"hands": [mine.duplicate(), theirs.duplicate()], "stock": rest, "discard": [top], "turn": 0,
		"phase": "discard" if mine.size() == 11 else "draw", "taken": -1, "result": {}, "number": 1}


## Swaps `card` (somewhere in the stock or pile) onto the top of the discard pile.
func with_top(st: Dictionary, card: int) -> Dictionary:
	var n := R.copy(st)
	var old: int = (n["discard"] as Array).back()
	var i: int = (n["stock"] as Array).find(card)
	if i >= 0:
		n["stock"][i] = old
		n["discard"][n["discard"].size() - 1] = card
	return n


func _initialize() -> void:
	_deal()
	_melds()
	_knocks()
	_layoffs()
	_flow()
	_validation()
	_ai()
	_full_games()
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _deal() -> void:
	var st := R.deal(1)
	expect((st["hands"][0] as Array).size() == 10 and (st["hands"][1] as Array).size() == 10, "each player gets 10 cards")
	expect((st["stock"] as Array).size() == 31 and (st["discard"] as Array).size() == 1, "31 in the stock and one upcard")
	expect(R.valid(st), "a fresh deal is valid: 52 distinct cards")
	expect(R.deal(7) == R.deal(7), "a hand number is repeatable")
	expect(R.deal(7)["hands"] != R.deal(8)["hands"], "different numbers differ")
	expect(R.deal(1)["turn"] == 0 and R.deal(2)["turn"] == 1, "the first turn alternates")
	expect(R.points(c("AC")) == 1 and R.points(c("10D")) == 10 and R.points(c("KS")) == 10 and R.points(c("QH")) == 10, "ace 1, face cards 10")


func _melds() -> void:
	var gin := hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS")
	var b := R.best(gin)
	expect(b["points"] == 0 and b["dead"].is_empty() and b["melds"].size() == 3, "a run of four, a set and a run: gin")
	expect(R.best(hand("AS 2S 3S 9C 9D KH QH JD 4C 7S"))["melds"].size() == 1, "ace low: A-2-3 of spades is a run")
	expect(R.best(hand("QS KS AS 9C 4D 6H 2D 8C JD 3C"))["melds"].is_empty(), "runs do not wrap: Q-K-A is not a run")
	# 5H 6H 7H run + 7S 7C 7D set beats a four-of-a-kind of sevens.
	var h := hand("5H 6H 7H 7S 7C 7D KC 2D 3S 9D")
	var best := R.best(h)
	expect(best["points"] == 10 + 2 + 3 + 9 and R.deadwood(h) == best["points"] and best["melds"].size() == 2, "run plus set leaves 24 deadwood")
	expect(R.deadwood(hand("7H 7S 7C 7D KC 2D 3S 9D 4D 6D")) == 10 + 2 + 3 + 9 + 4 + 6, "a set of four counts as one group")
	expect(R.deadwood(hand("KH QD 9C 4S 3H 2D AC 8S 6D JC")) == 10 + 10 + 9 + 4 + 3 + 2 + 1 + 8 + 6 + 10, "no groups: every card is deadwood")
	expect(R.deadwood(hand("5H 6H 7H 7S 7C KC 2D 3S 9D 4C")) == 5 + 6 + 10 + 2 + 3 + 9 + 4, "the set 7H 7S 7C beats the run 5H 6H 7H here")
	# Overlap choice: 5H 6H 7H run and 7H 7S 7C set share the 7H; 4S 8H leftover.
	var o := R.best(hand("5H 6H 7H 7S 7C 4S 8H KD 2C 9D"))
	expect(o["melds"].size() == 1 and o["melds"][0]["kind"] == "run" and o["points"] == 7 + 7 + 4 + 10 + 2 + 9, "a card cannot be in two groups: the four-card run wins")
	expect(R.best_discard(hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS KC"))["card"] == c("KC"), "best discard drops the stray king")
	expect(R.best_discard(hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS KC"), c("KC"))["card"] != c("KC"), "the card just taken may not be discarded")
	expect(R.joins_group(hand("5H 6H 9C 9D 2S 3D KH QC 4S 8D"), c("7H")), "7H joins 5H 6H")
	expect(not R.joins_group(hand("5H 6H 9C 9D 2S 3D KH QC 4S 8D"), c("KS")), "KS joins nothing")


func _knocks() -> void:
	# Gin: discard the king, ten cards all in groups.
	var gin := state_with(hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS KC"), hand("2C 4D 6S 8H KD QD 3S 7C 9H JH"))
	expect(R.can_knock(gin, 0, c("KC")), "knock allowed with zero deadwood")
	var g := R.knock(gin, 0, c("KC"))
	expect(g["phase"] == "over" and g["result"]["kind"] == "gin" and g["result"]["winner"] == 0, "gin wins the hand")
	expect(g["result"]["points"] == R.deadwood(hand("2C 4D 6S 8H KD QD 3S 7C 9H JH")) + R.BONUS, "gin scores the opponent's deadwood plus 25")
	expect((g["result"]["laid"] as Array).is_empty(), "no layoffs against gin")
	# Knock with deadwood 6 against a loose hand: the knocker wins the difference.
	var mine := hand("AH 2H 3H 5C 5D 5S 9S 10S JS 6D KC")
	var kn := state_with(mine, hand("KD QD JD 9C 8H 7S 3C 2D 4S AC"))
	expect(R.can_knock(kn, 0, c("KC")), "deadwood 6 may knock")
	expect(not R.can_knock(kn, 0, c("9S")), "dropping a melded card leaves too much deadwood: no knock")
	expect(c("KC") in R.knock_cards(kn, 0) and c("6D") in R.knock_cards(kn, 0) and not c("9S") in R.knock_cards(kn, 0), "the king and the six are knock cards, a melded card is not")
	var k := R.knock(kn, 0, c("KC"))
	expect(k["result"]["kind"] == "knock" and k["result"]["winner"] == 0 and k["result"]["k_dw"] == 6, "a lower deadwood wins")
	expect(k["result"]["points"] == k["result"]["d_dw"] - 6, "knock scores the difference")
	expect((k["hands"][0] as Array).size() == 10 and k["discard"].back() == c("KC"), "the knock card goes on the pile")
	# Undercut: defender gin-like hand beats the knocker's 6.
	var uc := state_with(mine, hand("AC 2C 3C 4C 5H 6H 7H 8S 8D 8H"))
	var u: Dictionary = R.knock(uc, 0, c("KC"))["result"]
	expect(u["kind"] == "undercut" and u["winner"] == 1 and u["points"] == 6 - 0 + R.BONUS, "defender below the knocker undercuts: difference plus 25")
	# Equal deadwood is also an undercut.
	var eq: Dictionary = R.knock(state_with(mine, hand("AC 2C 3C 4C 5H 6H 7H 8H 9H 6S")), 0, c("KC"))["result"]
	expect(eq["d_dw"] == 6 and eq["winner"] == 1 and eq["kind"] == "undercut" and eq["points"] == R.BONUS, "equal deadwood undercuts for the bonus alone")
	# A computer knock works the same way for the other seat.
	var cs := state_with(hand("KD QD JD 9C 8H 7S 3C 2D 4S AC"), hand("AH 2H 3H 5C 5D 5S 9S 10S JS 6D KC"))
	cs["turn"] = 1
	cs["phase"] = "discard"
	expect(R.can_knock(cs, 1, c("KC")) and R.knock(cs, 1, c("KC"))["result"]["winner"] == 1, "the computer can knock too")
	expect(not R.can_knock(state_with(hand("KD QD JD 9C 8H 7S 3C 2D 4S AC"), hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS")), 0, c("KD")), "no knock in the draw phase")


func _layoffs() -> void:
	var melds := [{"cards": hand("9H 9S 9C"), "kind": "set"}, {"cards": hand("4D 5D 6D"), "kind": "run"}]
	var l := R.layoff(melds, hand("8D 7D 2D 3D 9D KC"))
	for code in ["9D", "3D", "2D", "7D", "8D"]:
		expect(c(code) in l["laid"], "%s is laid off (set, or either end of the run, chained)" % code)
	expect(l["dead"] == [c("KC")], "the rest stays deadwood")
	var none := R.layoff([{"cards": hand("7H 7S 7C 7D"), "kind": "set"}], hand("7H"))
	expect((none["laid"] as Array).is_empty(), "a set of four takes nothing")
	var wrap := R.layoff([{"cards": hand("AH 2H 3H"), "kind": "run"}], hand("KH"))
	expect((wrap["laid"] as Array).is_empty(), "no wrap around from ace to king")
	var off := R.layoff([{"cards": hand("5C 5D 5S"), "kind": "set"}], hand("5C"))
	expect((off["laid"] as Array).is_empty(), "a card already in the set is not laid twice")
	# A knock applies layoffs: 4H onto A-2-3 hearts, 5H as the 4th five.
	var kn := state_with(hand("AH 2H 3H 5C 5D 5S 9S 10S JS 6D KC"), hand("4H 5H 8S 8D 8C QC KD 2D 3C 9D"))
	var r: Dictionary = R.knock(kn, 0, c("KC"))["result"]
	expect(c("4H") in r["laid"] and c("5H") in r["laid"], "the knock lays off 4H and 5H")
	expect(r["d_dw"] == 4 + 5 + 10 + 10 + 2 + 3 + 9 - 9 and r["points"] == r["d_dw"] - 6, "scored after layoffs: %d" % r["d_dw"])


func _flow() -> void:
	var st := R.deal(3)
	var who: int = st["turn"]
	expect(R.can_draw(st, who, "stock") and not R.can_draw(st, 1 - who, "stock"), "only the player to move may draw")
	var d := R.draw(st, who, "stock")
	expect((d["hands"][who] as Array).size() == 11 and d["phase"] == "discard" and (d["stock"] as Array).size() == 30, "drawing from the stock gives 11 cards")
	expect((st["hands"][who] as Array).size() == 10, "the earlier state is untouched (immutable)")
	var up: int = st["discard"].back()
	var t := R.draw(st, who, "discard")
	expect(t["taken"] == up and up in t["hands"][who] and (t["discard"] as Array).is_empty(), "taking the upcard")
	expect(not R.can_discard(t, who, up), "you cannot discard the card you just took from the pile")
	expect(R.discard(t, who, up) == t, "an illegal discard changes nothing")
	var other: int = (t["hands"][who] as Array)[0]
	var n := R.discard(t, who, other)
	expect(n["turn"] == 1 - who and n["phase"] == "draw" and n["discard"].back() == other, "a discard passes the turn")
	expect(R.valid(n) and R.valid(d) and R.valid(t), "every state in the flow is valid")
	# The wash: the stock runs down to two and the hand is a draw.
	var w := R.deal(5)
	var wh: int = w["turn"]
	var pile: Array = w["stock"]
	w["discard"] = pile.slice(0, pile.size() - 3) + (w["discard"] as Array)
	w["stock"] = pile.slice(pile.size() - 3)
	expect(R.valid(w), "the shortened stock is still a valid deal")
	w = R.draw(w, wh, "stock")
	var after := R.discard(w, wh, (w["hands"][wh] as Array)[0])
	expect(after["phase"] == "over" and after["result"]["kind"] == "draw" and after["result"]["winner"] == -1, "the hand is a draw when the stock is nearly gone")
	# Scoring a match.
	expect(R.add_score([10, 20], {"winner": 0, "points": 25}) == [35, 20], "points go to the winner")
	expect(R.add_score([10, 20], {"winner": -1, "points": 0}) == [10, 20], "a draw scores nothing")
	expect(R.match_winner([99, 80]) == -1 and R.match_winner([100, 80]) == 0 and R.match_winner([40, 112]) == 1, "first to 100 wins the game")


func _validation() -> void:
	var st := R.deal(9)
	var json: Variant = JSON.parse_string(JSON.stringify(st))
	expect(R.valid(json), "a state survives a JSON round trip")
	var back := R.normalised(json)
	expect(back["hands"] == st["hands"] and back["stock"] == st["stock"] and back["turn"] == st["turn"], "normalised restores ints")
	var dup := R.copy(st)
	dup["hands"][0][0] = dup["hands"][1][0]
	expect(not R.valid(dup), "a duplicated card is rejected")
	var short := R.copy(st)
	short["stock"].pop_back()
	expect(not R.valid(short), "a missing card is rejected")
	expect(not R.valid({"hands": [[1], [2]]}) and not R.valid(null) and not R.valid("x"), "junk is rejected")
	var bad := R.copy(st)
	bad["phase"] = "weird"
	expect(not R.valid(bad), "an unknown phase is rejected")
	var big := R.copy(st)
	big["hands"][0][0] = 99
	expect(not R.valid(big), "an out-of-range card is rejected")


func _ai() -> void:
	var st := state_with(hand("7H 7S KC 2D 4S 9C 10D 3H JS QD"), hand("AC 2C 3C 4D 5H 6H 8S 8D 9H 10H"))
	st["turn"] = 0
	st["phase"] = "draw"
	st = with_top(st, c("7C"))
	expect(AI.draw_choice(st) == "discard", "the computer takes a card that completes a set")
	st = with_top(st, c("AS"))
	expect(AI.draw_choice(st) == "stock", "and leaves a card that fits nothing")
	var d := R.draw(st, 0, "stock")
	var pick := AI.discard_choice(d)
	expect(pick["card"] in d["hands"][0] and R.can_discard(d, 0, pick["card"]), "the computer discards a card it holds")
	var gin := state_with(hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS KC"), hand("2C 4D 6S 8H KD QD 3S 7C 9H JH"))
	expect(AI.discard_choice(gin)["knock"] == true and AI.discard_choice(gin)["card"] == c("KC"), "the computer goes gin when it can")
	var hint := AI.discard_hint(gin, 0)
	expect(hint["card"] == c("KC") and hint["why"].contains("gin"), "the hint names the best discard and why")
	var dh := AI.draw_hint(st, 0)
	expect(dh["from"] == "stock" and str(dh["why"]).length() > 10, "the draw hint explains itself")


## Whole hands, both sides played by the computer: they always end, in a valid state,
## with a result that matches the cards on the table.
func _full_games() -> void:
	var ends := {"gin": 0, "knock": 0, "undercut": 0, "draw": 0}
	var all_ok := true
	var stuck := false
	for n in range(1, 61):
		var st := R.deal(n)
		var guard := 0
		while st["phase"] != "over" and guard < 200:
			guard += 1
			var who: int = st["turn"]
			st = R.draw(st, who, AI.draw_choice(st))
			var pick := AI.discard_choice(st)
			if not R.valid(st):
				all_ok = false
				break
			st = R.knock(st, who, pick["card"]) if pick["knock"] else R.discard(st, who, pick["card"])
			if not R.valid(st):
				all_ok = false
				break
		if st["phase"] != "over":
			stuck = true
			continue
		var kind: String = st["result"]["kind"]
		ends[kind] = int(ends[kind]) + 1
		if kind != "draw":
			var res: Dictionary = st["result"]
			var kh: Array = st["hands"][res["knocker"]]
			if R.deadwood(kh) != res["k_dw"] or (kind == "gin" and res["k_dw"] != 0):
				all_ok = false
	expect(not stuck, "every computer-vs-computer hand ends")
	expect(all_ok, "every state is valid and every result matches the cards")
	expect(int(ends["knock"]) + int(ends["gin"]) + int(ends["undercut"]) + int(ends["draw"]) == 60, "all 60 hands ended: %s" % [ends])
	expect(int(ends["knock"]) + int(ends["gin"]) + int(ends["undercut"]) > 20, "most hands end in a knock or gin, not the wash (%s)" % [ends])
