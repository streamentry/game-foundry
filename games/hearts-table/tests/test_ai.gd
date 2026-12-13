extends SceneTree
## Computer players over 400 seeded hands: three distinct passed cards from the
## hand, every card legal and explained, 13 tricks and 26 points a hand, and the
## computer takes clearly fewer points than a seat that plays at random.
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


func play_hand(rng: RandomNumberGenerator, hand_no: int, random_seat: int) -> Dictionary:
	var d := R.deck()
	for i in range(d.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t: int = d[i]
		d[i] = d[j]
		d[j] = t
	var hands: Array = [[], [], [], []]
	for i in 52:
		hands[i % 4].append(d[i])
	var bad := ""
	var dir := R.pass_dir(hand_no)
	if dir != R.HOLD:
		var passes: Array = []
		for s in 4:
			var p: Dictionary = AI.choose_pass(hands[s])
			var cards: Array = p["cards"]
			var distinct := {}
			for c in cards:
				distinct[c] = true
				if not c in hands[s]:
					bad = "passed a card not held"
			if cards.size() != 3 or distinct.size() != 3 or str(p["reason"]).length() < 8:
				bad = "bad pass by seat %d" % s
			passes.append(cards)
		for s in 4:
			for c in passes[s]:
				hands[s].erase(c)
		for s in 4:
			hands[R.pass_target(s, dir)].append_array(passes[s])
	for s in 4:
		if hands[s].size() != 13:
			bad = "seat %d holds %d after passing" % [s, hands[s].size()]
	var taken := [0, 0, 0, 0]
	var seen: Array = []
	var voids: Array = [[], [], [], []]
	var broken := false
	var leader := R.first_leader(hands)
	for t in 13:
		var trick: Array = []
		for i in 4:
			var s := R.seat_of(leader, i)
			var legal := R.legal(hands[s], trick, broken, t == 0)
			var c: int
			if s == random_seat:
				c = legal[rng.randi_range(0, legal.size() - 1)]
			else:
				var ctx := {"hand": hands[s], "seat": s, "trick": trick, "leader": leader, "first": t == 0,
					"broken": broken, "seen": seen, "voids": voids}
				var pick: Dictionary = AI.choose(ctx)
				c = pick["card"]
				if str(pick["reason"]).length() < 8:
					bad = "no reason for %s" % R.name_card(c)
			if not c in legal:
				bad = "illegal %s by seat %d" % [R.name_card(c), s]
			if t == 0 and i == 0 and c != R.TWO_CLUBS:
				bad = "first lead was not the two of clubs"
			if not trick.is_empty() and R.suit(c) != R.suit(trick[0]) and not R.suit(trick[0]) in voids[s]:
				voids[s].append(R.suit(trick[0]))
			if R.suit(c) == R.HEART:
				broken = true
			hands[s].erase(c)
			trick.append(c)
			seen.append(c)
		var w := R.seat_of(leader, R.winning_index(trick))
		taken[w] += R.trick_points(trick)
		leader = w
	return {"taken": taken, "bad": bad, "cards": seen.size()}


func _initialize() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261213
	var errors: Array = []
	var ai_points := 0
	var ai_seats := 0
	var random_points := 0
	var moons := 0
	for h in HANDS:
		var random_seat := h % 4
		var out := play_hand(rng, h, random_seat)
		if out["bad"] != "":
			errors.append(out["bad"])
		expect(out["cards"] == 52, "52 cards played in hand %d" % h)
		var total := 0
		for s in 4:
			total += out["taken"][s]
			if s == random_seat:
				random_points += out["taken"][s]
			else:
				ai_points += out["taken"][s]
				ai_seats += 1
		expect(total == R.MOON, "26 points in hand %d" % h)
		if R.score_hand(out["taken"])["moon"] >= 0:
			moons += 1
	expect(errors.is_empty(), "every computer pass and play is legal and explained: %s" % [errors.slice(0, 3)])
	var ai_avg := float(ai_points) / maxf(1.0, ai_seats)
	var random_avg := float(random_points) / HANDS
	expect(ai_avg < random_avg * 0.8, "the computer takes fewer points than random play (%.2f vs %.2f)" % [ai_avg, random_avg])
	# The pass always sends the queen of spades from a short spade suit.
	var hand := [R.QUEEN_SPADES, 37, 36, 0, 1, 2, 3, 13, 14, 15, 16, 17, 39]
	var p: Dictionary = AI.choose_pass(hand)
	expect(R.QUEEN_SPADES in p["cards"] and str(p["reason"]).contains("queen"), "passes the queen of spades: %s" % p["reason"])
	print("ai checks=%d failures=%d ai_avg=%.2f random_avg=%.2f moons=%d" % [checks, failures, ai_avg, random_avg, moons])
	quit(1 if failures > 0 else 0)
