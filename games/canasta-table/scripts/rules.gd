extends RefCounted
## Canasta rules for two players, pure and testable (no UI), in two modes: "classic"
## (108 cards) and "foot" (Hand and Foot, 162 cards). Cards are 0..107: two 52-card decks
## (id % 52: suit = / 13 with 0 clubs, 1 diamonds, 2 hearts, 3 spades; rank = % 13 with
## 0 = Ace .. 12 = King) plus four jokers (104..107, rank 13). Hand and Foot adds a third
## deck (108..159) and two more jokers (160, 161), so a card id means the same in both.
## Wild cards are the twos and the jokers. A state is a Dictionary of plain ints and
## arrays (JSON friendly): hands, reds (red 3s laid aside), melds (per seat a list of
## {rank, cards}), stock, discard (top = last), turn (0 you, 1 computer), phase
## ("draw", "play", "over"), taken (cards taken from the pile this turn), laid (points
## melded this turn), open_need (points this turn's first melds must reach, 0 if open),
## mins (opening minimums for the hand), result, number, mode, and feet (per seat the
## face-down second hand of Hand and Foot, empty once picked up). Functions return NEW states.
##
## House rules are listed in README.md and in the in-game Help: groups are three or
## more of one rank (no sequences); black 3s cannot be melded; a canasta takes no more
## wild cards; no concealed-hand bonus; the hand ends when the stock is gone unless the
## next player has opened and can take the pile.

const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["C", "D", "H", "S"]
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]
const RANK_WORD := ["ace", "two", "three", "four", "five", "six", "seven", "eight", "nine", "ten", "jack", "queen", "king"]
const RANK_PLURAL := ["aces", "twos", "threes", "fours", "fives", "sixes", "sevens", "eights", "nines", "tens", "jacks", "queens", "kings"]
const JOKER_RANK := 13
const JOKER0 := 104
const CARDS := 108
const HAND := 15
const TARGET := 5000
const CANASTA := 7
const NAT_BONUS := 500
const MIX_BONUS := 300
const RED3_EACH := 100
const RED3_ALL := 800
const OUT_BONUS := 100
const MAX_WILDS := 3

const CLASSIC := "classic"
const FOOT := "foot"
const DECK3 := 108  # first card of the third deck
const JOKER_EXTRA := 160
const FOOT_CARDS := 162
const FOOT_HAND := 11
const FOOT_DRAW := 2
const FOOT_TAKE := 7
const FOOT_MINS := [50, 90, 120, 150]
const ROUNDS := 4


# ── cards ───────────────────────────────────────────────────────────────────
static func deck_size(mode: String) -> int:
	return FOOT_CARDS if mode == FOOT else CARDS


static func is_joker(c: int) -> bool:
	return (c >= JOKER0 and c < DECK3) or c >= JOKER_EXTRA


## The card's place in its own 52-card deck (jokers excluded).
static func _base(c: int) -> int:
	return (c - DECK3 if c >= DECK3 else c) % 52


static func suit(c: int) -> int:
	return 4 if is_joker(c) else _base(c) / 13


static func rank(c: int) -> int:
	return JOKER_RANK if is_joker(c) else _base(c) % 13


static func is_wild(c: int) -> bool:
	return is_joker(c) or rank(c) == 1


static func is_red3(c: int) -> bool:
	return rank(c) == 2 and (suit(c) == 1 or suit(c) == 2)


static func is_black3(c: int) -> bool:
	return rank(c) == 2 and (suit(c) == 0 or suit(c) == 3)


## Ranks that can be melded: aces and 4 through king.
static func meldable(r: int) -> bool:
	return r == 0 or (r >= 3 and r <= 12)


static func points(c: int) -> int:
	if is_joker(c):
		return 50
	var r := rank(c)
	if r == 0 or r == 1:
		return 20
	if r == 2:
		return 5
	return 5 if r <= 6 else 10


static func name_of(c: int) -> String:
	if is_joker(c):
		return "joker"
	return "%s of %s" % [RANK_WORD[rank(c)], SUIT_WORD[suit(c)]]


static func short_of(c: int) -> String:
	if is_joker(c):
		return "Joker"
	return "%s%s" % [RANKS[rank(c)], ["♣", "♦", "♥", "♠"][suit(c)]]


