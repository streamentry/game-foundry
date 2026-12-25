extends SceneTree
## Hand and Foot rules (three decks, 11 + 11 cards): the deal, drawing two, taking the top
## seven, picking up the foot by meld and by discard, the clean and dirty canastas needed to
## go out, scoring, old saves, and full computer-against-computer rounds in which every one
## of the 162 cards stays in exactly one place.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const Board = preload("res://scripts/board.gd")
const ROUNDS := 640
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _card(code: String, deck: int = 0) -> int:
	var base: int = R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1))
	return base + (deck * 52 if deck < 2 else 108)


func _state(hand: Array, foot: Array, melds: Array = [], phase: String = "play") -> Dictionary:
	var st := R.deal(1, [0, 0], "foot", 1)
	var used := {}
	for c in hand + foot:
		used[c] = true
	for m in melds:
		for c in m["cards"]:
			used[c] = true
	var rest: Array = []
	for c in R.deck_size("foot"):
		if not used.has(c) and not R.is_red3(c):
			rest.append(c)
	var reds: Array = []
	for c in R.deck_size("foot"):
		if R.is_red3(c) and not used.has(c):
			reds.append(c)
	st["hands"] = [hand.duplicate(), rest.slice(0, 11)]
	st["feet"] = [foot.duplicate(), rest.slice(11, 22)]
	st["discard"] = [rest[22]]
	st["stock"] = rest.slice(23)
	st["reds"] = [[], reds]
	st["melds"] = [melds, []]
	st["turn"] = 0
	st["phase"] = phase
	st["laid"] = 0
	st["open_need"] = 0 if not melds.is_empty() else 50
	return st


