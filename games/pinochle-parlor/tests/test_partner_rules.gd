extends SceneTree
## Partnership pinochle rules: melds, the auction, legal cards, tricks, scoring and saved games.
const R = preload("res://scripts/rules.gd")
const A = preload("res://scripts/partners/auction.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## "AS" -> first ace of spades, "AS2" -> the second one.
func c(code: String) -> int:
	var copy := 1 if code.ends_with("2") else 0
	var body := code.trim_suffix("2")
	return R.SUITS.find(body.right(1)) * 12 + R.RANKS.find(body.left(-1)) * 2 + copy


func cs(codes: String) -> Array:
	return Array(codes.split(" ")).map(func(x: String) -> int: return c(x))


func _initialize() -> void:
	_melds()
	_auction()
	_legal()
	_settle()
	_whole_hands()
	print("partner rules checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _points(codes: String, trump: String) -> int:
	return A.meld(cs(codes), R.SUITS.find(trump))["points"]


func _melds() -> void:
	expect(_points("AS 10S KS QS JS", "S") == 150, "a run is 150, its marriage included")
	expect(_points("AS 10S KS QS JS KS2 QS2", "S") == 190, "a second king and queen beside a run add 40")
	expect(_points("AS 10S KS QS JS KS2", "S") == 150, "a spare king adds nothing")
	expect(_points("AS AS2 10S 10S2 KS KS2 QS QS2 JS JS2", "S") == 1500, "a double run is 1,500")
	expect(_points("KH QH", "S") == 20 and _points("KH QH", "H") == 40, "a marriage is 20, or 40 in trump")
	expect(_points("KH KH2 QH QH2", "S") == 40, "two marriages in one suit")
	expect(_points("AS AH AD AC", "S") == 100 and _points("KS KH KD KC", "S") == 80, "aces 100, kings 80")
	expect(_points("QS QH QD QC", "S") == 60 and _points("JS JH JD JC", "S") == 40, "queens 60, jacks 40")
	expect(_points("AS AH AD AC AS2 AH2 AD2 AC2", "S") == 1000, "eight aces are 1,000")
	expect(_points("AS AH AD AC AS2 AH2 AD2", "S") == 100, "seven aces are still 100")
	expect(_points("JD QS", "H") == 40 and _points("JD JD2 QS QS2", "H") == 300, "pinochle 40, double 300")
	expect(_points("JH QS", "C") == 0 and _points("JS QD", "C") == 0, "only the queen of spades and jack of diamonds make a pinochle")
	expect(_points("9H", "H") == 10 and _points("9H 9H2", "H") == 20 and _points("9H", "S") == 0, "each trump nine is 10")
	expect(_points("KS QS JD KD QD", "S") == 100, "a card can serve in different melds")
	var m := A.meld(cs("KS QS JD 9C"), 3)
	expect(m["cards"].size() == 3 and not c("9C") in m["cards"], "only melded cards are laid down")
	for code in ["AS 10S KS QS JS", "KH QH", "JD QS", "9H"]:
		for t in 4:
			var got := A.meld(cs(code), t)
			var sum := 0
			for line in got["lines"]:
				sum += int(line["points"])
			expect(sum == got["points"], "the lines add up to the total")


func _fresh(seed_value: int, dealer: int = 0) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = seed_value
	return A.new_game(dealer, rng)


func _auction() -> void:
	var st := _fresh(1, 0)
	expect(st["turn"] == 1 and st["phase"] == "bid" and st["dealer"] == 0, "the seat left of the dealer calls first")
	expect(A.bid(st, 1, 190) == st and A.bid(st, 1, 205) == st and A.bid(st, 2, 200) == st, "low, odd and out-of-turn calls do nothing")
	var one := A.bid(st, 1, 200)
	expect(st["high"] == 0 and one["high"] == 200 and one["turn"] == 2, "a call returns a new state and leaves the old one alone")
	expect(A.bid(one, 2, 200) == one, "an equal bid is refused")
	var two := A.bid(A.bid(A.bid(one, 2, 0), 3, 230), 0, 0)
	expect(two["turn"] == 1 and two["phase"] == "bid", "seats that passed are skipped")
	var three := A.bid(two, 1, 0)
	expect(three["phase"] == "trump" and three["bidder"] == 3 and three["turn"] == 3 and three["high"] == 230, "the last bidder left names trump")
	var none := A.bid(A.bid(A.bid(st, 1, 0), 2, 0), 3, 0)
	expect(none["phase"] == "trump" and none["bidder"] == 0 and none["high"] == 200 and none["forced"], "when all pass, the dealer takes it for 200")
	expect(A.name_trump(three, 1, 0) == three and A.name_trump(three, 3, 4) == three, "only the bidder names a real suit")
	var named := A.name_trump(three, 3, 2)
	expect(named["phase"] == "meld" and named["trump"] == 2, "naming trump lays the melds down")
	var go := A.start_play(named)
	expect(go["phase"] == "play" and go["turn"] == 3, "the bidder leads")


func _legal() -> void:
	var hand := cs("AH 10H QH 9S AS KC")
	var S := 3
	expect(A.legal(hand, [], S).size() == 6, "any card may lead")
	expect(A.legal(hand, cs("KH"), S) == cs("AH 10H"), "follow and beat the king")
	expect(A.legal(hand, cs("AH2"), S) == cs("AH 10H QH"), "an equal ace does not beat; any heart will do")
	expect(A.legal(hand, cs("KH JS"), S) == cs("AH 10H QH"), "once the trick is trumped, any heart will do")
	expect(A.legal(hand, cs("KD"), S) == cs("9S AS"), "no diamonds: play a trump")
	expect(A.legal(hand, cs("KD 10S"), S) == cs("AS"), "and beat the trump already there")
	expect(A.legal(cs("9S QH"), cs("KD 10S"), S) == cs("9S"), "a lower trump must still be played")
	expect(A.legal(cs("QH KC"), cs("KD"), S) == cs("QH KC"), "no diamonds and no trump: anything")
	expect(A.legal(hand, cs("QS"), S) == cs("AS"), "a trump lead must be beaten")
	expect(A.winning(cs("AH AH2 9S KH"), S) == 2 and A.winning(cs("AH AH2 KC KH"), S) == 0, "a trump wins; of equal cards the first wins")


func _hand(bidder: int, high: int, melds: Array, taken: Array, won: Array, score: Array) -> Dictionary:
	return A.settle({"bidder": bidder, "high": high, "melds": melds, "taken": taken, "won": won, "score": score})


func _settle() -> void:
	var r := _hand(0, 250, [60, 20, 40, 0], [150, 100], [7, 5], [0, 0])
	expect(r["made"] and r["gain"] == [250, 120] and r["score"] == [250, 120], "a bid exactly made scores everything")
	r = _hand(2, 260, [60, 20, 40, 0], [150, 100], [7, 5], [100, 0])
	expect(not r["made"] and r["gain"] == [-260, 120] and r["score"] == [-160, 120], "a missed bid costs the bid; the others still score")
	r = _hand(1, 200, [0, 100, 0, 200], [250, 0], [12, 0], [0, 0])
	expect(not r["made"] and r["meld"] == [0, 0] and r["gain"] == [250, -200], "melds do not count without a trick")
	r = _hand(0, 200, [100, 100, 0, 0], [150, 100], [7, 5], [800, 900])
	expect(r["winner"] == 0, "when both sides pass 1,000 the bidders win")
	r = _hand(0, 400, [100, 100, 0, 0], [150, 100], [7, 5], [990, 900])
	expect(r["winner"] == 1, "a missed bid hands the game over")
	r = _hand(0, 200, [100, 0, 0, 0], [150, 100], [7, 5], [100, 100])
	expect(r["winner"] == -1, "below 1,000 the game goes on")


## Random legal hands: every card stays in one place, 250 points a hand, and each state survives
## a save and a restart.
func _whole_hands() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 77
	var game := A.new_game(2, rng)
	for h in 150:
		var st := game if h == 0 else A.deal(game, rng)
		if h > 0:
			expect(st["dealer"] == A.next(game["dealer"]) and st["score"] == game["score"], "the deal passes left and the score stays")
		var dealt: Array = st["hands"].duplicate(true)
		for step in 80:
			if st["phase"] == "over":
				break
			var t: int = st["turn"]
			var was := JSON.stringify(st)
			var old := st
			match st["phase"]:
				"bid": st = A.bid(st, t, 0 if rng.randf() < 0.6 or not A.can_bid(st, t, A.least_bid(st)) else A.least_bid(st))
				"trump": st = A.name_trump(st, t, rng.randi_range(0, 3))
				"meld": st = A.start_play(st)
				"play":
					var legal := A.legal(st["hands"][t], st["trick"], st["trump"])
					st = A.play(st, t, legal[rng.randi_range(0, legal.size() - 1)])
			if h < 40:
				expect(JSON.stringify(old) == was, "a move never edits the old state")
				var cards: Array = st["trick"] + st["played"]
				for hand in st["hands"]:
					cards = cards + hand
				cards.sort()
				expect(cards == range(48), "48 different cards")
				var saved: Variant = JSON.parse_string(JSON.stringify(A.to_save(st, dealt)))
				var back := A.restore(saved)
				expect(_same(back, st), "a saved %s hand comes back whole" % st["phase"])
		expect(st["phase"] == "over" and st["taken"][0] + st["taken"][1] == 250, "a hand has 250 trick points")
		game = st
	_broken(game, rng)


func _same(a: Dictionary, b: Dictionary) -> bool:
	for k in ["phase", "hands", "dealer", "turn", "bids", "high", "bidder", "trump", "melds", "meld_lines", "trick", "trick_seats", "played", "taken", "won", "score", "last", "result"]:
		if not a.has(k) or JSON.stringify(a[k]) != JSON.stringify(b[k]):
			return false
	return true


func _broken(game: Dictionary, rng: RandomNumberGenerator) -> void:
	var st := A.deal(game, rng)
	var dealt: Array = st["hands"].duplicate(true)
	var good := A.to_save(st, dealt)
	expect(not A.restore(good).is_empty(), "the untouched save loads")
	for bad in [["phase", "nap"], ["hands", []], ["hands", [[1], [1], [], []]], ["turn", 9], ["turn", null], ["bids", [0, 0, 0, 0]],
			["bids", "x"], ["score", [0]], ["trump", 7], ["trick", [3]], ["played", [1, 2]], ["high", NAN], ["dealer", 1.5]]:
		var copy := good.duplicate(true)
		copy[bad[0]] = bad[1]
		expect(A.restore(copy).is_empty(), "a damaged save is refused: %s" % [bad])
	for junk in [null, 3, "x", [], {}]:
		expect(A.restore(junk).is_empty(), "junk is refused")
	st = A.bid(A.bid(A.bid(st, st["turn"], 0), A.next(st["turn"]), 0), A.next(A.next(st["turn"])), 0)
	st = A.start_play(A.name_trump(st, st["turn"], 1))
	var late := A.to_save(st, dealt)
	late["dealt"] = [[], [], [], []]
	expect(A.restore(late).is_empty(), "melds need the dealt cards")