static func opening_min(score: int) -> int:
	if score < 0:
		return 15
	if score < 1500:
		return 50
	if score < 3000:
		return 90
	return 120


## The opening minimum in Hand and Foot depends on the round (1 to 4), not the score.
static func round_min(round_no: int) -> int:
	return FOOT_MINS[clampi(round_no, 1, ROUNDS) - 1]


static func sum_points(cards: Array) -> int:
	var t := 0
	for c in cards:
		t += points(c)
	return t


static func wild_count(cards: Array) -> int:
	var n := 0
	for c in cards:
		if is_wild(c):
			n += 1
	return n


static func naturals_of(cards: Array) -> Array:
	return cards.filter(func(c) -> bool: return not is_wild(c))


static func wilds_of(cards: Array) -> Array:
	return cards.filter(func(c) -> bool: return is_wild(c))


# ── state helpers ───────────────────────────────────────────────────────────
static func copy(st: Dictionary) -> Dictionary:
	var melds: Array = []
	for side in st["melds"]:
		var out: Array = []
		for m in side:
			out.append({"rank": m["rank"], "cards": (m["cards"] as Array).duplicate()})
		melds.append(out)
	return {
		"hands": [(st["hands"][0] as Array).duplicate(), (st["hands"][1] as Array).duplicate()],
		"reds": [(st["reds"][0] as Array).duplicate(), (st["reds"][1] as Array).duplicate()],
		"melds": melds,
		"stock": (st["stock"] as Array).duplicate(), "discard": (st["discard"] as Array).duplicate(),
		"turn": st["turn"], "phase": st["phase"], "taken": st["taken"], "laid": st["laid"],
		"open_need": st["open_need"], "mins": (st["mins"] as Array).duplicate(),
		"result": (st["result"] as Dictionary).duplicate(true), "number": st["number"],
		"mode": st.get("mode", CLASSIC), "feet": [foot_of(st, 0).duplicate(), foot_of(st, 1).duplicate()],
	}


static func key(st: Dictionary) -> String:
	return JSON.stringify([st["hands"], st["reds"], st["melds"], st["stock"], st["discard"], st["turn"], st["phase"], st["laid"], st.get("mode", CLASSIC), foot_of(st, 0), foot_of(st, 1)])


static func find_meld(st: Dictionary, who: int, r: int) -> int:
	var side: Array = st["melds"][who]
	for i in side.size():
		if int(side[i]["rank"]) == r:
			return i
	return -1


static func meld_cards(st: Dictionary, who: int) -> Array:
	var out: Array = []
	for m in st["melds"][who]:
		out.append_array(m["cards"])
	return out


static func is_canasta(m: Dictionary) -> bool:
	return (m["cards"] as Array).size() >= CANASTA


static func is_natural_canasta(m: Dictionary) -> bool:
	return is_canasta(m) and wild_count(m["cards"]) == 0


static func canasta_count(st: Dictionary, who: int) -> int:
	var n := 0
	for m in st["melds"][who]:
		if is_canasta(m):
			n += 1
	return n


static func has_canasta(st: Dictionary, who: int) -> bool:
	return canasta_count(st, who) > 0


static func is_foot(st: Dictionary) -> bool:
	return st.get("mode", CLASSIC) == FOOT


## True while the seat's foot still lies face down (never in classic Canasta).
static func foot_waiting(st: Dictionary, who: int) -> bool:
	return not foot_of(st, who).is_empty()


static func foot_of(st: Dictionary, who: int) -> Array:
	return st["feet"][who] if st.has("feet") else []


static func has_clean(st: Dictionary, who: int) -> bool:
	return (st["melds"][who] as Array).any(func(m) -> bool: return is_natural_canasta(m))


static func has_dirty(st: Dictionary, who: int) -> bool:
	return (st["melds"][who] as Array).any(func(m) -> bool: return is_canasta(m) and not is_natural_canasta(m))


## Classic: one canasta. Hand and Foot: the foot picked up, one clean and one dirty canasta.
static func may_go_out(st: Dictionary, who: int) -> bool:
	if is_foot(st):
		return not foot_waiting(st, who) and has_clean(st, who) and has_dirty(st, who)
	return has_canasta(st, who)


static func _out_refusal(st: Dictionary) -> String:
	return "Going out needs a clean and a dirty canasta." if is_foot(st) else "Make a canasta before going out."


