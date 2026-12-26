extends SceneTree
## Pure Crazy Eights rules: deals for 2 to 4 players, matching, wild 8s and the suit
## choice, drawing and passing, the stock reshuffle, going out, blocked tables, scoring,
## match winners, save validation, the computer's choices and whole computer-vs-computer hands.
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
	return R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1))


func cards(codes: String) -> Array:
	var out: Array = []
	for code in codes.split(" ", false):
		out.append(c(code))
	return out


## A play-phase state: your hand, one string per other player, the pile's top card (and
## optionally a suit in force). Everything else is the stock, in id order.
func table(mine: String, others: Array, top: String, suit_code: String = "") -> Dictionary:
	var hands: Array = [cards(mine)]
	for o in others:
		hands.append(cards(o))
	var used := {}
	for h in hands:
		for x in h:
			used[x] = true
	used[c(top)] = true
	var rest: Array = []
	for x in 52:
		if not used.has(x):
			rest.append(x)
	return {"players": hands.size(), "hands": hands, "stock": rest, "discard": [c(top)], "turn": 0, "phase": "play",
		"suit": R.SUITS.find(suit_code) if suit_code != "" else R.suit(c(top)), "drew": 0, "passes": 0,
		"draw_one": false, "reshuffles": 0, "result": {}, "number": 1}


func _initialize() -> void:
	_cards()
	_deal()
	_matching()
	_eights()
	_drawing()
	_reshuffle()
	_going_out()
	_blocked()
	_match()
	_validation()
	_ai()
	_simulation()
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _cards() -> void:
	expect(R.points(c("8H")) == 50 and R.points(c("8C")) == 50, "an 8 counts 50")
	expect(R.points(c("KS")) == 10 and R.points(c("QD")) == 10 and R.points(c("JC")) == 10 and R.points(c("10H")) == 10, "10, J, Q and K count 10")
	expect(R.points(c("AS")) == 1, "an ace counts 1")
	expect(R.points(c("2S")) == 2 and R.points(c("7D")) == 7 and R.points(c("9C")) == 9, "other cards count their number")
	expect(R.hand_points(cards("8S AH 9C")) == 60, "a hand adds up")
	expect(R.name_of(c("QH")) == "queen of hearts" and R.name_of(c("AS")) == "ace of spades" and R.name_of(c("10D")) == "10 of diamonds", "card names")
	expect(R.is_eight(c("8D")) and not R.is_eight(c("9D")), "eights are recognised")


func _deal() -> void:
	for n in [2, 3, 4]:
		for num in [1, 2, 3, 17, 4242]:
			var st := R.deal(num, n)
			expect(R.valid(st), "deal %d for %d players is valid" % [num, n])
			var per := 5 if n == 2 else 7
			var sizes_ok := true
			for h in st["hands"]:
				sizes_ok = sizes_ok and (h as Array).size() == per
			expect(sizes_ok and (st["hands"] as Array).size() == n, "%d players get %d cards each" % [n, per])
			expect((st["stock"] as Array).size() == 52 - n * per - 1 and (st["discard"] as Array).size() == 1, "stock and pile counts for %d players" % n)
			expect(not R.is_eight(R.top(st)) and st["suit"] == R.suit(R.top(st)), "the starter is not an 8 and sets the suit")
			expect(st["turn"] == (num - 1) % n and st["phase"] == "play", "the lead moves round the table")
			expect(R.key(R.deal(num, n)) == R.key(st), "the same number gives the same deal")
	expect(R.key(R.deal(5, 2)) != R.key(R.deal(6, 2)), "different numbers deal differently")
	expect(R.deal(1, 9)["players"] == 4 and R.deal(1, 0)["players"] == 2, "player counts are clamped")
	expect(R.deal(3, 2, true)["draw_one"] == true, "the draw-one house rule is carried in the state")


