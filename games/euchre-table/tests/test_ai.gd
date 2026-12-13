extends SceneTree
## Computer players over 600 seeded hands: calls follow the two-round order with
## stick-the-dealer, the dealer discards a held card, every card is legal and
## explained, five tricks a hand, makers usually make it, and good play beats
## random play.
const R = preload("res://scripts/rules.gd")
const AI = preload("res://scripts/ai.gd")
const HANDS := 600
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


## Plays one hand. `random_team` (0, 1 or -1) plays random legal cards.
func play_hand(rng: RandomNumberGenerator, dealer: int, random_team: int) -> Dictionary:
	var d := R.deck()
	for i in range(d.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	var hands: Array = [[], [], [], []]
	for i in 20:
		hands[(dealer + 1 + i) % 4].append(d[i])
	var up: int = d[20]
	var trump := -1
	var maker := -1
	var alone := -1
	var bad := ""
	for k in 4:
		var s := (dealer + 1 + k) % 4
		var c: Dictionary = AI.round1(hands[s], s, dealer, up)
		if c["call"]:
			trump = R.suit(up)
			maker = s
			alone = s if c["alone"] else -1
			hands[dealer].append(up)
			var drop := AI.choose_discard(hands[dealer], trump)
			if not drop in hands[dealer]:
				bad = "discard not held"
			hands[dealer].erase(drop)
			break
	var round := 1
	if trump < 0:
		round = 2
		for k in 4:
			var s := (dealer + 1 + k) % 4
			var c: Dictionary = AI.round2(hands[s], s, R.suit(up), s == dealer)
			if c["call"]:
				if c["suit"] == R.suit(up):
					bad = "named the turned suit"
				trump = c["suit"]
				maker = s
				alone = s if c["alone"] else -1
				break
	if trump < 0:
		return {"bad": "nobody called (stick the dealer failed)"}
	for s in 4:
		if hands[s].size() != 5:
			bad = "seat %d holds %d cards" % [s, hands[s].size()]
	var tricks := [0, 0, 0, 0]
	var seen: Array = []
	var voids: Array = [[], [], [], []]
	var leader := R.first_leader(dealer, alone)
	for t in 5:
		var trick: Array = []
		var seats: Array = []
		var s := leader
		for i in R.players_in(alone):
			var ctx := {"hand": hands[s], "seat": s, "trick": trick, "trick_seats": seats, "trump": trump,
				"maker": maker, "alone": alone, "tricks": tricks, "seen": seen, "voids": voids}
			var c: int
			var legal := R.legal(hands[s], trick, trump)
			if R.team(s) == random_team:
				c = legal[rng.randi_range(0, legal.size() - 1)]
			else:
				var pick: Dictionary = AI.choose(ctx)
				c = pick["card"]
				if str(pick["reason"]).length() < 8:
					bad = "no reason for %s" % R.name_card(c)
			if not c in legal:
				bad = "illegal %s by seat %d" % [R.name_card(c), s]
			if not trick.is_empty() and R.eff_suit(c, trump) != R.eff_suit(trick[0], trump):
				var led := R.eff_suit(trick[0], trump)
				if not led in voids[s]:
					voids[s].append(led)
			hands[s].erase(c)
			trick.append(c)
			seats.append(s)
			seen.append(c)
			s = R.next_active(s, alone)
		var w: int = seats[R.winning_index(trick, trump)]
		tricks[w] += 1
		leader = w
	return {"tricks": tricks, "maker": maker, "alone": alone, "round": round, "bad": bad}


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261213
	var errors: Array = []
	var made := 0
	var alones := 0
	var round2 := 0
	for h in HANDS:
		var out := play_hand(rng, h % 4, -1)
		if out["bad"] != "":
			errors.append(out["bad"])
			continue
		var total := 0
		for n in out["tricks"]:
			total += n
		expect(total == 5, "5 tricks in hand %d" % h)
		var s := R.score_hand(out["tricks"], out["maker"], out["alone"] >= 0)
		if not s["euchred"]:
			made += 1
		if out["alone"] >= 0:
			alones += 1
		if out["round"] == 2:
			round2 += 1
	expect(errors.is_empty(), "every call, discard and play is legal and explained: %s" % [errors.slice(0, 3)])
	var rate := float(made) / HANDS
	expect(rate >= 0.62, "makers make it at least 62%% of the time (%.2f)" % rate)
	expect(alones <= HANDS / 8, "going alone stays rare (%d)" % alones)
	# Good play beats random card play (same calling) over many hands.
	var pts := [0, 0]
	for h in 400:
		var out := play_hand(rng, h % 4, 1)
		if out["bad"] != "":
			continue
		var s := R.score_hand(out["tricks"], out["maker"], out["alone"] >= 0)
		pts[0] += s["delta"][0]
		pts[1] += s["delta"][1]
	expect(pts[0] > pts[1] * 1.3, "computer play outscores random play (%d vs %d)" % [pts[0], pts[1]])
	# Hints carry reasons that name the key cards.
	var hand := [R.card(2, R.JACK), R.card(1, R.JACK), R.card(2, R.ACE), R.card(0, R.ACE), R.card(2, 0)]
	var c1: Dictionary = AI.round1(hand, 0, 3, R.card(2, 4))
	expect(c1["call"] and str(c1["reason"]).contains("J♥"), "a strong hand orders up: %s" % c1["reason"])
	var weak := [R.card(0, 0), R.card(1, 1), R.card(3, 3), R.card(0, 1), R.card(1, 3)]
	var c2: Dictionary = AI.round1(weak, 0, 1, R.card(2, R.JACK))
	expect(not c2["call"] and str(c2["reason"]).length() > 8, "a weak hand passes: %s" % c2["reason"])
	var c3: Dictionary = AI.round2(weak, 3, 2, true)
	expect(c3["call"] and c3["suit"] != 2, "the stuck dealer names a suit: %s" % c3["reason"])
	print("ai checks=%d failures=%d made=%.2f alone=%d round2=%d us=%d random=%d" % [checks, failures, rate, alones, round2, pts[0], pts[1]])
	quit(1 if failures > 0 else 0)
