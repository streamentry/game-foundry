extends SceneTree
## The computer seats: always legal, never peeking, better than chance, sensible bidders.
const R = preload("res://scripts/rules.gd")
const A = preload("res://scripts/partners/auction.gd")
const Words = preload("res://scripts/partners/words.gd")
const Bot = preload("res://scripts/partners/bot.gd")
var checks := 0
var failures := 0
var rng := RandomNumberGenerator.new()


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	rng.seed = 2026
	_no_peeking()
	_reasons()
	_auctions()
	_beats_chance()
	print("partner bot checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _move(st: Dictionary, skilled: Array = [true, true]) -> Dictionary:
	var t: int = st["turn"]
	var hand: Array = st["hands"][t]
	match st["phase"]:
		"bid": return A.bid(st, t, Bot.choose_bid(hand, t, st))
		"trump": return A.name_trump(st, t, Bot.choose_trump(hand))
		"meld": return A.start_play(st)
	if skilled[A.side(t)]:
		var card: int = Bot.choose_card(hand, t, st)["card"]
		expect(card in A.legal(hand, st["trick"], st["trump"]), "the computer plays a legal card")
		return A.play(st, t, card)
	var legal := A.legal(hand, st["trick"], st["trump"])
	return A.play(st, t, legal[rng.randi_range(0, legal.size() - 1)])


## Deals the cards this seat cannot see again among the other hands. Nothing it does may change.
func _no_peeking() -> void:
	var asked := 0
	for h in 60:
		var st := A.new_game(h % 4, rng)
		while st["phase"] != "over":
			var t: int = st["turn"]
			if st["phase"] != "meld":
				var pool: Array = []
				for s in 4:
					if s != t:
						pool.append_array(st["hands"][s])
				for i in range(pool.size() - 1, 0, -1):
					var j := rng.randi_range(0, i)
					var x: int = pool[i]
					pool[i] = pool[j]
					pool[j] = x
				var other := st.duplicate(true)
				for s in 4:
					if s != t:
						var n: int = st["hands"][s].size()
						other["hands"][s] = pool.slice(0, n)
						pool = pool.slice(n)
				var hand: Array = st["hands"][t]
				var same := false
				match st["phase"]:
					"bid": same = Bot.choose_bid(hand, t, st) == Bot.choose_bid(hand, t, other)
					"trump": same = true
					"play": same = Bot.choose_card(hand, t, st) == Bot.choose_card(hand, t, other)
				expect(same, "hidden cards do not change a choice")
				asked += 1
			st = _move(st)
	expect(asked > 2500, "enough choices were checked (%d)" % asked)


## Every reason a hint can give is checked against the cards.
func _reasons() -> void:
	var seen := {}
	for h in 250:
		var st := A.new_game(h % 4, rng)
		while st["phase"] != "over":
			var t: int = st["turn"]
			var hand: Array = st["hands"][t]
			if st["phase"] == "bid" and Bot.choose_bid(hand, t, st) == 0:
				var v := Bot.value(hand)
				var line := Words.bid_why(v, 0, st)
				if A.least_bid(st) <= int(v["total"]) and int(st["bidder"]) != 2:
					expect(line.contains("nothing to spare"), "a close pass is called close: " + line)
			if st["phase"] == "play":
				var pick := Bot.choose_card(hand, t, st)
				var card: int = pick["card"]
				var text := Words.card_why(pick)
				var trick: Array = st["trick"]
				seen[pick["why"]] = true
				var up := false
				var ours := false
				if not trick.is_empty():
					var at := A.winning(trick, st["trump"])
					up = R.beats(card, trick[at], st["trump"])
					ours = A.side(st["trick_seats"][at]) == A.side(t)
				var higher := 0
				for s in 4:
					if s != t:
						for c in st["hands"][s]:
							higher += int(R.suit(c) == R.suit(card) and R.rank(c) > R.rank(card))
				match pick["why"]:
					"only": expect(A.legal(hand, trick, st["trump"]).size() == 1, "only: " + text)
					"feed": expect(ours and (R.VALUES[R.rank(card)] > 0 or text.contains("costs you nothing")), "feed: " + text)
					"back": expect(ours and not up, "back: " + text)
					"low": expect(not ours and not up, "low: " + text)
					"take": expect(up and trick.size() == 3, "take: " + text)
					"force": expect(up, "force: " + text)
					"boss": expect(up and higher == 0, "boss: " + text)
					"draw", "cash": expect(trick.is_empty() and higher == 0, "sure lead: " + text)
					"small": expect(trick.is_empty() and text.contains("risks little"), "small: " + text)
			st = _move(st)
	expect(seen.size() == 10, "every reason came up: %s" % [seen.keys()])
	# The top of the scale: the call stays legal, so nobody can be left calling for ever.
	var st := A.new_game(0, rng)
	st["high"] = A.MAX_BID - 10
	st["bidder"] = 3
	st["bids"] = [-1, -1, -1, A.MAX_BID - 10]
	var strong := [47, 46, 45, 44, 43, 42, 41, 40, 39, 38, 35, 23]
	var call := Bot.choose_bid(strong, 1, st)
	expect(call == 0 or A.can_bid(st, 1, call), "a call at the top is legal (%d)" % call)
	expect(call > 0, "and a double run does call")


func _auctions() -> void:
	var hands := 0
	var forced := 0
	var made := 0
	for h in 500:
		var st := A.new_game(h % 4, rng)
		var calls := 0
		while st["phase"] != "over":
			if st["phase"] == "bid":
				calls += 1
			st = _move(st)
		expect(calls <= 40, "an auction ends")
		hands += 1
		forced += int(st.get("forced", false))
		made += int(st["result"]["made"] and not st.get("forced", false))
	print("forced %d, called and made %d of %d" % [forced, made, hands - forced])
	expect(forced <= hands * 0.1, "the dealer is rarely stuck")
	var share := float(made) / (hands - forced)
	expect(share > 0.65 and share < 0.92, "bids are neither wild nor timid (%.2f)" % share)


## Each deal is played twice with the sides swapped, so the cards favour nobody.
func _beats_chance() -> void:
	var gain := 0
	for h in 150:
		var st := A.new_game(h % 4, rng)
		while st["phase"] != "play":
			st = _move(st)
		var a := st
		while a["phase"] != "over":
			a = _move(a, [true, false])
		var b := st
		while b["phase"] != "over":
			b = _move(b, [false, true])
		gain += int(a["taken"][0]) - int(b["taken"][0])
	print("skill gain per deal: %.1f trick points" % (gain / 150.0))
	expect(gain / 150.0 > 15.0, "careful play takes more tricks than chance")