func _matching() -> void:
	var st := table("9H 4S 7C KD", ["2C 3C"], "5H")
	expect(R.legal_plays(st, 0) == [c("9H")], "only the card matching the suit is playable")
	st = table("9H 5S 7C KD", ["2C 3C"], "5H")
	expect(R.can_play(st, 0, c("5S")) and R.can_play(st, 0, c("9H")) and not R.can_play(st, 0, c("7C")), "match the suit or the rank")
	expect(R.legal_plays(st, 1).is_empty(), "it is not the other player's turn")
	var played := R.play(st, 0, c("5S"))
	expect(played["suit"] == R.suit(c("5S")) and R.top(played) == c("5S") and played["turn"] == 1 and not c("5S") in played["hands"][0], "playing a card sets the suit and passes the turn")
	expect(R.key(R.play(st, 0, c("7C"))) == R.key(st), "an illegal play changes nothing")
	expect(R.key(st) == R.key(table("9H 5S 7C KD", ["2C 3C"], "5H")), "functions do not mutate their input")


func _eights() -> void:
	var st := table("8S 4D 9C", ["2C 3C"], "KH")
	expect(R.can_play(st, 0, c("8S")), "an 8 can be played on anything")
	var p := R.play(st, 0, c("8S"))
	expect(p["phase"] == "suit" and p["turn"] == 0 and R.top(p) == c("8S"), "after an 8 you must name a suit")
	expect(R.legal_plays(p, 0).is_empty() and not R.can_draw(p, 0) and not R.can_pass(p, 0), "nothing else is allowed while naming a suit")
	var bad := R.choose_suit(p, 0, 9)
	expect(R.key(bad) == R.key(p), "a bad suit is ignored")
	expect(R.key(R.choose_suit(p, 1, 2)) == R.key(p), "only the player who played the 8 names the suit")
	var named := R.choose_suit(p, 0, R.SUITS.find("D"))
	expect(named["suit"] == R.SUITS.find("D") and named["turn"] == 1 and named["phase"] == "play", "naming the suit passes the turn")
	expect(R.legal_plays(named, 1).is_empty(), "the next player must follow the named suit")
	var next := table("KD 2S 8C", ["AD 3C", "6H 6S"], "8S", "H")
	next["players"] = 3
	expect(R.can_play(next, 0, c("8C")) and not R.can_play(next, 0, c("KD")) and not R.can_play(next, 0, c("2S")), "after an 8 only the named suit or another 8 plays")
	var heart := table("KH 2S", ["AD 3C"], "8S", "H")
	expect(R.can_play(heart, 0, c("KH")), "the named suit matches")
	var rank_match := table("8H 2S", ["AD 3C"], "8S", "H")
	expect(R.can_play(rank_match, 0, c("8H")), "an 8 matches an 8")


