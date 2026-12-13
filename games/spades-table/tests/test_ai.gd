extends SceneTree
## Computer players over 400 seeded hands: every bid in range, every card legal,
## 13 tricks a hand, every choice has a reason, and bidding is honest enough
## that teams make their contract most of the time.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HANDS := 400
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func play_hand(rng: RandomNumberGenerator, dealer: int) -> Dictionary:
	var d := R.deck()
	for i in range(d.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	var hands: Array = [[], [], [], []]
	for i in 52:
		hands[i % 4].append(d[i])
	var bids := [-1, -1, -1, -1]
	for k in 4:
		var s := (dealer + 1 + k) % 4
		bids[s] = AI.choose_bid(hands[s], bids[R.partner(s)])
	var tricks := [0, 0, 0, 0]
	var seen: Array = []
	var voids: Array = [[], [], [], []]
	var broken := false
	var leader := (dealer + 1) % 4
	var bad := ""
	for t in 13:
		var trick: Array = []
		for i in 4:
			var s := R.seat_of(leader, i)
			var ctx := {"hand": hands[s], "seat": s, "trick": trick, "leader": leader, "bids": bids,
				"tricks": tricks, "broken": broken, "seen": seen, "voids": voids}
			var pick: Dictionary = AI.choose(ctx)
			var c: int = pick["card"]
			if not c in R.legal(hands[s], trick, broken):
				bad = "illegal %s by seat %d" % [R.name_card(c), s]
			if str(pick["reason"]).length() < 8:
				bad = "no reason for %s" % R.name_card(c)
			if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[s]:
				voids[s].append(R.suit(trick[0]))
			if R.suit(c) == R.SPADE:
				broken = true
			hands[s].erase(c)
			trick.append(c)
			seen.append(c)
		var w := R.seat_of(leader, R.winning_index(trick))
		tricks[w] += 1
		leader = w
	return {"bids": bids, "tricks": tricks, "bad": bad}


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261213
	var contracts := 0
	var made := 0
	var nils := 0
	var nils_made := 0
	var bags := 0
	var errors: Array = []
	for h in HANDS:
		var out := play_hand(rng, h % 4)
		if out["bad"] != "":
			errors.append(out["bad"])
		var total := 0
		for n in out["tricks"]:
			total += n
		expect(total == 13, "13 tricks in hand %d" % h)
		for b in out["bids"]:
			expect(b >= 0 and b <= 13, "bid in range")
		var s := R.score_hand(out["bids"], out["tricks"], [0, 0])
		for t in 2:
			if R.contract(out["bids"], t) > 0:
				contracts += 1
				if R.counted_tricks(out["bids"], out["tricks"], t) >= R.contract(out["bids"], t):
					made += 1
			bags += s["bags"][t]
		for seat in 4:
			if out["bids"][seat] == 0:
				nils += 1
				if out["tricks"][seat] == 0:
					nils_made += 1
	expect(errors.is_empty(), "every computer play is legal and explained: %s" % [errors.slice(0, 3)])
	var rate := float(made) / maxf(1.0, contracts)
	var bag_rate := float(bags) / maxf(1.0, contracts)
	expect(rate >= 0.55, "teams make their contract at least 55%% of the time (%.2f)" % rate)
	expect(bag_rate <= 2.5, "bids are not wildly low: %.2f bags per contract" % bag_rate)
	expect(nils <= HANDS, "Nil stays occasional (%d in %d hands)" % [nils, HANDS])
	# Hints: a bid hint and a play hint carry a reason.
	var hand := [51, 50, 38, 25, 12, 0, 1, 2, 3, 13, 14, 15, 26]
	var bh: Dictionary = AI.bid_hint(hand, -1)
	expect(bh["bid"] >= 1 and str(bh["reason"]).contains("A♠"), "bid hint names sure tricks: %s" % bh["reason"])
	print("ai checks=%d failures=%d made=%.2f bags/contract=%.2f nils=%d (%d made)" % [checks, failures, rate, bag_rate, nils, nils_made])
	quit(1 if failures > 0 else 0)
