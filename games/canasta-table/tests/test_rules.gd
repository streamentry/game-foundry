extends SceneTree
## Pure Canasta rules: the deal, melds, wild cards, canastas, the opening minimum, the
## pile (blocked, frozen, extending), going out, scoring, stock-out, save validation,
## and whole computer-vs-computer games with every card accounted for on every move.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Picks unused ids for codes like "9H", "10S", "AC", "2D", "JK" (joker).
func pick(codes: String, used: Dictionary) -> Array:
	var out: Array = []
	for code in codes.split(" ", false):
		for deck in 2:
			var c: int
			if code == "JK":
				c = R.JOKER0 + deck * 2
				if used.has(c):
					c += 1
			else:
				c = deck * 52 + R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1))
			if not used.has(c):
				used[c] = true
				out.append(c)
				break
	return out


func meld_of(codes: String, used: Dictionary) -> Dictionary:
	var cards := pick(codes, used)
	var r := 0
	for c in cards:
		if not R.is_wild(c):
			r = R.rank(c)
			break
	return {"rank": r, "cards": cards}


## A play-phase state for seat 0 (or draw phase when `phase` says so). The other cards
## go to the stock so all 108 exist exactly once.
func table(h0: String, m0: Array, h1: String, m1: Array, pile: String, opts: Dictionary = {}) -> Dictionary:
	var used := {}
	var melds0: Array = []
	for m in m0:
		melds0.append(meld_of(m, used))
	var melds1: Array = []
	for m in m1:
		melds1.append(meld_of(m, used))
	var hand0 := pick(h0, used)
	var hand1 := pick(h1, used)
	var disc := pick(pile, used)
	var reds0 := pick(opts.get("reds0", ""), used)
	var reds1 := pick(opts.get("reds1", ""), used)
	var rest: Array = []
	for c in R.CARDS:
		if not used.has(c):
			rest.append(c)
	return {"hands": [hand0, hand1], "reds": [reds0, reds1], "melds": [melds0, melds1],
		"stock": rest, "discard": disc, "turn": 0, "phase": opts.get("phase", "play"), "taken": 0,
		"laid": opts.get("laid", 0), "open_need": opts.get("need", 0), "mins": [50, 50], "result": {}, "number": 1}