func _drawing() -> void:
	var st := table("4S 9C KD", ["2C 3C"], "5H")
	expect(R.legal_plays(st, 0).is_empty() and R.can_draw(st, 0) and not R.can_pass(st, 0), "with no match you draw")
	var d := R.draw(st, 0)
	expect((d["hands"][0] as Array).size() == 4 and (d["stock"] as Array).size() == (st["stock"] as Array).size() - 1 and d["drew"] == 1, "drawing takes one card from the stock")
	expect(d["turn"] == 0 and R.valid(d), "you keep the turn after drawing")
	expect(R.key(R.draw(table("5S 9C", ["2C"], "5H"), 0)) == R.key(table("5S 9C", ["2C"], "5H")), "you cannot draw when you can play")
	# Draw until a match: keep drawing while nothing plays.
	var cur := st
	var n := 0
	while R.can_draw(cur, 0):
		cur = R.draw(cur, 0)
		n += 1
	expect(not R.legal_plays(cur, 0).is_empty() and n >= 1, "drawing continues until a card can be played (%d draws)" % n)
	# Draw one, then pass.
	var one := table("4S 9C KD", ["2C 3C"], "5H")
	one["draw_one"] = true
	var d1 := R.draw(one, 0)
	if R.legal_plays(d1, 0).is_empty():
		expect(not R.can_draw(d1, 0) and R.can_pass(d1, 0), "in draw-one mode you pass after one draw that does not help")
		var passed := R.pass_turn(d1, 0)
		expect(passed["turn"] == 1 and passed["drew"] == 0 and passed["passes"] == 0, "passing moves on, and a pass after a draw does not count towards a blocked table")
	else:
		expect(R.can_play(d1, 0, R.legal_plays(d1, 0)[0]), "a helpful card can be played after the draw")
	var one2 := table("4S 9C KD", ["2C 3C"], "5H")
	one2["draw_one"] = true
	one2["hands"][0] = cards("4S 9C KD")
	one2["stock"] = cards("2H")  # a heart: matches 5H
	expect(R.can_play(R.draw(one2, 0), 0, c("2H")), "the drawn matching card can be played")
	one2["stock"] = cards("2D 3D")
	var d2 := R.draw(one2, 0)
	expect(not R.can_draw(d2, 0) and R.can_pass(d2, 0), "draw-one: no second draw, pass instead")
	expect(R.key(R.pass_turn(st, 0)) == R.key(st), "you cannot pass while you can still draw")
	# Empty stock and a one-card pile: pass.
	var dry := table("4S 9C", ["2C 3C"], "5H")
	dry["stock"] = []
	dry["discard"] = [c("5H")]
	dry["hands"][1] = cards("2C 3C")
	var spare: Array = []
	for x in 52:
		if not (x in dry["hands"][0] or x in dry["hands"][1] or x == c("5H")):
			spare.append(x)
	dry["hands"].append(spare)
	dry["players"] = 3
	expect(not R.can_draw(dry, 0) and R.can_pass(dry, 0), "an empty stock with nothing to reshuffle means pass")
	expect(R.pass_turn(dry, 0)["passes"] == 1, "a pass with nothing to draw counts towards a blocked table")


func _reshuffle() -> void:
	var st := table("4S 9C", ["2C 3C"], "5H")
	var pile: Array = cards("AD 2D 3D 6D 7D 5H")
	var rest: Array = []
	for x in 52:
		if not (x in st["hands"][0] or x in st["hands"][1] or x in pile):
			rest.append(x)
	st["discard"] = pile
	st["hands"][1] = (st["hands"][1] as Array) + rest
	st["stock"] = []
	st["suit"] = R.SUITS.find("H")
	expect(R.valid(st), "the reshuffle fixture is a valid table")
	expect(R.can_draw(st, 0), "an empty stock with a deeper pile can be refilled")
	var a := R.draw(st, 0)
	expect((a["discard"] as Array) == [c("5H")] and a["reshuffles"] == 1, "the pile keeps only its top card")
	expect((a["stock"] as Array).size() == 4 and (a["hands"][0] as Array).size() == 3, "the other pile cards become the stock and one is drawn")
	expect(R.valid(a), "the table is still a valid 52-card layout after the reshuffle")
	expect(R.key(R.draw(st, 0)) == R.key(a), "the reshuffle is the same every time")


func _going_out() -> void:
	var st := table("7H", ["KS 9C 2D", "8D"], "9H")
	var done := R.play(st, 0, c("7H"))
	expect(done["phase"] == "over" and done["result"]["winner"] == 0 and done["result"]["kind"] == "out", "playing your last card ends the hand")
	expect(done["result"]["points"] == [0, 21, 50] and done["result"]["added"] == [0, 21, 50], "the others add up their hands, the winner adds nothing")
	var eight := table("8S", ["KS 9C 2D"], "9H")
	var e := R.play(eight, 0, c("8S"))
	expect(e["phase"] == "over" and e["result"]["winner"] == 0, "going out on an 8 needs no suit")
	expect(R.add_score([5, 70, 12], done["result"]) == [5, 91, 62], "the points are added to each player's score")
	expect(R.legal_plays(done, 1).is_empty() and not R.can_draw(done, 0), "nothing is allowed after the hand ends")


