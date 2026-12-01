extends RefCounted
## Display breakdown of one hand count. Totals always come from rules.gd; this
## only splits them into named lines with the cards each line uses, so the show
## can light the scoring cards one line at a time. Lines sum to the rules total
## (checked; otherwise a single "points for the hand" line is returned).

const R = preload("res://scripts/rules.gd")
const WORDS := ["none", "one", "two", "three", "four", "five", "six", "seven", "eight"]


static func _word(k: int) -> String:
	return WORDS[k] if k < WORDS.size() else str(k)


static func _union(cards: Array, extra: Array) -> Array:
	var out := cards.duplicate()
	for c in extra:
		if not c in out:
			out.append(c)
	return out


static func lines(hand: Array, starter: int, crib: bool = false) -> Array:
	if hand.size() != 4 or starter < 0:
		return [{"label": "Nothing to count", "pts": 0, "cards": []}]
	var info: Dictionary = R.hand_points(hand, starter, crib)
	var a: Array = hand + [starter]
	var out: Array = []
	# Fifteens: every subset of the five cards that adds to 15.
	var fifteens := 0
	var fifteen_cards: Array = []
	for mask in range(1, 32):
		var sum := 0
		var members: Array = []
		for i in range(5):
			if mask & (1 << i):
				sum += R.value(a[i])
				members.append(a[i])
		if sum == 15:
			fifteens += 1
			fifteen_cards = _union(fifteen_cards, members)
	if fifteens > 0:
		var fl := "Fifteen for 2" if fifteens == 1 else "%s fifteens for %d" % [_word(fifteens).capitalize(), fifteens * 2]
		out.append({"label": fl, "pts": fifteens * 2, "cards": fifteen_cards})
	# Pairs, threes and fours: m cards of one rank score m(m-1).
	for r in range(1, 14):
		var same: Array = []
		for c in a:
			if R.rank(c) == r:
				same.append(c)
		var m := same.size()
		if m >= 2:
			var label := "Pair for %d" % (m * (m - 1))
			if m == 3:
				label = "Three of a kind for 6"
			elif m == 4:
				label = "Four of a kind for 12"
			out.append({"label": label, "pts": m * (m - 1), "cards": same})
	# Runs: the longest sequences of three or more, each counted once per copy.
	var best_len := 0
	var runs := 0
	var run_cards: Array = []
	for mask in range(1, 32):
		var idxs: Array = []
		for i in range(5):
			if mask & (1 << i):
				idxs.append(i)
		if idxs.size() < 3:
			continue
		var rs: Array = []
		for i in idxs:
			rs.append(R.rank(a[i]))
		rs.sort()
		var consecutive := true
		for j in range(1, rs.size()):
			if rs[j] != rs[j - 1] + 1:
				consecutive = false
				break
		if not consecutive:
			continue
		if idxs.size() > best_len:
			best_len = idxs.size()
			runs = 0
			run_cards = []
		if idxs.size() == best_len:
			runs += 1
			for i in idxs:
				run_cards = _union(run_cards, [a[i]])
	if runs > 0:
		var label := "Run of %d for %d" % [best_len, best_len * runs]
		if runs == 2:
			label = "Double run of %d for %d" % [best_len, best_len * runs]
		elif runs > 2:
			label = "%s runs of %d for %d" % [_word(runs).capitalize(), best_len, best_len * runs]
		out.append({"label": label, "pts": best_len * runs, "cards": run_cards})
	# Flush: four cards of one suit, five with a matching starter (crib needs five).
	if info["flush"] > 0:
		var n := 5 if info["flush"] == 5 else 4
		var flush_cards: Array = hand.duplicate() if n == 4 else a.duplicate()
		var label := "Flush of %d for %d" % [n, info["flush"]]
		if crib:
			label = "Crib flush of 5 for 5"
		out.append({"label": label, "pts": info["flush"], "cards": flush_cards})
	# His nobs: a jack in hand matching the starter's suit.
	if info["nobs"] == 1:
		var jack := -1
		for c in hand:
			if R.rank(c) == 11 and R.suit(c) == R.suit(starter):
				jack = c
		out.append({"label": "His nobs for 1", "pts": 1, "cards": [jack, starter]})
	var sum_pts := 0
	for ln in out:
		sum_pts += int(ln["pts"])
	if sum_pts != int(info["total"]):
		return [{"label": "Points for the hand", "pts": int(info["total"]), "cards": a.duplicate()}]
	if out.is_empty():
		return [{"label": "No points", "pts": 0, "cards": []}]
	return out
