extends RefCounted
## Gin Rummy rules, pure and testable (no UI). Cards are 0..51: suit = c / 13
## (0 clubs, 1 diamonds, 2 hearts, 3 spades), rank = c % 13 (0 = Ace .. 12 = King).
## Aces are low; runs never wrap. A state is a Dictionary of plain ints and arrays
## (JSON friendly): hands (two arrays), stock, discard (top = last), turn (0 you,
## 1 computer), phase ("draw", "discard", "over"), taken (card just taken from
## the discard pile, -1 otherwise), result (empty until the hand ends), number.
## Functions return NEW states; nothing is mutated in place.

const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["C", "D", "H", "S"]
const RANK_WORD := {0: "ace", 10: "jack", 11: "queen", 12: "king"}
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]
const HAND := 10
const KNOCK_MAX := 10
const BONUS := 25
const TARGET := 100
const WASH_AT := 2  # stock this small after a discard: the hand is a draw


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


static func points(c: int) -> int:
	return mini(rank(c) + 1, 10)


static func name_of(c: int) -> String:
	var rn: String = RANK_WORD[rank(c)] if RANK_WORD.has(rank(c)) else str(rank(c) + 1)
	return "%s of %s" % [rn, SUIT_WORD[suit(c)]]


static func short_of(c: int) -> String:
	return "%s%s" % [RANKS[rank(c)], ["♣", "♦", "♥", "♠"][suit(c)]]