static func pile_has_wild(st: Dictionary) -> bool:
	for c in st["discard"]:
		if is_wild(c):
			return true
	return false


## The pile is frozen for a seat when a wild card sits in it, or the seat has not
## melded yet. A frozen pile is taken only with two natural cards from the hand. In Hand
## and Foot that is always the rule.
static func pile_frozen(st: Dictionary, who: int) -> bool:
	return is_foot(st) or pile_has_wild(st) or (st["melds"][who] as Array).is_empty()


# ── deal ────────────────────────────────────────────────────────────────────
## A hand from a number: the same number gives the same cards. Odd numbers start with
## you, even numbers with the computer. Red 3s are laid aside and replaced; the upcard
## is a natural 4 through ace (anything else is slid to the bottom of the stock). In Hand
## and Foot each seat also gets a face-down foot, dealt as it comes (red 3s stay in it
## until it is picked up). The shuffle knows nothing about the seats or the score.
static func deal(number: int, scores: Array = [0, 0], mode: String = CLASSIC, round_no: int = 1) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 2654435761 + 424242
	var deck: Array = []
	for c in deck_size(mode):
		deck.append(c)
	for i in range(deck.size() - 1, 0, -1):
		var j := rng.randi_range(0, i)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	var hands: Array = [[], []]
	var reds: Array = [[], []]
	var feet: Array = [[], []]
	if mode == FOOT:
		for who in 2:
			for _i in FOOT_HAND:
				(feet[who] as Array).append(deck.pop_back())
	for who in 2:
		while (hands[who] as Array).size() < (FOOT_HAND if mode == FOOT else HAND):
			var c: int = deck.pop_back()
			if is_red3(c):
				(reds[who] as Array).append(c)
			else:
				(hands[who] as Array).append(c)
	var up := -1
	while up < 0:
		var c: int = deck.pop_back()
		if is_wild(c) or rank(c) == 2:
			deck.insert(0, c)
		else:
			up = c
	var mins: Array = [opening_min(int(scores[0])), opening_min(int(scores[1]))]
	if mode == FOOT:
		mins = [round_min(round_no), round_min(round_no)]
	return {
		"hands": hands, "reds": reds, "melds": [[], []], "stock": deck, "discard": [up],
		"turn": 0 if number % 2 == 1 else 1, "phase": "draw", "taken": 0, "laid": 0,
		"open_need": mins[0 if number % 2 == 1 else 1], "mins": mins,
		"result": {}, "number": number, "mode": mode, "feet": feet,
	}


static func _ints(a: Variant) -> Array:
	var out: Array = []
	if a is Array:
		for v in a:
			out.append(int(v))
	return out


## Whole numbers inside a saved result become ints again, so scores show no decimals.
static func _whole(v: Variant) -> Variant:
	if v is float:
		return int(v)
	if v is Array:
		return (v as Array).map(func(x) -> Variant: return _whole(x))
	if v is Dictionary:
		var out := {}
		for k in v:
			out[k] = _whole(v[k])
		return out
	return v


## JSON numbers come back as floats: rebuild the state with ints.
static func normalised(st: Dictionary) -> Dictionary:
	var melds: Array = []
	for side in st["melds"]:
		var out: Array = []
		for m in side:
			out.append({"rank": int(m["rank"]), "cards": _ints(m["cards"])})
		melds.append(out)
	var feet: Array = st.get("feet", [[], []])
	return {
		"hands": [_ints(st["hands"][0]), _ints(st["hands"][1])],
		"reds": [_ints(st["reds"][0]), _ints(st["reds"][1])],
		"melds": melds, "stock": _ints(st["stock"]), "discard": _ints(st["discard"]),
		"turn": int(st["turn"]), "phase": str(st["phase"]), "taken": int(st["taken"]), "laid": int(st["laid"]),
		"open_need": int(st["open_need"]), "mins": _ints(st["mins"]),
		"result": _whole(st["result"]), "number": int(st["number"]),
		"mode": str(st.get("mode", CLASSIC)), "feet": [_ints(feet[0]), _ints(feet[1])],
	}


