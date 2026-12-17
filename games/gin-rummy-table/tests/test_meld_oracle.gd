extends SceneTree
## Independent brute-force oracle for deadwood. The oracle enumerates every set and
## run itself and never calls rules.gd meld code; it must agree with R.deadwood,
## R.best_discard and R.deadwood_without on fixtures and seeded random hands.
const R = preload("res://scripts/rules.gd")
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


func _show(cards: Array) -> String:
	var out := ""
	for x in cards:
		out += "%s%s " % [R.RANKS[x % 13], R.SUITS[x / 13]]
	return out.strip_edges()


# ── oracle ──────────────────────────────────────────────────────────────────
## Points by the card rules: ace 1, 2-10 face value, J Q K 10.
func _pts(card: int) -> int:
	var p: int = card % 13 + 1
	return mini(p, 10)


## Every set (any 3 or 4 cards of one rank) and every run (3+ consecutive ranks of one
## suit, ace low, no wrap) inside `hand`, as {mask, pts}. Bit i = card id i.
func _oracle_melds(hand: Array) -> Array:
	var out: Array = []
	var hand_mask := 0
	for x in hand:
		hand_mask |= 1 << x
	for r in 13:
		var same: Array = []
		for x in hand:
			if x % 13 == r:
				same.append(x)
		var k := same.size()
		for sub in range(1, 1 << k):
			var cnt := 0
			var m := 0
			var pts := 0
			for b in k:
				if ((sub >> b) & 1) == 1:
					cnt += 1
					m |= 1 << same[b]
					pts += _pts(same[b])
			if cnt >= 3:
				out.append({"mask": m, "pts": pts})
	for s in 4:
		for lo in 13:
			for hi in range(lo + 2, 13):
				var m := 0
				var pts := 0
				var ok := true
				for r in range(lo, hi + 1):
					var card: int = s * 13 + r
					if ((hand_mask >> card) & 1) == 0:
						ok = false
						break
					m |= 1 << card
					pts += _pts(card)
				if ok:
					out.append({"mask": m, "pts": pts})
	return out


## Largest point total of pairwise-disjoint melds inside the cards in `rem`.
## Card-driven: the lowest remaining card is either dead or the start of a meld.
func _cover(rem: int, melds: Array, memo: Dictionary) -> int:
	if rem == 0:
		return 0
	if memo.has(rem):
		return int(memo[rem])
	var x := 0
	while ((rem >> x) & 1) == 0:
		x += 1
	var best := _cover(rem & ~(1 << x), melds, memo)
	for m in melds:
		var mask: int = m["mask"]
		if ((mask >> x) & 1) == 1 and (mask & rem) == mask:
			best = maxi(best, int(m["pts"]) + _cover(rem & ~mask, melds, memo))
	memo[rem] = best
	return best


func _oracle_deadwood(hand: Array) -> int:
	var total := 0
	var mask := 0
	for x in hand:
		total += _pts(x)
		mask |= 1 << x
	return total - _cover(mask, _oracle_melds(hand), {})


## Minimum deadwood over discarding any card other than `taken`.
func _oracle_best_discard(hand: Array, taken: int) -> int:
	var low := 1000
	for x in hand:
		if x == taken:
			continue
		var rest := hand.duplicate()
		rest.erase(x)
		low = mini(low, _oracle_deadwood(rest))
	return low


# ── checks ──────────────────────────────────────────────────────────────────
func _fixtures() -> void:
	expect(R.deadwood(hand("AC 2C 3C")) == 0, "A-2-3 of clubs is a run (deadwood 0)")
	expect(_oracle_deadwood(hand("AC 2C 3C")) == 0, "oracle: A-2-3 of clubs is a run")
	expect(R.deadwood(hand("QC KC AC")) == 21, "Q-K-A of clubs is not a run (deadwood 21)")
	expect(_oracle_deadwood(hand("QC KC AC")) == 21, "oracle: Q-K-A of clubs is not a run")
	# Four 7s and 5H-6H-7H overlap on 7H: best is set 7C 7D 7S plus run 5H 6H 7H (39 covered).
	var overlap := hand("7C 7D 7H 7S 5H 6H 9C JD QS KS")
	expect(R.deadwood(overlap) == 39, "overlapping set and run: game deadwood 39 (got %d)" % R.deadwood(overlap))
	expect(_oracle_deadwood(overlap) == 39, "overlapping set and run: oracle deadwood 39")
	var gin := hand("AC 2C 3C 4C 5C 6C 7C 8C 9C 10C")
	expect(R.deadwood(gin) == 0, "10-card gin hand: game deadwood 0")
	expect(_oracle_deadwood(gin) == 0, "10-card gin hand: oracle deadwood 0")
	var gin2 := hand("KS KH KD 2C 3C 4C 5C 6C 7C 8C")
	expect(R.deadwood(gin2) == 0, "set of kings plus clubs 2-8: game deadwood 0")
	expect(_oracle_deadwood(gin2) == 0, "set of kings plus clubs 2-8: oracle deadwood 0")
	var none := hand("AC 3D 5H 7S 9C JD 2H 4S 6D KC")
	expect(R.deadwood(none) == 57, "no melds: game deadwood is the sum of points (got %d)" % R.deadwood(none))
	expect(_oracle_deadwood(none) == 57, "no melds: oracle deadwood is the sum of points")


func _random_hand(rng: RandomNumberGenerator, n: int, biased: bool) -> Array:
	var pool: Array = []
	if biased:
		var s1 := rng.randi_range(0, 3)
		var s2 := (s1 + rng.randi_range(1, 3)) % 4
		for s in [s1, s2]:
			for r in range(0, 8):
				pool.append(s * 13 + r)
	else:
		for x in 52:
			pool.append(x)
	for i in range(pool.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = pool[i]
		pool[i] = pool[j]
		pool[j] = t
	return pool.slice(0, n)


func _random_checks() -> void:
	var rng := RandomNumberGenerator.new()
	rng.seed = 1217
	for i in 2000:
		var h := _random_hand(rng, 10, i % 2 == 0)
		var want := _oracle_deadwood(h)
		var got := R.deadwood(h)
		expect(got == want, "10-card %s: game %d, oracle %d" % [_show(h), got, want])
	for i in 500:
		var h := _random_hand(rng, 11, i % 2 == 0)
		var taken: int = h[rng.randi_range(0, 10)]
		var want_bd := _oracle_best_discard(h, taken)
		var r := R.best_discard(h, taken)
		expect(int(r["dw"]) == want_bd, "best_discard %s taken %s: game %d, oracle %d" % [_show(h), R.short_of(taken), int(r["dw"]), want_bd])
		expect(r["card"] != taken and (r["card"] in h), "best_discard returns a legal card for %s" % _show(h))
		for k in 3:
			var x: int = h[rng.randi_range(0, 10)]
			var rest := h.duplicate()
			rest.erase(x)
			var want_wo := _oracle_deadwood(rest)
			var got_wo := R.deadwood_without(h, x)
			expect(got_wo == want_wo, "deadwood_without %s minus %s: game %d, oracle %d" % [_show(h), R.short_of(x), got_wo, want_wo])


func _initialize() -> void:
	_fixtures()
	_random_checks()
	print("test_meld_oracle: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