func _blocked() -> void:
	# A minimal table (not a full deck): nobody holds a heart, a 5 or an 8, the stock is empty.
	var st := {"players": 3, "hands": [cards("KS 9C"), cards("2D 3D"), cards("AS")], "stock": [], "discard": [c("5H")],
		"turn": 0, "phase": "play", "suit": R.SUITS.find("H"), "drew": 0, "passes": 0, "draw_one": false,
		"reshuffles": 0, "result": {}, "number": 1}
	expect(R.can_pass(st, 0) and not R.can_draw(st, 0), "stuck with an empty stock means pass")
	var q := R.pass_turn(st, 0)
	expect(q["turn"] == 1 and q["passes"] == 1 and q["phase"] == "play", "a pass moves the turn on")
	q = R.pass_turn(q, 1)
	expect(q["phase"] == "play" and q["passes"] == 2, "two passes do not end a three-player table")
	q = R.pass_turn(q, 2)
	expect(q["phase"] == "over" and q["result"]["kind"] == "blocked", "everyone passing blocks the table")
	expect(q["result"]["winner"] == 2 and q["result"]["added"] == [19, 5, 0], "the lowest hand wins a blocked table")
	# A play resets the pass count.
	var r := R.pass_turn(st, 0)
	r["hands"][1] = cards("2D 5S")
	r["suit"] = R.SUITS.find("H")
	var played := R.play(r, 1, c("5S"))
	expect(played["passes"] == 0 and played["turn"] == 2, "a play clears the passes")
	# Tied points: the smaller hand wins; then the lower seat.
	var tie := {"players": 2, "hands": [cards("KS"), cards("5C 5D")], "stock": [], "discard": [c("5H")],
		"turn": 0, "phase": "play", "suit": R.SUITS.find("S") + 0, "drew": 0, "passes": 1, "draw_one": false,
		"reshuffles": 0, "result": {}, "number": 1}
	tie["hands"][0] = cards("QS")
	tie["suit"] = R.SUITS.find("D")
	tie["hands"][1] = cards("AC 9S")
	tie["discard"] = [c("4H")]
	expect(R.can_pass(tie, 0), "the tie fixture is stuck")
	var fin := R.pass_turn(tie, 0)
	expect(fin["phase"] == "over" and fin["result"]["winner"] == 0 and fin["result"]["points"] == [10, 10], "equal points: the player with fewer cards wins a blocked table")


func _match() -> void:
	expect(R.match_winner([20, 40]) == -1, "nobody at 100 means play on")
	expect(R.match_winner([20, 100]) == 0, "at 100 the lowest total wins")
	expect(R.match_winner([120, 100]) == 1, "the lowest total wins even if it is also high")
	expect(R.match_winner([100, 100, 90]) == 2, "the lowest of three wins")
	expect(R.match_winner([100, 100], false, 1) == 1, "a tie goes to the hand's winner")
	expect(R.match_winner([100, 100], false, -1) == 0, "otherwise to the lowest seat")
	expect(R.match_winner([5, 30], true, 0) == 0 and R.match_winner([5, 30], true, -1) == -1, "one hand only: whoever went out")


func _validation() -> void:
	var st := R.deal(3, 3)
	expect(R.valid(st), "a dealt table is valid")
	var round_trip: Variant = JSON.parse_string(JSON.stringify(st))
	expect(R.valid(round_trip), "a table survives JSON")
	expect(R.key(R.normalised(round_trip)) == R.key(st), "normalising a loaded table restores integers")
	expect(R.valid(R.normalised(round_trip)) and R.normalised(round_trip)["draw_one"] == false, "a normalised table is valid")
	var dup := R.copy(st)
	(dup["hands"][0] as Array)[0] = (dup["hands"][1] as Array)[0]
	expect(not R.valid(dup), "a duplicated card is rejected")
	var bad_phase := R.copy(st)
	bad_phase["phase"] = "dance"
	expect(not R.valid(bad_phase), "an unknown phase is rejected")
	var no_eight := R.copy(st)
	no_eight["phase"] = "suit"
	expect(not R.valid(no_eight), "the suit phase needs an 8 on top")
	var turn := R.copy(st)
	turn["turn"] = 7
	expect(not R.valid(turn), "a turn outside the table is rejected")
	var players := R.copy(st)
	players["players"] = 5
	expect(not R.valid(players), "five players are rejected")
	var nan := R.copy(st)
	nan["suit"] = NAN
	expect(not R.valid(nan), "NaN is rejected")
	var short := R.copy(st)
	(short["hands"] as Array).pop_back()
	expect(not R.valid(short), "a missing hand is rejected")
	var over := R.copy(st)
	over["phase"] = "over"
	expect(not R.valid(over), "a finished table needs a result")
	expect(not R.valid("junk") and not R.valid(null) and not R.valid({}), "junk is rejected")
	var low := R.copy(st)
	low["stock"].append(99)
	expect(not R.valid(low), "a card outside 0..51 is rejected")