## True when `st` is a well-formed state: every card of its mode exactly once. Saves from
## 1.0.0 have no mode and no feet; they are classic.
static func valid(v: Variant) -> bool:
	if not (v is Dictionary):
		return false
	for k in ["hands", "reds", "melds", "stock", "discard", "turn", "phase", "taken", "laid", "open_need", "mins", "result", "number"]:
		if not v.has(k):
			return false
	var h: Variant = v["hands"]
	var rd: Variant = v["reds"]
	var ml: Variant = v["melds"]
	if not (h is Array and h.size() == 2 and rd is Array and rd.size() == 2 and ml is Array and ml.size() == 2):
		return false
	if not (v["stock"] is Array and v["discard"] is Array and v["mins"] is Array and v["mins"].size() == 2 and v["result"] is Dictionary):
		return false
	if not (v["phase"] is String and v["phase"] in ["draw", "play", "over"]):
		return false
	for k in ["turn", "taken", "laid", "open_need", "number"]:
		if not (v[k] is int or v[k] is float):
			return false
	if int(v["turn"]) < 0 or int(v["turn"]) > 1:
		return false
	var mode: Variant = v.get("mode", CLASSIC)
	var feet: Variant = v.get("feet", [[], []])
	if not (mode is String and mode in [CLASSIC, FOOT] and feet is Array and feet.size() == 2):
		return false
	var total := deck_size(mode)
	var seen := {}
	var all: Array = []
	for side in [h[0], h[1], rd[0], rd[1], v["stock"], v["discard"], feet[0], feet[1]]:
		if not (side is Array):
			return false
		all.append_array(side)
	for side in ml:
		if not (side is Array):
			return false
		for m in side:
			if not (m is Dictionary and m.has("rank") and m.has("cards") and m["cards"] is Array):
				return false
			all.append_array(m["cards"])
	for c in all:
		if not (c is int or c is float) or int(c) < 0 or int(c) >= total or seen.has(int(c)):
			return false
		seen[int(c)] = true
	return seen.size() == total


# ── drawing ─────────────────────────────────────────────────────────────────
static func can_draw(st: Dictionary, who: int) -> bool:
	return st["phase"] == "draw" and st["turn"] == who and not (st["stock"] as Array).is_empty()


## Moves up to `count` cards from the stock to the hand of a state being built. A red 3 is
## laid aside and replaced at once.
## Returns how many cards could not be dealt because the stock ran out.
static func _deal_from_stock(n: Dictionary, who: int, count: int) -> int:
	var left := count
	while left > 0 and not (n["stock"] as Array).is_empty():
		var c: int = (n["stock"] as Array).pop_back()
		if is_red3(c):
			(n["reds"][who] as Array).append(c)
			continue
		(n["hands"][who] as Array).append(c)
		left -= 1
	return left


## Draws from the stock: one card, or two in Hand and Foot. When only red 3s were left there
## is no card to play with, so the hand ends as it does when the stock is gone.
static func draw_stock(st: Dictionary, who: int) -> Dictionary:
	if not can_draw(st, who):
		return st
	var n := copy(st)
	var want := FOOT_DRAW if is_foot(st) else 1
	var short := _deal_from_stock(n, who, want)
	n["phase"] = "play"
	n["taken"] = 0
	if short == want:
		return finish(n, -1, "stock")
	return n


## Picks up the foot of a state being built: it becomes the hand.
static func _pick_foot(n: Dictionary, who: int) -> void:
	var foot: Array = n["feet"][who]
	n["feet"][who] = []
	for c in foot:
		if is_red3(c):
			(n["reds"][who] as Array).append(c)
			_deal_from_stock(n, who, 1)
		else:
			(n["hands"][who] as Array).append(c)


