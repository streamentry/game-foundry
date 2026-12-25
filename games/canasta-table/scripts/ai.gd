extends RefCounted
## The computer opponent and the hints: simple, readable and legal. A plan is a list of
## actions {cards, rank} applied in order through R.try_meld. The computer takes the pile
## whenever it may and can still open, melds everything it can, and discards the card it
## needs least. It plays from its own hand and what is visible; it never reads yours.
## Hints use the same planner for you and put the reason in one plain sentence.

const R = preload("res://scripts/rules.gd")


# ── planning ────────────────────────────────────────────────────────────────
## Applies actions in order. {ok, state}; ok is false when one of them is refused.
static func apply_plan(st: Dictionary, who: int, plan: Array) -> Dictionary:
	var cur := st
	for a in plan:
		var res := R.try_meld(cur, who, a["cards"], int(a["rank"]))
		if not res["ok"]:
			return {"ok": false, "state": cur}
		cur = res["state"]
	return {"ok": true, "state": cur}


## Everything meldable now, in a sensible order: naturals onto groups, new groups of
## three or more, a pair with one wild card, then wild cards that finish a canasta.
static func _greedy(st: Dictionary, who: int) -> Array:
	var hand: Array = st["hands"][who]
	var sizes := {}
	for m in st["melds"][who]:
		sizes[int(m["rank"])] = [(m["cards"] as Array).size(), R.wild_count(m["cards"])]
	var by_rank := {}
	for c in hand:
		if not R.is_wild(c) and R.meldable(R.rank(c)):
			var r := R.rank(c)
			if not by_rank.has(r):
				by_rank[r] = []
			(by_rank[r] as Array).append(c)
	var wilds: Array = R.wilds_of(hand)
	wilds.sort_custom(func(a: int, b: int) -> bool: return R.points(a) < R.points(b) or (R.points(a) == R.points(b) and a < b))
	var actions: Array = []
	var ranks: Array = by_rank.keys()
	ranks.sort()
	for r in ranks:
		var cs: Array = by_rank[r]
		if sizes.has(r):
			actions.append({"cards": cs.duplicate(), "rank": r})
			sizes[r][0] += cs.size()
		elif cs.size() >= 3:
			actions.append({"cards": cs.duplicate(), "rank": r})
			sizes[r] = [cs.size(), 0]
		elif cs.size() == 2 and not wilds.is_empty():
			var w: int = wilds.pop_front()
			actions.append({"cards": cs + [w], "rank": r})
			sizes[r] = [3, 1]
	var open_ranks: Array = sizes.keys()
	open_ranks.sort_custom(func(a: int, b: int) -> bool: return sizes[a][0] > sizes[b][0] or (sizes[a][0] == sizes[b][0] and a < b))
	if R.is_foot(st) and not R.has_clean(st, who):
		open_ranks.erase(_clean_hope(open_ranks, sizes))
	for r in open_ranks:
		var s: Array = sizes[r]
		var need: int = R.CANASTA - int(s[0])
		if need > 0 and need <= wilds.size() and int(s[1]) + need <= R.MAX_WILDS:
			var add: Array = wilds.slice(0, need)
			wilds = wilds.slice(need)
			actions.append({"cards": add, "rank": r})
			s[0] += need
			s[1] += need
	return actions


## Going out in Hand and Foot needs a clean canasta, so the longest group without wild
## cards is left alone until there is one. -1 when a clean canasta is already being laid
## or no group is clean.
static func _clean_hope(ranks: Array, sizes: Dictionary) -> int:
	for r in ranks:
		if int(sizes[r][1]) == 0:
			return -1 if int(sizes[r][0]) >= R.CANASTA else r
	return -1


## Lays everything sensible, again after a foot is picked up. {state, laid}.
static func lay_all(st: Dictionary, who: int) -> Dictionary:
	var cur := st
	var laid := false
	for _i in 4:
		if cur["phase"] != "play" or cur["turn"] != who:
			break
		var plan := plan_melds(cur, who)
		var res := apply_plan(cur, who, plan)
		if plan.is_empty() or not res["ok"]:
			break
		var had_foot := R.foot_waiting(cur, who)
		cur = res["state"]
		laid = true
		if had_foot == R.foot_waiting(cur, who):
			break
	return {"state": cur, "laid": laid}


## The melds to lay this turn so that the turn can end legally (opening minimum met,
## two cards kept until a canasta). Empty when there is nothing sensible to lay.
static func plan_melds(st: Dictionary, who: int) -> Array:
	var actions := _greedy(st, who)
	while not actions.is_empty():
		var res := apply_plan(st, who, actions)
		if res["ok"] and R.opening_ok(res["state"]):
			return actions
		actions.pop_back()
	return []


# ── the computer's turn ─────────────────────────────────────────────────────
## {from: "pile"|"stock"}: take the pile whenever it is legal and, if the seat still has
## to open, the melds reach the minimum.
static func choose_draw(st: Dictionary, who: int) -> Dictionary:
	if R.can_take(st, who):
		var t := R.take_pile(st, who)
		if t["ok"]:
			var s2: Dictionary = t["state"]
			var res := apply_plan(s2, who, plan_melds(s2, who))
			if res["ok"] and R.opening_ok(res["state"]):
				return {"from": "pile"}
	if (st["stock"] as Array).is_empty():
		return {"from": "pile"}
	return {"from": "stock"}