func _initialize() -> void:
	_cards()
	_deal()
	_draw_and_pile()
	_foot()
	_going_out()
	_short_hand()
	_last_red3()
	_fair()
	_classic_selfplay()
	_saves()
	_sorting()
	_selfplay()
	print("foot rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _cards() -> void:
	var kinds := {}
	var jokers := 0
	for c in R.deck_size("foot"):
		if R.is_joker(c):
			jokers += 1
			expect(R.is_wild(c) and R.points(c) == 50 and R.suit(c) == 4, "joker %d" % c)
		else:
			var k := R.short_of(c)
			kinds[k] = int(kinds.get(k, 0)) + 1
	expect(R.deck_size("foot") == 162 and R.deck_size("classic") == 108, "162 and 108 cards")
	expect(jokers == 6 and kinds.size() == 52, "six jokers and 52 kinds")
	expect(kinds.values().all(func(n) -> bool: return n == 3), "three of every card")


func _deal() -> void:
	for n in range(1, 41):
		var st := R.deal(n, [0, 0], "foot", 1)
		expect(R.valid(st), "deal %d valid" % n)
		expect(st["hands"][0].size() == 11 and st["hands"][1].size() == 11, "eleven in hand")
		expect(st["feet"][0].size() == 11 and st["feet"][1].size() == 11, "eleven in the foot")
		var in_hand: Array = st["hands"][0] + st["hands"][1]
		expect(not in_hand.any(func(c) -> bool: return R.is_red3(c)), "red 3s in hand are set aside")
	for i in 4:
		var need: int = [50, 90, 120, 150][i]
		expect(R.deal(1, [9000, -50], "foot", i + 1)["mins"] == [need, need], "round %d opens at %d" % [i + 1, need])
	var classic := R.deal(3)
	expect(classic["hands"][0].size() == 15 and classic["feet"] == [[], []] and classic["mode"] == "classic", "classic deal is unchanged")


func _draw_and_pile() -> void:
	var st := _state([_card("KC"), _card("KD"), _card("4C"), _card("2C")], [_card("5C")], [], "draw")
	var d := R.draw_stock(st, 0)
	expect(d["hands"][0].size() == 6 and d["phase"] == "play", "a turn draws two cards")
	st["stock"] = [st["stock"][0]]
	expect(R.draw_stock(st, 0)["hands"][0].size() == 5, "one card is drawn when only one is left")
	st = _state([_card("KC"), _card("KD"), _card("4C"), _card("2C")], [_card("5C")], [], "draw")
	var pile: Array = []
	for i in 9:
		pile.append(st["stock"].pop_back())
	var top := _card("KH")
	for zone in [st["stock"], st["hands"][1], st["feet"][1], st["discard"], pile]:
		if top in zone:
			zone.erase(top)
	st["discard"] = pile + [top]
	var n_pile: int = st["discard"].size()
	var res := R.take_pile(st, 0)
	expect(res["ok"], "two natural kings take the pile: %s" % res["why"])
	expect(res["state"]["taken"] == 7 and res["state"]["discard"].size() == n_pile - 7, "only the top seven cards are taken")
	expect(res["state"]["melds"][0][0]["cards"].size() == 3 and res["state"]["hands"][0].size() == 2 + 6, "three are melded, six join the hand")
	var one := R.copy(st)
	one["hands"][0].erase(_card("KD"))
	expect(not R.can_take(one, 0), "one natural and a wild card do not take the pile")


func _foot() -> void:
	var five := [_card("5C"), _card("6C"), _card("7C")]
	var st := _state([_card("KC"), _card("KD"), _card("KH"), _card("KS"), _card("AC"), _card("AD"), _card("AH")], five)
	var a := R.try_meld(st, 0, [_card("AC"), _card("AD"), _card("AH")])
	expect(a["ok"], "aces meld")
	var b := R.try_meld(a["state"], 0, [_card("KC"), _card("KD"), _card("KH"), _card("KS")])
	expect(b["ok"] and b["state"]["phase"] == "play", "melding the whole hand does not end the round")
	expect(b["state"]["feet"][0].is_empty() and b["state"]["hands"][0].size() == 3, "the foot is picked up at once")
	st = _state([_card("KC"), _card("KD"), _card("KH"), _card("9C")], five, [{"rank": 3, "cards": [_card("4C"), _card("4D"), _card("4H")]}])
	var c := R.try_meld(st, 0, [_card("KC"), _card("KD"), _card("KH")])
	expect(c["ok"], "one card may be left in the hand")
	var d := R.discard(c["state"], 0, _card("9C"))
	expect(d["turn"] == 1 and d["phase"] == "draw" and d["feet"][0].is_empty() and d["hands"][0].size() == 3, "discarding the last card picks up the foot for the next turn")
	st = _state([_card("4C"), _card("4D"), _card("4H")], five)
	expect(not R.try_meld(st, 0, [_card("4C"), _card("4D"), _card("4H")])["ok"], "the foot waits for the opening minimum")
	st = _state([_card("KC"), _card("KD"), _card("KH")], [_card("3H"), _card("6C")], [{"rank": 3, "cards": [_card("4C"), _card("4D"), _card("4H")]}])
	var e := R.try_meld(st, 0, [_card("KC"), _card("KD"), _card("KH")])["state"] as Dictionary
	expect(e["hands"][0].size() == 2 and _card("3H") in e["reds"][0], "a red 3 in the foot is set aside and replaced")


func _going_out() -> void:
	var clean := {"rank": 12, "cards": [_card("KC"), _card("KD"), _card("KH"), _card("KS"), _card("KC", 1), _card("KD", 1), _card("KH", 1)]}
	var dirty := {"rank": 8, "cards": [_card("9C"), _card("9D"), _card("9H"), _card("9S"), _card("9C", 1), _card("9D", 1), _card("2C")]}
	var last := [_card("7C"), _card("7D")]
	expect(not R.may_go_out(_state(last, [], [clean]), 0), "a clean canasta alone is not enough")
	expect(not R.may_go_out(_state(last, [], [dirty]), 0), "a dirty canasta alone is not enough")
	expect(not R.may_go_out(_state(last, [_card("5C")], [clean, dirty]), 0), "not while the foot is face down")
	var st := _state([_card("7C")], [], [clean, dirty])
	expect(R.may_go_out(st, 0) and R.can_discard(st, 0, _card("7C")), "one of each may go out")
	var over := R.discard(st, 0, _card("7C"))
	expect(over["phase"] == "over" and over["result"]["sides"][0]["canastas"] == 800 and over["result"]["sides"][0]["out"] == 100, "clean 500, dirty 300, going out 100")
	expect(over["result"]["sides"][1]["hand"] == -R.sum_points(st["hands"][1] + st["feet"][1]), "the other side loses its hand and its foot")
	expect(over["result"]["sides"][1]["reds"] == -600, "six red 3s count 100 each, against a side with no melds")
	st = _state([_card("7C")], [], [clean])
	expect(not R.can_discard(st, 0, _card("7C")) and R.discard_refusal(st, 0, _card("7C")) != "", "the last card is held back with a reason")


## With two cards left, taking a one-card pile would leave nothing to discard. In 1.0.0 the
## computer could do that in classic Canasta too, and its turn never ended.
func _short_hand() -> void:
	for mode in ["classic", "foot"]:
		var st := _state([_card("KC"), _card("KD")], [], [{"rank": 3, "cards": [_card("4C"), _card("4D"), _card("4H")]}], "draw")
		st["mode"] = mode
		st["discard"] = [_card("KH")]
		expect(not R.can_take(st, 0) and not R.take_pile(st, 0)["ok"], "%s: the pile is refused when no discard would be left" % mode)
		expect(AI.choose_draw(st, 0)["from"] == "stock" and AI.hint_draw(st, 0)["from"] == "stock", "%s: computer and hint draw instead" % mode)
	var st := _state([_card("KC"), _card("KD")], [_card("6C"), _card("7C")], [{"rank": 3, "cards": [_card("4C"), _card("4D"), _card("4H")]}], "draw")
	st["discard"] = [_card("KH")]
	var res := R.take_pile(st, 0)
	expect(res["ok"] and res["state"]["hands"][0].size() == 2 and res["state"]["feet"][0].is_empty(), "with a foot waiting it is picked up instead")


func _classic_selfplay() -> void:
	for n in range(1, 401):
		var st := R.deal(n)
		var turns := 0
		while st["phase"] != "over" and turns < 300:
			var who: int = st["turn"]
			var took := R.take_pile(st, who) if AI.choose_draw(st, who)["from"] == "pile" else {"ok": false}
			st = took["state"] if took["ok"] else R.draw_stock(st, who)
			st = AI.lay_all(st, who)["state"]
			if st["phase"] == "over":
				break
			var card := AI.choose_discard(st, who)
			if card < 0:
				expect(false, "classic hand %d: the computer has no discard" % n)
				break
			st = R.discard(st, who, card)
			turns += 1
		expect(st["phase"] == "over" and R.valid(st), "classic hand %d ends" % n)


func _saves() -> void:
	var foot := R.deal(9, [0, 0], "foot", 2)
	var back := R.normalised(JSON.parse_string(JSON.stringify(foot)))
	expect(R.valid(JSON.parse_string(JSON.stringify(foot))) and R.key(back) == R.key(foot) and back["mode"] == "foot", "a round survives saving")
	var old := R.deal(5)
	old.erase("mode")
	old.erase("feet")
	expect(R.valid(old) and R.normalised(old)["mode"] == "classic", "a 1.0.0 save loads as classic")
	var bad := R.copy(foot)
	bad["feet"][0].pop_back()
	expect(not R.valid(bad), "a missing foot card is refused")
	bad = R.copy(foot)
	bad["mode"] = "other"
	expect(not R.valid(bad), "an unknown mode is refused")


func _sorting() -> void:
	for size in [108, 162]:
		var all: Array = []
		for c in size:
			if not R.is_red3(c):
				all.append(c)
		var last := -1
		var ok := true
		for c in Board.hand_rows(all, 7)["sorted"]:
			var r := R.rank(c)
			var group: int = 0 if R.is_joker(c) else (1 if r == 1 else (99 if R.is_black3(c) else (50 if r == 0 else 2 + r)))
			ok = ok and group >= last
			last = group
		expect(ok, "%d cards sort as jokers, twos, 4 to king, ace, black 3s" % size)


func _play_out(st: Dictionary) -> Dictionary:
	var cur := st
	for _t in 300:
		var who: int = cur["turn"]
		var took := R.take_pile(cur, who) if AI.choose_draw(cur, who)["from"] == "pile" else {"ok": false}
		cur = took["state"] if took["ok"] else R.draw_stock(cur, who)
		cur = AI.lay_all(cur, who)["state"]
		if cur["phase"] == "over":
			return cur
		cur = R.discard(cur, who, AI.choose_discard(cur, who))
		if cur["phase"] == "over":
			return cur
	return cur


## The deal favours nobody: give each side the other's cards and the scores swap exactly.
func _fair() -> void:
	for mode in ["classic", "foot"]:
		for n in range(1, 61):
			var st := R.deal(n, [0, 0], mode, 1)
			var swapped := R.copy(st)
			for k in ["hands", "reds", "melds", "feet", "mins"]:
				swapped[k] = [swapped[k][1], swapped[k][0]]
			swapped["turn"] = 1 - int(st["turn"])
			var a: Array = _play_out(st)["result"]["points"]
			var b: Array = _play_out(swapped)["result"]["points"]
			expect(a[0] == b[1] and a[1] == b[0], "%s deal %d: swapped seats swap the scores" % [mode, n])


## The last stock card is a red 3: nothing is drawn, so the hand ends.
func _last_red3() -> void:
	var st := _state([_card("2C")], [], [{"rank": 3, "cards": [_card("4C"), _card("4D"), _card("4H")]}], "draw")
	for red in st["reds"][1].duplicate():
		if red == _card("3H"):
			st["reds"][1].erase(red)
	st["mode"] = "classic"
	st["stock"] = [_card("3H")]
	var over := R.draw_stock(st, 0)
	expect(over["phase"] == "over" and over["result"]["kind"] == "stock" and _card("3H") in over["reds"][0], "a stock of red 3s ends the hand")


func _selfplay() -> void:
	var outs := 0
	var wins := [0, 0]
	var feet := [0, 0]
	var turns_total := 0
	for n in range(1, ROUNDS + 1):
		var st := R.deal(n, [0, 0], "foot", 1 + (n / 2) % 4)
		var turns := 0
		var picked := [false, false]
		while st["phase"] != "over" and turns < 200:
			var who: int = st["turn"]
			var from: String = AI.choose_draw(st, who)["from"]
			var took := R.take_pile(st, who) if from == "pile" else {"ok": false}
			st = took["state"] if took["ok"] else R.draw_stock(st, who)
			st = AI.lay_all(st, who)["state"]
			picked[who] = picked[who] or st["feet"][who].is_empty()
			if st["phase"] == "over":
				break
			var card := AI.choose_discard(st, who)
			expect(card >= 0, "round %d: the computer always has a discard" % n)
			if card < 0:
				break
			st = R.discard(st, who, card)
			turns += 1
			if n <= 40 and not R.valid(st):
				expect(false, "round %d turn %d: a card was lost or doubled" % [n, turns])
				break
		expect(st["phase"] == "over" and R.valid(st), "round %d ends with all 162 cards" % n)
		turns_total += turns
		if st["phase"] == "over":
			outs += 1 if st["result"]["kind"] == "out" else 0
			if int(st["result"]["winner"]) >= 0:
				wins[int(st["result"]["winner"])] += 1
		for who in 2:
			feet[who] += 1 if picked[who] else 0
	print("self-play: %d rounds, went out %d, wins %s, feet picked up %s, mean turns %.1f" % [ROUNDS, outs, wins, feet, float(turns_total) / ROUNDS])
	expect(outs >= ROUNDS / 2, "most rounds end with a side going out (%d of %d)" % [outs, ROUNDS])
	expect(feet[0] + feet[1] >= ROUNDS * 3 / 2, "both feet are usually reached")
	expect(absi(wins[0] - wins[1]) < 100, "the same play wins about half the rounds from either seat: %s" % [wins])