func _ai() -> void:
	var st := table("8S 9H 4D KC", ["2C 3C"], "5H")
	expect(AI.choose_play(st, 0) == c("9H"), "the computer plays a matching card before an 8")
	var only8 := table("8S 4D KC", ["2C 3C"], "5H")
	expect(AI.choose_play(only8, 0) == c("8S"), "the computer plays its 8 when nothing else matches")
	var last := table("8S", ["2C 3C"], "5H")
	expect(AI.choose_play(last, 0) == c("8S"), "the computer goes out on its last card")
	expect(AI.choose_play(table("4S 9C", ["2C 3C"], "5H"), 0) == -1, "no legal card means no play")
	var dump := table("KH 3H 2S", ["2C 3C"], "5H")
	expect(AI.choose_play(dump, 0) == c("KH"), "the computer dumps the high card first")
	expect(AI.best_suit(cards("2S 3S 9H"), 0) == R.SUITS.find("S"), "the suit held most is named")
	expect(AI.best_suit(cards("2S 9H"), 0) == R.SUITS.find("H"), "a tie goes to the higher points")
	expect(AI.best_suit([], 2) == 2, "an empty hand keeps the suit")
	var h := AI.hint(table("8S 9H 4D KC", ["2C 3C"], "5H"), 0)
	expect(h["kind"] == "card" and h["card"] == c("9H") and h["why"].length() > 12, "the hint names a card and says why")
	var hs := AI.hint(table("4S 9C", ["2C 3C"], "5H"), 0)
	expect(hs["kind"] == "stock" and hs["why"].contains("hearts") and hs["why"].contains("5"), "the hint says to draw and why")
	var hl := AI.hint(table("9H", ["2C 3C"], "5H"), 0)
	expect(hl["card"] == c("9H") and hl["why"].contains("last card"), "the hint knows the last card")


## Plays whole hands with the computer in every seat: always finishes, always valid.
func _simulation() -> void:
	var finished := 0
	var blocked := 0
	var total := 0
	for n in [2, 3, 4]:
		for num in range(1, 41):
			total += 1
			var st := R.deal(num, n, num % 5 == 0)
			var steps := 0
			while st["phase"] != "over" and steps < 4000:
				steps += 1
				var who: int = st["turn"]
				while R.can_draw(st, who):
					st = R.draw(st, who)
				var card := AI.choose_play(st, who)
				if card >= 0:
					st = R.play(st, who, card)
					if st["phase"] == "suit":
						st = R.choose_suit(st, who, AI.choose_suit(st, who))
				else:
					st = R.pass_turn(st, who)
				if not R.valid(st):
					expect(false, "invalid table after step %d (n=%d, hand %d)" % [steps, n, num])
					break
			if st["phase"] == "over":
				finished += 1
				if st["result"]["kind"] == "blocked":
					blocked += 1
				var res: Dictionary = st["result"]
				expect(int(res["added"][res["winner"]]) == 0, "the winner adds nothing")
				if res["kind"] == "out":
					expect((st["hands"][res["winner"]] as Array).is_empty(), "the winner went out")
	expect(finished == total, "every computer-vs-computer hand finishes (%d of %d, %d blocked)" % [finished, total, blocked])