## How much the seat wants to keep a card (lower is thrown first).
static func keep_value(st: Dictionary, who: int, c: int) -> int:
	if R.is_wild(c):
		return 500
	if R.is_black3(c):
		return -60
	var hand: Array = st["hands"][who]
	var r := R.rank(c)
	var same := 0
	for h in hand:
		if not R.is_wild(h) and R.rank(h) == r:
			same += 1
	var v := 20 + 45 * (same - 1) - R.points(c) / 2
	if R.find_meld(st, who, r) >= 0:
		v += 150
	if R.find_meld(st, 1 - who, r) >= 0 and not R.pile_has_wild(st):
		v += 70  # throwing a rank the other seat can add to hands them the pile
	return v


static func choose_discard(st: Dictionary, who: int) -> int:
	var pick := -1
	var low := 1 << 30
	for c in st["hands"][who]:
		if not R.can_discard(st, who, c):
			continue
		var v := keep_value(st, who, c)
		if v < low or (v == low and c < pick):
			low = v
			pick = c
	return pick


# ── hints ───────────────────────────────────────────────────────────────────
static func _list(cards: Array) -> String:
	if cards.is_empty():
		return "no cards"
	var r := R.rank(cards[0])
	var all_same := true
	for c in cards:
		if R.is_wild(c) or R.rank(c) != r:
			all_same = false
	if all_same and not R.is_joker(cards[0]):
		return "%d %s" % [cards.size(), R.RANK_PLURAL[r]]
	return "%d cards" % cards.size()


## Which pile to draw from, the cards that go with the top card, and why.
static func hint_draw(st: Dictionary, who: int) -> Dictionary:
	var pile: Array = st["discard"]
	var opt := R.pile_options(st, who)
	if pile.is_empty():
		return {"from": "stock", "cards": [], "why": "The pile is empty. Draw from the stock."}
	var top: int = pile.back()
	if opt["ok"]:
		var t := R.take_pile(st, who)
		if t["ok"]:
			var s2: Dictionary = t["state"]
			var res := apply_plan(s2, who, plan_melds(s2, who))
			if res["ok"] and R.opening_ok(res["state"]):
				var parts: Array = opt["partners"]
				var how := "fits your %s" % R.RANK_PLURAL[R.rank(top)]
				if not parts.is_empty():
					how = "fits %s" % ("two of your cards" if R.wild_count(parts) == 0 else "a card and a wild card")
				return {"from": "pile", "cards": parts,
					"why": "Take the pile: the %s %s." % [R.name_of(top), how]}
			return {"from": "stock", "cards": [],
				"why": "Taking the pile would not reach the %d-point opening. Draw from the stock." % int(st["open_need"])}
		else:
			return {"from": "stock", "cards": [], "why": "%s Draw from the stock." % t["why"]}
	return {"from": "stock", "cards": [], "why": "%s Draw from the stock." % opt["why"]}


## The next move once you have drawn: a meld, or the discard.
## {kind: "meld"|"discard"|"undo", cards, rank, why}. "undo": no discard is legal.
static func hint_play(st: Dictionary, who: int) -> Dictionary:
	var plan := plan_melds(st, who)
	if not plan.is_empty():
		var a: Dictionary = plan[0]
		var cards: Array = a["cards"]
		var r: int = int(a["rank"])
		var idx := R.find_meld(st, who, r)
		var why := ""
		if idx >= 0:
			var after: int = (st["melds"][who][idx]["cards"] as Array).size() + cards.size()
			why = "Add %s to your %s." % [_list(cards), R.RANK_PLURAL[r]]
			if after >= R.CANASTA and after - cards.size() < R.CANASTA:
				why = "Add %s to your %s: that makes a canasta." % [_list(cards), R.RANK_PLURAL[r]]
		else:
			why = "Meld %s: they score %d points." % [_list(cards), R.sum_points(cards)]
			if int(st["open_need"]) > 0:
				why = "Meld %s: that starts your game, which needs %d points." % [_list(cards), int(st["open_need"])]
		return {"kind": "meld", "cards": cards, "rank": r, "why": why}
	var card := choose_discard(st, who)
	if card < 0:
		return {"kind": "undo", "cards": [], "rank": -1, "why": "%s Nothing more can be laid, so Undo and keep those cards for now." % R.stuck_reason(st)}
	var why := "Discard the %s: you need it least." % R.name_of(card)
	if R.is_black3(card):
		why = "Discard the %s: it cannot be melded and it blocks the pile." % R.name_of(card)
	elif int(st["open_need"]) > 0 and int(st["laid"]) == 0:
		why = "You cannot reach the %d-point opening yet. Discard the %s." % [int(st["open_need"]), R.name_of(card)]
	elif R.find_meld(st, 1 - who, R.rank(card)) >= 0 and not R.pile_has_wild(st):
		why = "Discard the %s: it is the safest you have." % R.name_of(card)
	return {"kind": "discard", "cards": [card], "rank": -1, "why": why}