## What the seat may do about the pile. {ok, partners, why}. `partners` are the hand
## cards that go with the top card (empty when the top card joins an existing group).
static func pile_options(st: Dictionary, who: int) -> Dictionary:
	var pile: Array = st["discard"]
	if st["phase"] != "draw" or st["turn"] != who:
		return {"ok": false, "partners": [], "why": "Wait for your turn."}
	if pile.is_empty():
		return {"ok": false, "partners": [], "why": "The pile is empty."}
	var top: int = pile.back()
	if is_wild(top) or is_black3(top):
		return {"ok": false, "partners": [], "why": "A black 3 or a wild card blocks the pile."}
	var r := rank(top)
	var hand: Array = st["hands"][who]
	var frozen := pile_frozen(st, who)
	var nats: Array = hand.filter(func(c) -> bool: return not is_wild(c) and rank(c) == r)
	var wilds: Array = hand.filter(func(c) -> bool: return is_wild(c))
	wilds.sort_custom(func(a: int, b: int) -> bool: return points(a) < points(b) or (points(a) == points(b) and a < b))
	var idx := find_meld(st, who, r)
	if not frozen and idx >= 0:
		return {"ok": true, "partners": [], "why": ""}
	if nats.size() >= 2:
		return {"ok": true, "partners": nats.slice(0, 2), "why": ""}
	if not frozen and nats.size() == 1 and not wilds.is_empty():
		return {"ok": true, "partners": [nats[0], wilds[0]], "why": ""}
	var word: String = RANK_PLURAL[r]
	if is_foot(st):
		return {"ok": false, "partners": [], "why": "You need two natural %s for the pile." % word}
	if frozen:
		return {"ok": false, "partners": [], "why": "The pile is frozen: you need two natural %s." % word}
	return {"ok": false, "partners": [], "why": "You need two cards that match the %s." % RANK_WORD[r]}


static func can_take(st: Dictionary, who: int) -> bool:
	return bool(pile_options(st, who)["ok"]) and bool(take_pile(st, who)["ok"])


## Checks `partners` against the top card and the freeze rules, then returns the
## result of taking the pile: the top card and partners are melded, the rest goes
## to the hand (in Hand and Foot only the top seven cards are taken). {ok, why, state}.
static func take_pile(st: Dictionary, who: int, partners: Array = []) -> Dictionary:
	var opt := pile_options(st, who)
	var pile: Array = st["discard"]
	if pile.is_empty() or st["phase"] != "draw" or st["turn"] != who:
		return {"ok": false, "why": opt["why"], "state": st}
	var top: int = pile.back()
	if is_wild(top) or is_black3(top):
		return {"ok": false, "why": opt["why"], "state": st}
	var use: Array = partners if not partners.is_empty() else opt["partners"]
	if partners.is_empty() and not opt["ok"]:
		return {"ok": false, "why": opt["why"], "state": st}
	var hand: Array = st["hands"][who]
	var r := rank(top)
	var seen := {}
	for c in use:
		if not c in hand or seen.has(c):
			return {"ok": false, "why": "Pick cards from your hand.", "state": st}
		seen[c] = true
		if not is_wild(c) and rank(c) != r:
			return {"ok": false, "why": "Those cards do not match the %s." % RANK_WORD[r], "state": st}
	var frozen := pile_frozen(st, who)
	var nat_n: int = naturals_of(use).size()
	if frozen and (wild_count(use) > 0 or nat_n < 2):
		return {"ok": false, "why": "The pile is frozen: use two natural %s." % RANK_PLURAL[r], "state": st}
	var idx := find_meld(st, who, r)
	if idx < 0 and (use.size() < 2 or nat_n < 1):
		return {"ok": false, "why": "You need two cards that match the %s." % RANK_WORD[r], "state": st}
	var n := copy(st)
	var rest: Array = (n["discard"] as Array).duplicate()
	rest.erase(top)
	var below: Array = []
	if is_foot(st):
		var cut := maxi(rest.size() - (FOOT_TAKE - 1), 0)
		below = rest.slice(0, cut)
		rest = rest.slice(cut)
	var cards: Array = [top] + use
	var res := _merge(n, who, cards, r)
	if not res["ok"]:
		return {"ok": false, "why": res["why"], "state": st}
	n = res["state"]
	n["discard"] = below
	n["taken"] = rest.size() + 1
	(n["hands"][who] as Array).append_array(rest)
	n["phase"] = "play"
	return _after_take(st, n, who)


## Taking the pile must leave a turn that can be finished: two cards to play on with, the
## foot to pick up, or the right to go out.
static func _after_take(before: Dictionary, n: Dictionary, who: int) -> Dictionary:
	var left: int = (n["hands"][who] as Array).size()
	if left >= 2 or (left == 1 and foot_waiting(n, who)):
		return {"ok": true, "why": "", "state": n}
	if not opening_ok(n):
		return {"ok": false, "why": "Open with %d points: you have %d." % [n["open_need"], n["laid"]], "state": before}
	if foot_waiting(n, who):
		_pick_foot(n, who)
		return {"ok": true, "why": "", "state": n}
	if not may_go_out(n, who):
		return {"ok": false, "why": "Taking it would leave you no card to discard.", "state": before}
	return {"ok": true, "why": "", "state": finish(n, who, "out") if left == 0 else n}