# ── deal ────────────────────────────────────────────────────────────────────
## A hand from a number: the same number always gives the same cards. Odd numbers
## start with you, even numbers with the computer (the dealer alternates).
static func deal(number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 2654435761 + 98765
	var deck: Array = []
	for c in 52:
		deck.append(c)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	return {
		"hands": [deck.slice(0, HAND), deck.slice(HAND, HAND * 2)],
		"discard": [deck[HAND * 2]],
		"stock": deck.slice(HAND * 2 + 1),
		"turn": 0 if number % 2 == 1 else 1,
		"phase": "draw", "taken": -1, "result": {}, "number": number,
	}


static func copy(st: Dictionary) -> Dictionary:
	return {
		"hands": [(st["hands"][0] as Array).duplicate(), (st["hands"][1] as Array).duplicate()],
		"stock": (st["stock"] as Array).duplicate(), "discard": (st["discard"] as Array).duplicate(),
		"turn": st["turn"], "phase": st["phase"], "taken": st["taken"],
		"result": (st["result"] as Dictionary).duplicate(true), "number": st["number"],
	}


static func key(st: Dictionary) -> String:
	return JSON.stringify([st["hands"], st["stock"], st["discard"], st["turn"], st["phase"], st["taken"]])


# ── melds and deadwood ──────────────────────────────────────────────────────
static func _mask(cards: Array) -> int:
	var m := 0
	for c in cards:
		m |= 1 << int(c)
	return m


## Every set (3 or 4 of a rank) and run (3+ of a suit in a row) inside `hand`.
static func meld_candidates(hand: Array) -> Array:
	var out: Array = []
	var by_rank := {}
	var by_suit := {}
	for c in hand:
		by_rank[rank(c)] = by_rank.get(rank(c), []) + [c]
		by_suit[suit(c)] = by_suit.get(suit(c), []) + [c]
	for r in range(13):
		var same: Array = by_rank.get(r, [])
		same.sort()
		if same.size() == 3:
			out.append({"cards": same.duplicate(), "kind": "set", "mask": _mask(same)})
		elif same.size() == 4:
			out.append({"cards": same.duplicate(), "kind": "set", "mask": _mask(same)})
			for skip in 4:
				var pick := same.duplicate()
				pick.remove_at(skip)
				out.append({"cards": pick, "kind": "set", "mask": _mask(pick)})
	for s in range(4):
		var cards: Array = by_suit.get(s, [])
		cards.sort()
		for i in cards.size():
			var run: Array = [cards[i]]
			for j in range(i + 1, cards.size()):
				if rank(cards[j]) != rank(cards[j - 1]) + 1:
					break
				run.append(cards[j])
				if run.size() >= 3:
					out.append({"cards": run.duplicate(), "kind": "run", "mask": _mask(run)})
	return out


## The grouping of `hand` with the fewest deadwood points. {melds: [{cards, kind}],
## dead: [cards, high first], points: int}. Deterministic.
static func best(hand: Array) -> Dictionary:
	var cands := meld_candidates(hand)
	var total := 0
	for c in hand:
		total += points(c)
	var state := {"gain": 0, "pick": []}
	_search(cands, 0, 0, 0, [], state)
	var melds: Array = []
	var used := 0
	for idx in state["pick"]:
		melds.append({"cards": cands[idx]["cards"], "kind": cands[idx]["kind"]})
		used |= int(cands[idx]["mask"])
	var dead: Array = []
	for c in hand:
		if not (used >> int(c)) & 1:
			dead.append(c)
	dead.sort_custom(func(a: int, b: int) -> bool:
		return rank(a) > rank(b) or (rank(a) == rank(b) and a < b))
	return {"melds": melds, "dead": dead, "points": total - int(state["gain"])}


static func _search(cands: Array, from: int, used: int, gain: int, pick: Array, state: Dictionary) -> void:
	if gain > int(state["gain"]):
		state["gain"] = gain
		state["pick"] = pick.duplicate()
	for i in range(from, cands.size()):
		var m: int = cands[i]["mask"]
		if used & m != 0:
			continue
		var g := 0
		for c in cands[i]["cards"]:
			g += points(c)
		pick.append(i)
		_search(cands, i + 1, used | m, gain + g, pick, state)
		pick.pop_back()


static func deadwood(hand: Array) -> int:
	return int(best(hand)["points"])


## Lowest deadwood you can reach by discarding one card of an 11-card hand, and
## which card does it. Ties go to the higher card. `taken` may not be discarded.
static func best_discard(hand: Array, taken: int = -1) -> Dictionary:
	var pick := -1
	var low := 1000
	for c in hand:
		if c == taken:
			continue
		var rest := hand.duplicate()
		rest.erase(c)
		var dw := deadwood(rest)
		if dw < low or (dw == low and (pick == -1 or points(c) > points(pick) or (points(c) == points(pick) and c > pick))):
			low = dw
			pick = c
	return {"card": pick, "dw": low}


static func deadwood_without(hand: Array, card: int) -> int:
	var rest := hand.duplicate()
	rest.erase(card)
	return deadwood(rest)


## True when `card` would sit inside a group if it joined `hand`.
static func joins_group(hand: Array, card: int) -> bool:
	var grown := hand.duplicate()
	grown.append(card)
	for m in best(grown)["melds"]:
		if card in m["cards"]:
			return true
	return false


# ── turn actions ────────────────────────────────────────────────────────────
static func hand_of(st: Dictionary, who: int) -> Array:
	return st["hands"][who]


static func can_draw(st: Dictionary, who: int, from: String) -> bool:
	if st["phase"] != "draw" or st["turn"] != who:
		return false
	return not (st["stock"] as Array).is_empty() if from == "stock" else not (st["discard"] as Array).is_empty()


static func draw(st: Dictionary, who: int, from: String) -> Dictionary:
	if not can_draw(st, who, from):
		return st
	var n := copy(st)
	var card: int
	if from == "stock":
		card = (n["stock"] as Array).pop_back()
		n["taken"] = -1
	else:
		card = (n["discard"] as Array).pop_back()
		n["taken"] = card
	(n["hands"][who] as Array).append(card)
	n["phase"] = "discard"
	return n


static func can_discard(st: Dictionary, who: int, card: int) -> bool:
	return st["phase"] == "discard" and st["turn"] == who and card in st["hands"][who] and card != st["taken"]


## Discards `card` and passes the turn; the hand is a draw when the stock runs low.
static func discard(st: Dictionary, who: int, card: int) -> Dictionary:
	if not can_discard(st, who, card):
		return st
	var n := copy(st)
	(n["hands"][who] as Array).erase(card)
	(n["discard"] as Array).append(card)
	n["taken"] = -1
	if (n["stock"] as Array).size() <= WASH_AT:
		n["phase"] = "over"
		n["result"] = {"kind": "draw", "knocker": -1, "winner": -1, "points": 0}
	else:
		n["phase"] = "draw"
		n["turn"] = 1 - who
	return n


## You may knock when the 10 cards you keep carry 10 or fewer deadwood points.
static func can_knock(st: Dictionary, who: int, card: int) -> bool:
	return can_discard(st, who, card) and deadwood_without(st["hands"][who], card) <= KNOCK_MAX


static func knock_cards(st: Dictionary, who: int) -> Array:
	var out: Array = []
	if st["phase"] != "discard" or st["turn"] != who:
		return out
	for c in st["hands"][who]:
		if can_knock(st, who, c):
			out.append(c)
	return out


## Defender cards that fit the knocker's groups: onto either end of a run, or as the
## 4th of a set of three. Repeats so a laid card can open the way for the next one.
static func layoff(melds: Array, dead: Array) -> Dictionary:
	var groups: Array = []
	for m in melds:
		groups.append({"cards": (m["cards"] as Array).duplicate(), "kind": m["kind"]})
	var left: Array = dead.duplicate()
	var laid: Array = []
	var changed := true
	while changed:
		changed = false
		for c in left.duplicate():
			if _lay(groups, c):
				left.erase(c)
				laid.append(c)
				changed = true
	return {"laid": laid, "dead": left, "groups": groups}


static func _lay(groups: Array, c: int) -> bool:
	for g in groups:
		var cards: Array = g["cards"]
		if g["kind"] == "set":
			if cards.size() == 3 and rank(c) == rank(cards[0]) and not c in cards:
				cards.append(c)
				return true
		else:
			var lo := 99
			var hi := -1
			for x in cards:
				lo = mini(lo, rank(x))
				hi = maxi(hi, rank(x))
			if suit(c) == suit(cards[0]) and (rank(c) == lo - 1 or rank(c) == hi + 1):
				cards.append(c)
				cards.sort()
				return true
	return false


## Knock (or gin) with `card`: the hand ends and is scored.
static func knock(st: Dictionary, who: int, card: int) -> Dictionary:
	if not can_knock(st, who, card):
		return st
	var n := copy(st)
	(n["hands"][who] as Array).erase(card)
	(n["discard"] as Array).append(card)
	n["taken"] = -1
	n["phase"] = "over"
	var mine := best(n["hands"][who])
	var theirs := best(n["hands"][1 - who])
	var k_dw: int = mine["points"]
	var res := {"knocker": who, "k_melds": mine["melds"], "k_dead": mine["dead"], "k_dw": k_dw,
		"d_melds": theirs["melds"], "laid": [], "groups": []}
	var d_dead: Array = theirs["dead"]
	var d_dw: int = theirs["points"]
	if k_dw == 0:
		res["kind"] = "gin"
	else:
		var lay := layoff(mine["melds"], theirs["dead"])
		res["laid"] = lay["laid"]
		res["groups"] = lay["groups"]
		d_dead = lay["dead"]
		d_dw = 0
		for c in d_dead:
			d_dw += points(c)
	res["d_dead"] = d_dead
	res["d_dw"] = d_dw
	if k_dw == 0:
		res["winner"] = who
		res["points"] = d_dw + BONUS
	elif k_dw < d_dw:
		res["kind"] = "knock"
		res["winner"] = who
		res["points"] = d_dw - k_dw
	else:
		res["kind"] = "undercut"
		res["winner"] = 1 - who
		res["points"] = k_dw - d_dw + BONUS
	n["result"] = res
	return n


# ── validation (saves are untrusted) ────────────────────────────────────────
static func _ints(v: Variant, lo: int, hi: int) -> Variant:
	if not v is Array:
		return null
	var out: Array = []
	for x in v:
		if not (x is int or x is float) or is_nan(float(x)) or is_inf(float(x)):
			return null
		var i := int(x)
		if i < lo or i > hi:
			return null
		out.append(i)
	return out


static func normalised(st: Dictionary) -> Dictionary:
	var res: Dictionary = st.get("result", {}) if st.get("result") is Dictionary else {}
	return {
		"hands": [_ints(st["hands"][0], 0, 51), _ints(st["hands"][1], 0, 51)],
		"stock": _ints(st["stock"], 0, 51), "discard": _ints(st["discard"], 0, 51),
		"turn": int(st["turn"]), "phase": str(st["phase"]), "taken": int(st["taken"]),
		"result": _norm_result(res), "number": int(st["number"]),
	}


static func _norm_result(res: Dictionary) -> Dictionary:
	if res.is_empty():
		return {}
	var out := {}
	for k in res:
		var v: Variant = res[k]
		if v is float:
			out[k] = int(v)
		elif v is Array:
			out[k] = _deep_ints(v)
		else:
			out[k] = v
	return out


static func _deep_ints(v: Array) -> Array:
	var out: Array = []
	for x in v:
		if x is float:
			out.append(int(x))
		elif x is Array:
			out.append(_deep_ints(x))
		elif x is Dictionary:
			var d := {}
			for k in x:
				d[k] = _deep_ints(x[k]) if x[k] is Array else (int(x[k]) if x[k] is float else x[k])
			out.append(d)
		else:
			out.append(x)
	return out


static func valid(st: Variant) -> bool:
	if not st is Dictionary:
		return false
	for k in ["hands", "stock", "discard", "turn", "phase", "taken", "number"]:
		if not st.has(k):
			return false
	if not st["hands"] is Array or (st["hands"] as Array).size() != 2:
		return false
	for k in ["turn", "taken", "number"]:
		if not (st[k] is int or st[k] is float):
			return false
	if int(st["turn"]) < 0 or int(st["turn"]) > 1 or not str(st["phase"]) in ["draw", "discard", "over"]:
		return false
	if int(st["taken"]) < -1 or int(st["taken"]) > 51:
		return false
	var h0: Variant = _ints(st["hands"][0], 0, 51)
	var h1: Variant = _ints(st["hands"][1], 0, 51)
	var stock: Variant = _ints(st["stock"], 0, 51)
	var disc: Variant = _ints(st["discard"], 0, 51)
	if h0 == null or h1 == null or stock == null or disc == null:
		return false
	var seen := {}
	for group in [h0, h1, stock, disc]:
		for c in group:
			if seen.has(c):
				return false
			seen[c] = true
	if seen.size() != 52:
		return false
	var turn := int(st["turn"])
	var need := [HAND, HAND]
	if str(st["phase"]) == "discard":
		need[turn] = HAND + 1
	return (h0 as Array).size() == need[0] and (h1 as Array).size() == need[1]


# ── match scoring ───────────────────────────────────────────────────────────
## Adds a finished hand's points to the winner. Returns [you, computer].
static func add_score(scores: Array, result: Dictionary) -> Array:
	var out := [int(scores[0]), int(scores[1])]
	var w := int(result.get("winner", -1))
	if w >= 0:
		out[w] += int(result.get("points", 0))
	return out


static func match_winner(scores: Array) -> int:
	for who in 2:
		if int(scores[who]) >= TARGET:
			return who
	return -1