func _initialize() -> void:
	_cards()
	_deal()
	_melds()
	_opening()
	_pile()
	_flow()
	_scoring()
	_validation()
	_ai()
	_full_games()
	print("test_rules: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _cards() -> void:
	expect(R.CARDS == 108 and R.is_joker(104) and R.is_joker(107) and not R.is_joker(103), "two decks and four jokers")
	expect(R.is_wild(R.JOKER0) and R.is_wild(1) and R.is_wild(1 + 52) and not R.is_wild(0), "twos and jokers are wild")
	var used := {}
	var c := pick("3H 3D 3C 3S 2C 10S AC KD 4C 7S 8D JK", used)
	expect(R.is_red3(c[0]) and R.is_red3(c[1]) and R.is_black3(c[2]) and R.is_black3(c[3]), "3H 3D are red, 3C 3S are black")
	expect(R.points(c[4]) == 20 and R.points(c[5]) == 10 and R.points(c[6]) == 20 and R.points(c[7]) == 10, "2 and ace 20, 10 and king 10")
	expect(R.points(c[8]) == 5 and R.points(c[9]) == 5 and R.points(c[10]) == 10 and R.points(c[11]) == 50 and R.points(c[2]) == 5, "4 and 7 five, 8 ten, joker 50, black 3 five")
	expect(R.meldable(0) and R.meldable(3) and R.meldable(12) and not R.meldable(1) and not R.meldable(2), "ace and 4 to king can be melded; 2s and 3s cannot")
	expect(R.opening_min(-5) == 15 and R.opening_min(0) == 50 and R.opening_min(1499) == 50 and R.opening_min(1500) == 90 and R.opening_min(3000) == 120, "opening minimums by score")


func _deal() -> void:
	var st := R.deal(1)
	expect((st["hands"][0] as Array).size() == 15 and (st["hands"][1] as Array).size() == 15, "each player holds 15 cards")
	expect(R.valid(st), "a fresh deal is valid: 108 distinct cards")
	expect((st["discard"] as Array).size() == 1, "one upcard starts the pile")
	var up: int = st["discard"][0]
	expect(not R.is_wild(up) and R.rank(up) != 2, "the upcard is a natural 4 to ace")
	expect(R.deal(7) == R.deal(7) and R.deal(7)["hands"] != R.deal(8)["hands"], "a hand number is repeatable and numbers differ")
	expect(R.deal(1)["turn"] == 0 and R.deal(2)["turn"] == 1, "the first turn alternates")
	for n in range(1, 40):
		var d := R.deal(n)
		var any_red := false
		for who in 2:
			for c in d["hands"][who]:
				any_red = any_red or R.is_red3(c)
			expect((d["hands"][who] as Array).size() == 15, "deal %d seat %d has 15 cards" % [n, who])
			for c in d["reds"][who]:
				any_red = any_red or false
				expect(R.is_red3(c), "reds hold only red 3s")
		expect(not any_red, "deal %d leaves no red 3 in a hand" % n)
		expect(R.valid(d), "deal %d is valid" % n)
	expect(R.deal(3, [1600, 0])["open_need"] == 90 and R.deal(3, [1600, 0])["mins"] == [90, 50], "the opening minimum follows the score")


func _melds() -> void:
	var st := table("9C 9D 9H 5S 6S 7S", [], "4C", [], "KD")
	var h: Array = st["hands"][0]
	var nines: Array = h.slice(0, 3)
	var res := R.try_meld(st, 0, nines)
	expect(res["ok"] and (res["state"]["melds"][0] as Array).size() == 1 and (res["state"]["hands"][0] as Array).size() == 3, "three nines make a group")
	expect(res["state"]["laid"] == 30, "the group counts 30 toward the opening")
	expect(not R.try_meld(st, 0, h.slice(0, 2))["ok"], "two cards cannot start a group")
	expect(not R.try_meld(st, 0, [h[0], h[3], h[4]])["ok"], "a group is one rank only")
	var no_draw := table("9C 9D 9H 5S 6S 7S", [], "4C", [], "KD", {"phase": "draw"})
	expect(not R.try_meld(no_draw, 0, (no_draw["hands"][0] as Array).slice(0, 3))["ok"], "melding before drawing is refused")
	# wild cards
	var w := table("9C 9D 2H 5S 6S 7S", [], "4C", [], "KD")
	var wh: Array = w["hands"][0]
	expect(R.try_meld(w, 0, wh.slice(0, 3))["ok"], "two naturals and a wild make a group")
	var w2 := table("9C 2D 2H 5S 6S 7S", [], "4C", [], "KD")
	expect(not R.try_meld(w2, 0, (w2["hands"][0] as Array).slice(0, 3))["ok"], "a new group needs two naturals")
	var w3 := table("2C 2D 2H 5S 6S 7S", [], "4C", [], "KD")
	expect(not R.try_meld(w3, 0, (w3["hands"][0] as Array).slice(0, 3))["ok"], "wild cards alone make no group")
	var w4 := table("9C 9D 9H 9S 2C 2D 2H JK 5S", [], "4C", [], "KD")
	var w4h: Array = w4["hands"][0]
	expect(R.try_meld(w4, 0, w4h.slice(0, 7))["ok"], "four naturals and three wild cards: a group of seven")
	expect(not R.try_meld(w4, 0, w4h.slice(0, 8))["ok"], "no more than three wild cards in a group")
	var threes := table("3C 3S 3C 5S 6S 7S", [], "4C", [], "KD")
	expect(not R.try_meld(threes, 0, (threes["hands"][0] as Array).slice(0, 3))["ok"], "black 3s cannot be melded")
	# extending a group and a wild alone
	var ext := table("9S 9C 2C 5S 6S 7S", ["9D 9H 9D"], "4C", [], "KD")
	var eh: Array = ext["hands"][0]
	var e1 := R.try_meld(ext, 0, [eh[0]])
	expect(e1["ok"] and (e1["state"]["melds"][0][0]["cards"] as Array).size() == 4, "one natural joins the group of its rank")
	var e2 := R.try_meld(ext, 0, [eh[2]])
	expect(not e2["ok"], "a wild card alone needs a group to join")
	var e3 := R.try_meld(ext, 0, [eh[2]], 8)
	expect(e3["ok"] and R.wild_count(e3["state"]["melds"][0][0]["cards"]) == 1, "a wild card joins the group you name")
	# canasta
	var can := table("9S 9C 5S 6S 7S", ["9D 9H 9D 9H 9C"], "4C", [], "KD")
	var ch: Array = can["hands"][0]
	var c1 := R.try_meld(can, 0, [ch[0], ch[1]])
	expect(c1["ok"] and R.has_canasta(c1["state"], 0) and R.is_natural_canasta(c1["state"]["melds"][0][0]), "seven naturals are a natural canasta")
	var mixed := table("9S 2C 5S 6S 7S", ["9D 9H 9D 9H 9C 9S"], "4C", [], "KD")
	var m1 := R.try_meld(mixed, 0, [mixed["hands"][0][1]], 8)
	expect(m1["ok"] and R.is_canasta(m1["state"]["melds"][0][0]) and not R.is_natural_canasta(m1["state"]["melds"][0][0]), "a wild completes a mixed canasta")
	var done := R.try_meld(m1["state"], 0, [m1["state"]["hands"][0][0]], 8)
	expect(done["ok"] == true, "natural cards can still join a canasta (this card is a 9? %s)" % str(done["ok"]))
	var closed := table("2C 5S 6S 7S", ["9D 9H 9D 9H 9C 9S 9S"], "4C", [], "KD")
	expect(not R.try_meld(closed, 0, [closed["hands"][0][0]], 8)["ok"], "a canasta takes no more wild cards")
	# going out
	var out := table("KS", ["KD KH KC KS KD KH KC"], "4C", [], "AD")
	var o := R.try_meld(out, 0, out["hands"][0])
	expect(o["ok"] and o["state"]["phase"] == "over" and o["state"]["result"]["out"] == 0, "melding the last cards with a canasta goes out")
	var no_can := table("9S 9C 9D 5S", [], "4C", [], "AD")
	expect(not R.try_meld(no_can, 0, (no_can["hands"][0] as Array).slice(0, 3))["ok"], "without a canasta you keep two cards")
	var no_can2 := table("9S 9C 9D 5S 6S", [], "4C", [], "AD")
	expect(R.try_meld(no_can2, 0, (no_can2["hands"][0] as Array).slice(0, 3))["ok"], "leaving two cards is allowed")
	var last := table("5S", ["KD KH KC KS KD KH KC"], "4C", [], "AD")
	var d := R.discard(last, 0, last["hands"][0][0])
	expect(d["phase"] == "over" and d["result"]["out"] == 0, "discarding the last card with a canasta goes out")
	var stuck := table("5S", [], "4C", [], "AD")
	expect(not R.can_discard(stuck, 0, stuck["hands"][0][0]) and R.discard_refusal(stuck, 0, stuck["hands"][0][0]) != "", "the last card cannot go without a canasta")
	# discard passes the turn
	var pass_st := table("5S 6S 9H", [], "4C", [], "AD")
	var p := R.discard(pass_st, 0, pass_st["hands"][0][0])
	expect(p["turn"] == 1 and p["phase"] == "draw" and (p["discard"] as Array).back() == pass_st["hands"][0][0], "a discard ends the turn")


func _opening() -> void:
	var st := table("9C 9D 9H 5S 6S 7S 4D", [], "4C", [], "KD", {"need": 50})
	var h: Array = st["hands"][0]
	var r := R.try_meld(st, 0, h.slice(0, 3))
	expect(r["ok"] and not R.opening_ok(r["state"]), "30 points do not open (50 needed)")
	expect(not R.can_discard(r["state"], 0, r["state"]["hands"][0][0]), "you cannot discard below the opening minimum")
	expect(R.discard_refusal(r["state"], 0, r["state"]["hands"][0][0]).contains("50"), "the refusal names the minimum")
	var untouched := R.discard(st, 0, h[6])
	expect(untouched["phase"] == "draw", "a turn with no melds may discard freely")
	var big := table("KC KD KH QS QC QD 5S 6S", [], "4C", [], "AD", {"need": 50})
	var b1 := R.try_meld(big, 0, (big["hands"][0] as Array).slice(0, 3))
	expect(b1["ok"] and R.opening_ok(b1["state"]) == false, "30 is still short")
	var b2 := R.try_meld(b1["state"], 0, (b1["state"]["hands"][0] as Array).slice(0, 3))
	expect(b2["ok"] and R.opening_ok(b2["state"]) and R.can_discard(b2["state"], 0, b2["state"]["hands"][0][0]), "two groups reach 60 and open")
	var next := R.discard(b2["state"], 0, b2["state"]["hands"][0][0])
	expect(next["open_need"] == 50 and next["turn"] == 1 and next["phase"] == "draw", "the next seat's minimum is its own")
	var opened := table("9C 9D 5S 6S", ["KD KH KC"], "4C", [], "AD", {"need": 0})
	expect(R.opening_ok(opened), "no minimum once you have melded")


func _pile() -> void:
	# blocked by a black 3 or a wild card
	var b3 := table("9C 9D 5S", [], "4C", [], "3S", {"phase": "draw"})
	expect(not R.can_take(b3, 0) and not R.take_pile(b3, 0)["ok"], "a black 3 on top blocks the pile")
	var bw := table("9C 9D 5S", [], "4C", [], "9H 2C", {"phase": "draw"})
	expect(not R.can_take(bw, 0), "a wild card on top blocks the pile")
	# no melds yet: frozen, needs two natural cards
	var fr := table("9C 9D 5S 6S", [], "4C", [], "5H 9H", {"phase": "draw"})
	expect(R.pile_frozen(fr, 0) and R.can_take(fr, 0), "before you open the pile is frozen but two naturals take it")
	var t := R.take_pile(fr, 0)
	expect(t["ok"] and (t["state"]["melds"][0] as Array).size() == 1 and (t["state"]["hands"][0] as Array).size() == 3, "taking melds the pair with the top card and keeps the rest")
	expect(t["state"]["taken"] == 2 and (t["state"]["discard"] as Array).is_empty() and t["state"]["phase"] == "play", "the pile is emptied and play begins")
	expect(t["state"]["laid"] == 30, "the top card and partners count toward the opening")
	var fr_w := table("9C 2D 5S", [], "4C", [], "5H 9H", {"phase": "draw"})
	expect(not R.can_take(fr_w, 0), "one natural and a wild cannot take a frozen pile")
	# unfrozen: needs a meld of its own, then a natural plus a wild works
	var unf := table("9C 2D 5S 6S", ["KD KH KC"], "4C", [], "9H 9S", {"phase": "draw"})
	expect(not R.pile_frozen(unf, 0) and R.can_take(unf, 0), "an open pile with no wild card is not frozen")
	var t2 := R.take_pile(unf, 0)
	expect(t2["ok"] and (t2["state"]["melds"][0] as Array).size() == 2, "a natural and a wild take an unfrozen pile")
	var ext := table("5S 6S", ["9D 9H 9C"], "4C", [], "8C 9S", {"phase": "draw"})
	expect(R.can_take(ext, 0), "the top card joins your group of its rank")
	var t3 := R.take_pile(ext, 0)
	expect(t3["ok"] and (t3["state"]["melds"][0][0]["cards"] as Array).size() == 4 and (t3["state"]["hands"][0] as Array).size() == 3, "extending: the group grows and the rest of the pile is yours")
	# a wild card in the pile freezes it for everyone
	var wf := table("9C 9D 5S", ["9H 9D 9H"], "4C", [], "9S 2C 9S", {"phase": "draw"})
	expect(R.pile_has_wild(wf) and R.pile_frozen(wf, 0), "a wild card in the pile freezes it")
	var wf_t := R.take_pile(wf, 0)
	expect(wf_t["ok"] and (wf_t["state"]["hands"][0] as Array).size() == 3, "a frozen pile still goes to two natural cards")
	var wf2 := table("9C 2D 5S", ["9S 9H 9H"], "4C", [], "2C 9S", {"phase": "draw"})
	expect(not R.can_take(wf2, 0), "a frozen pile cannot extend your group")
	# explicit partners are checked
	var chk := table("9C 9D 5S 2D", ["KD KH KC"], "4C", [], "9H", {"phase": "draw"})
	var hand: Array = chk["hands"][0]
	expect(not R.take_pile(chk, 0, [hand[2], hand[0]])["ok"], "partners must match the top card")
	expect(R.take_pile(chk, 0, [hand[0], hand[1]])["ok"], "two matching partners take the pile")
	expect(not R.take_pile(chk, 0, [999, hand[0]])["ok"], "partners must be in your hand")
	var chk_f := table("9C 9D 5S 2D", [], "4C", [], "9H", {"phase": "draw"})
	expect(not R.take_pile(chk_f, 0, [chk_f["hands"][0][0], chk_f["hands"][0][3]])["ok"], "a frozen pile refuses a wild partner")
	expect(not R.can_take(table("9C 9D", [], "4C", [], "9H", {"phase": "play"}), 0), "you cannot take the pile after drawing")


func _flow() -> void:
	var st := R.deal(1)
	var d := R.draw_stock(st, 0)
	expect((d["hands"][0] as Array).size() >= 16 and d["phase"] == "play" and (d["stock"] as Array).size() < (st["stock"] as Array).size(), "drawing gives a card and starts the play phase")
	expect(R.draw_stock(d, 0) == d, "you cannot draw twice")
	expect(R.draw_stock(st, 1) == st, "you cannot draw out of turn")
	# a red 3 on top of the stock is set aside and replaced
	var rs := table("9C 5S", [], "4C", [], "AD", {"phase": "draw"})
	var used := {}
	for side in [rs["hands"][0], rs["hands"][1], rs["discard"]]:
		for c in side:
			used[c] = true
	var red: int = pick("3H", used)[0]
	var tail: int = pick("QS", used)[0]
	(rs["stock"] as Array).erase(red)
	(rs["stock"] as Array).erase(tail)
	(rs["stock"] as Array).append(tail)
	(rs["stock"] as Array).append(red)
	var rd := R.draw_stock(rs, 0)
	expect((rd["reds"][0] as Array).has(red) and (rd["hands"][0] as Array).has(tail) and (rd["hands"][0] as Array).size() == 3, "a red 3 is set aside and a replacement drawn")
	expect(R.valid(rd), "the table stays valid after the red 3")
	# an empty stock and an unusable pile ends the hand
	var empty := table("9C 5S 6S", [], "4C 5C 6C", [], "KD")
	var seen := {}
	for side in [empty["hands"][0], empty["hands"][1], empty["discard"]]:
		for c in side:
			seen[c] = true
	var shortfall: Array = []
	for c in R.CARDS:
		if not seen.has(c):
			shortfall.append(c)
	empty["stock"] = []
	(empty["hands"][0] as Array).append_array(shortfall)
	var after := R.discard(empty, 0, R.JOKER0)
	expect(after["phase"] == "over" and after["result"]["kind"] == "stock", "no stock and no way to take the pile ends the hand")
	expect(R.valid(after), "a finished hand is still a valid table")
	# The hand goes on without a stock only for a seat that has opened and can take the pile.
	var nine: int = pick("9S", {})[0]
	var open_seat := _no_stock(table("9S 5S 6S", [], "9D 9H 5C", ["KD KH KC"], "AS"))
	var goes_on := R.discard(open_seat, 0, nine)
	expect(goes_on["phase"] == "draw" and goes_on["turn"] == 1 and R.can_take(goes_on, 1), "an opened seat that can take the pile plays on with no stock")
	var unopened := _no_stock(table("9S 5S 6S", [], "9D 9H 5C", [], "AS"))
	var ended := R.discard(unopened, 0, nine)
	expect(ended["phase"] == "over" and ended["result"]["kind"] == "stock", "an unopened seat cannot play on with no stock")


## Moves the whole stock into seat 0's hand so the hand has no stock left.
func _no_stock(st: Dictionary) -> Dictionary:
	(st["hands"][0] as Array).append_array(st["stock"])
	st["stock"] = []
	return st


func _scoring() -> void:
	var st := table("5S", ["KD KH KC KS KD KH KC", "9C 9D 9H 2D"], "4C 4D 8C", ["QC QD QH 2S"], "AD", {"reds0": "3H 3D", "reds1": "3H"})
	var out := R.finish(st, 0, "out")
	var a: Dictionary = out["result"]["sides"][0]
	expect(a["melds"] == 70 + 30 + 20, "meld card values add up")
	expect(a["canastas"] == 500, "a natural canasta is worth 500")
	expect(a["reds"] == 200 and a["out"] == 100 and a["hand"] == -5, "red 3s 100 each, going out 100, the card left counts against you")
	var b: Dictionary = out["result"]["sides"][1]
	expect(b["canastas"] == 0 and b["reds"] == 100 and b["out"] == 0 and b["hand"] == -(5 + 5 + 10), "the other seat: red 3 bonus, no out, cards left count")
	var mixed := table("5S", ["KD KH KC KS KD KH 2D"], "4C", [], "AD")
	expect(R.score_side(mixed, 0, false)["canastas"] == 300, "a mixed canasta is worth 300")
	var all_red := table("5S", ["KD KH KC"], "4C", [], "AD", {"reds0": "3H 3D 3H 3D"})
	expect(R.red_bonus(all_red, 0) == 800, "all four red 3s are worth 800")
	var no_melds := table("5S", [], "4C", [], "AD", {"reds0": "3H 3D"})
	expect(R.red_bonus(no_melds, 0) == -200, "red 3s count against a seat with no melds")
	var stock_end := R.finish(st, -1, "stock")
	expect(stock_end["result"]["kind"] == "stock" and stock_end["result"]["sides"][0]["out"] == 0, "no going-out bonus when the stock runs out")
	expect(stock_end["result"]["winner"] == 0 and (stock_end["result"]["points"] as Array).size() == 2, "the higher total wins the hand")
	expect(R.add_score([100, 200], out["result"]) == [100 + out["result"]["points"][0], 200 + out["result"]["points"][1]], "scores accumulate")
	expect(R.match_winner([5000, 4000]) == 0 and R.match_winner([4999, 5200]) == 1 and R.match_winner([4999, 4999]) == -1 and R.match_winner([5000, 5000]) == -1, "first past 5000 wins; ties play on")


func _validation() -> void:
	var st := R.deal(5)
	expect(R.valid(st) and R.valid(R.normalised(JSON.parse_string(JSON.stringify(st)))), "a state survives a JSON round trip")
	expect(not R.valid(null) and not R.valid({}) and not R.valid({"hands": []}), "junk is invalid")
	var dup := R.copy(st)
	(dup["hands"][0] as Array)[0] = (dup["hands"][1] as Array)[0]
	expect(not R.valid(dup), "a duplicated card is invalid")
	var short := R.copy(st)
	(short["stock"] as Array).pop_back()
	expect(not R.valid(short), "a missing card is invalid")
	var bad := R.copy(st)
	bad["phase"] = "dance"
	expect(not R.valid(bad), "an unknown phase is invalid")
	var m := R.copy(st)
	(m["stock"] as Array).append(500)
	expect(not R.valid(m), "a card out of range is invalid")
	expect(R.key(st) == R.key(R.copy(st)) and R.copy(st) == st, "copy is a faithful deep copy")


func _ai() -> void:
	# The computer melds what it can, keeps legal, and takes a good pile.
	var st := table("9C 9D 9H 5S 6S 7S 4D 8C", ["KD KH KC"], "4C", [], "KS", {"phase": "play"})
	var plan := AI.plan_melds(st, 0)
	expect(not plan.is_empty() and AI.apply_plan(st, 0, plan)["ok"], "the plan melds the nines and is legal")
	var open := table("9C 9D 5S 6S 7S 4D 8C", [], "4C", [], "KS", {"phase": "play", "need": 50})
	expect(AI.plan_melds(open, 0).is_empty(), "it does not meld when it cannot reach the opening")
	var want := table("9C 9D 5S 6S", ["KD KH KC"], "4C", [], "9S 9H", {"phase": "draw"})
	expect(AI.choose_draw(want, 1 - 1)["from"] == "pile", "it takes a pile that makes a group")
	var skip := table("9C 5S 6S", ["KD KH KC"], "4C", [], "7S 7H", {"phase": "draw"})
	expect(AI.choose_draw(skip, 0)["from"] == "stock", "it draws when it cannot take the pile")
	var disc := table("3S 9C 5S 6S 2C", [], "4C", [], "KS", {"phase": "play"})
	expect(R.is_black3(AI.choose_discard(disc, 0)), "a black 3 is the card it throws first")
	var wilds := table("2C JK 9S", [], "4C", [], "KS", {"phase": "play"})
	expect(not R.is_wild(AI.choose_discard(wilds, 0)), "it keeps wild cards")
	var h := AI.hint_draw(want, 0)
	expect(h["from"] == "pile" and (h["why"] as String).length() > 12 and (h["cards"] as Array).size() == 2, "the draw hint names the pile, the partners and why")
	var hp := AI.hint_play(st, 0)
	expect(hp["kind"] == "meld" and (hp["why"] as String).length() > 12, "the play hint shows a meld and why")
	var hd := AI.hint_play(disc, 0)
	expect(hd["kind"] == "discard" and (hd["cards"] as Array).size() == 1 and (hd["why"] as String).contains("blocks the pile"), "with nothing to meld the hint discards, and says why")


## Computer against computer (both seats use the planner): every move keeps all 108 cards.
func _full_games() -> void:
	var finished := 0
	var longest := 0
	var outs := 0
	for seed_no in range(1, 13):
		var s := R.deal(seed_no)
		var steps := 0
		var ok := true
		while s["phase"] != "over" and steps < 600:
			steps += 1
			var who: int = s["turn"]
			var choice := AI.choose_draw(s, who)
			var took := false
			if choice["from"] == "pile":
				var t := R.take_pile(s, who)
				if t["ok"]:
					s = t["state"]
					took = true
			if not took:
				s = R.draw_stock(s, who)
			var plan := AI.plan_melds(s, who)
			var res := AI.apply_plan(s, who, plan)
			if res["ok"]:
				s = res["state"]
			if s["phase"] == "over":
				break
			var card := AI.choose_discard(s, who)
			if card < 0:
				ok = false
				break
			s = R.discard(s, who, card)
			if not R.valid(s):
				ok = false
				break
		expect(ok and s["phase"] == "over" and R.valid(s), "game %d ends cleanly after %d turns" % [seed_no, steps])
		if s["phase"] == "over":
			finished += 1
			if s["result"]["kind"] == "out":
				outs += 1
		longest = maxi(longest, steps)
	expect(finished == 12, "every computer game finishes (longest %d turns, %d went out)" % [longest, outs])