# ── melding ─────────────────────────────────────────────────────────────────
## Adds `cards` (already known to be legal in shape) to the seat's group of rank r,
## starting it when there is none. Removes them from the hand when they are there.
static func _merge(st: Dictionary, who: int, cards: Array, r: int) -> Dictionary:
	var n := copy(st)
	var nats := naturals_of(cards)
	var wilds := wilds_of(cards)
	var idx := find_meld(n, who, r)
	if idx >= 0:
		var m: Dictionary = n["melds"][who][idx]
		if is_canasta(m) and not wilds.is_empty():
			return {"ok": false, "why": "A canasta takes no more wild cards.", "state": st}
		if wild_count(m["cards"]) + wilds.size() > MAX_WILDS:
			return {"ok": false, "why": "A group holds at most three wild cards.", "state": st}
		(m["cards"] as Array).append_array(cards)
	else:
		if cards.size() < 3:
			return {"ok": false, "why": "A new group needs three cards.", "state": st}
		if nats.size() < 2:
			return {"ok": false, "why": "A new group needs two natural cards.", "state": st}
		if wilds.size() > MAX_WILDS:
			return {"ok": false, "why": "A group holds at most three wild cards.", "state": st}
		(n["melds"][who] as Array).append({"rank": r, "cards": cards.duplicate()})
	for c in cards:
		(n["hands"][who] as Array).erase(c)
	n["laid"] = int(n["laid"]) + sum_points(cards)
	return {"ok": true, "why": "", "state": n}


## Melds `cards` from the hand: onto the group of their rank, or as a new group.
## Wild cards alone need `rank_hint` (the group they join). {ok, why, state}.
static func try_meld(st: Dictionary, who: int, cards: Array, rank_hint: int = -1) -> Dictionary:
	var fail := func(why: String) -> Dictionary: return {"ok": false, "why": why, "state": st}
	if st["phase"] != "play" or st["turn"] != who:
		return fail.call("Draw a card first.")
	if cards.is_empty():
		return fail.call("Lift the cards to meld first.")
	var hand: Array = st["hands"][who]
	var seen := {}
	for c in cards:
		if not c in hand or seen.has(c):
			return fail.call("Pick cards from your hand.")
		seen[c] = true
	var nats := naturals_of(cards)
	var r := rank_hint
	if not nats.is_empty():
		r = rank(nats[0])
		for c in nats:
			if rank(c) != r:
				return fail.call("A group is one rank only.")
		if rank_hint >= 0 and rank_hint != r:
			return fail.call("Those cards do not match that group.")
	if r < 0:
		return fail.call("Tap a group to add wild cards to it.")
	if not meldable(r):
		return fail.call("Threes cannot be melded.")
	var res := _merge(st, who, cards, r)
	if not res["ok"]:
		return res
	var n: Dictionary = res["state"]
	var left: int = (n["hands"][who] as Array).size()
	if foot_waiting(n, who):
		if left == 0 and not opening_ok(n):
			return fail.call("Open with %d points: you have %d." % [n["open_need"], n["laid"]])
		if left == 0:
			_pick_foot(n, who)
		return {"ok": true, "why": "", "state": n}
	var out := may_go_out(n, who)
	if left == 0 and not out:
		return fail.call(_out_refusal(n))
	if left < 2 and not out:
		return fail.call("Keep two cards until you may go out." if is_foot(n) else "Keep two cards until you have a canasta.")
	if left == 0 and not opening_ok(n):
		return fail.call("Open with %d points: you have %d." % [n["open_need"], n["laid"]])
	if left == 0:
		return {"ok": true, "why": "", "state": finish(n, who, "out")}
	return {"ok": true, "why": "", "state": n}


## The first melds of a turn must reach the opening minimum when the seat had none.
static func opening_ok(st: Dictionary) -> bool:
	return int(st["open_need"]) == 0 or int(st["laid"]) == 0 or int(st["laid"]) >= int(st["open_need"])


static func can_discard(st: Dictionary, who: int, card: int) -> bool:
	if st["phase"] != "play" or st["turn"] != who or not card in st["hands"][who]:
		return false
	if not opening_ok(st):
		return false
	return (st["hands"][who] as Array).size() > 1 or foot_waiting(st, who) or may_go_out(st, who)


## Why no card at all can be discarded now, for a hint.
static func stuck_reason(st: Dictionary) -> String:
	if not opening_ok(st):
		return "You need %d points to open and have laid %d." % [st["open_need"], st["laid"]]
	return _out_refusal(st)


static func discard_refusal(st: Dictionary, who: int, card: int) -> String:
	if st["phase"] != "play" or st["turn"] != who or not card in st["hands"][who]:
		return "Draw a card first."
	if not opening_ok(st):
		return "Open with %d points: you have %d." % [st["open_need"], st["laid"]]
	if not can_discard(st, who, card):
		return _out_refusal(st)
	return ""


## Discards `card` and passes the turn, or goes out when it was the last card. The last
## card of a Hand and Foot hand picks up the foot for the next turn instead.
static func discard(st: Dictionary, who: int, card: int) -> Dictionary:
	if not can_discard(st, who, card):
		return st
	var n := copy(st)
	(n["hands"][who] as Array).erase(card)
	(n["discard"] as Array).append(card)
	if (n["hands"][who] as Array).is_empty():
		if not foot_waiting(n, who):
			return finish(n, who, "out")
		_pick_foot(n, who)
	return _begin_turn(n, 1 - who)


static func _begin_turn(st: Dictionary, who: int) -> Dictionary:
	st["turn"] = who
	st["phase"] = "draw"
	st["taken"] = 0
	st["laid"] = 0
	st["open_need"] = int(st["mins"][who]) if (st["melds"][who] as Array).is_empty() else 0
	# With the stock gone the hand goes on only for a seat that has opened and may take the pile.
	if (st["stock"] as Array).is_empty() and (int(st["open_need"]) > 0 or not can_take(st, who)):
		return finish(st, -1, "stock")
	return st


# ── scoring ─────────────────────────────────────────────────────────────────
static func red_bonus(st: Dictionary, who: int) -> int:
	var n: int = (st["reds"][who] as Array).size()
	var v: int = RED3_ALL if n == 4 and not is_foot(st) else n * RED3_EACH
	return v if not (st["melds"][who] as Array).is_empty() else -v


static func score_side(st: Dictionary, who: int, went_out: bool) -> Dictionary:
	var melds := 0
	var bonus := 0
	for m in st["melds"][who]:
		melds += sum_points(m["cards"])
		if is_canasta(m):
			bonus += NAT_BONUS if is_natural_canasta(m) else MIX_BONUS
	var reds := red_bonus(st, who)
	var out := OUT_BONUS if went_out else 0
	var hand := -sum_points(st["hands"][who]) - sum_points(foot_of(st, who))
	return {"melds": melds, "canastas": bonus, "reds": reds, "out": out, "hand": hand,
		"total": melds + bonus + reds + out + hand}


## Ends the hand. kind "out" (who went out) or "stock" (stock gone, nobody out).
static func finish(st: Dictionary, who: int, kind: String) -> Dictionary:
	var n := copy(st)
	var a := score_side(n, 0, kind == "out" and who == 0)
	var b := score_side(n, 1, kind == "out" and who == 1)
	var winner := -1
	if a["total"] > b["total"]:
		winner = 0
	elif b["total"] > a["total"]:
		winner = 1
	n["phase"] = "over"
	n["result"] = {"kind": kind, "out": who if kind == "out" else -1, "winner": winner,
		"sides": [a, b], "points": [a["total"], b["total"]]}
	return n


static func add_score(scores: Array, result: Dictionary) -> Array:
	var p: Array = result.get("points", [0, 0])
	return [int(scores[0]) + int(p[0]), int(scores[1]) + int(p[1])]


## Hand and Foot: 0 or 1 for the higher score, 2 for a tie, -1 until round four is over.
static func rounds_winner(scores: Array, round_no: int) -> int:
	if round_no < ROUNDS:
		return -1
	if int(scores[0]) == int(scores[1]):
		return 2
	return 0 if int(scores[0]) > int(scores[1]) else 1


## 0 or 1 when that seat has reached the target and leads; -1 while the game goes on.
static func match_winner(scores: Array, target: int = TARGET) -> int:
	var a := int(scores[0])
	var b := int(scores[1])
	if a < target and b < target:
		return -1
	if a == b:
		return -1
	return 0 if a > b else 1
