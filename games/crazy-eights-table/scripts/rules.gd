extends RefCounted
## Crazy Eights rules, pure and testable (no UI). Cards are 0..51: suit = c / 13
## (0 clubs, 1 diamonds, 2 hearts, 3 spades), rank = c % 13 (0 = Ace .. 12 = King).
## Player 0 is you; 1..n-1 are the computer. A state is a Dictionary of plain ints,
## bools and arrays (JSON friendly): players, hands (one array each), stock, discard
## (top = last), turn, phase ("play", "suit" while you still have to name a suit after
## an 8, "over"), suit (the suit in force, 0..3), drew (cards drawn this turn), passes
## (consecutive passes), draw_one (house rule), reshuffles, result, number, actions (house
## rule: 2 draws two, queen skips, ace reverses), dir (+1 or -1, the direction of play) and
## draw_any (you may draw although you hold a playable card).
## Functions return NEW states; nothing is mutated in place.

const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["C", "D", "H", "S"]
const RANK_WORD := {0: "ace", 10: "jack", 11: "queen", 12: "king"}
const SUIT_WORD := ["clubs", "diamonds", "hearts", "spades"]
const EIGHT := 7
const TARGET := 100
## A hand that has reshuffled the pile this many times is going round in circles: it ends as a blocked table.
const MAX_RESHUFFLES := 6
const MIN_PLAYERS := 2
## Action ranks (house rule "Action cards"): 2 = next player draws two and misses a turn,
## queen = skip the next player, ace = reverse the direction (a skip with two players).
const ACE := 0
const TWO := 1
const QUEEN := 11
const MAX_PLAYERS := 4


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


static func is_eight(c: int) -> bool:
	return rank(c) == EIGHT


## Penalty value of a card left in a hand: 8 is 50, J Q K and 10 are 10, ace is 1,
## the other cards count their number.
static func points(c: int) -> int:
	var r := rank(c)
	if r == EIGHT:
		return 50
	if r >= 9:
		return 10
	return r + 1


static func hand_points(hand: Array) -> int:
	var t := 0
	for c in hand:
		t += points(c)
	return t


static func name_of(c: int) -> String:
	var rn: String = RANK_WORD[rank(c)] if RANK_WORD.has(rank(c)) else str(rank(c) + 1)
	return "%s of %s" % [rn, SUIT_WORD[suit(c)]]


static func hand_size(players: int) -> int:
	return 5 if players == 2 else 7


# ── deal ────────────────────────────────────────────────────────────────────
## A hand from a number and a player count: the same inputs always give the same
## cards. Hand 1 starts with you, then the lead moves round the table. The starter
## card is never an 8 (the first non-8 of the stock is turned over).
static func deal(number: int, players: int = 2, draw_one: bool = false, actions: bool = false, draw_any: bool = false) -> Dictionary:
	var n := clampi(players, MIN_PLAYERS, MAX_PLAYERS)
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 2654435761 + 4242 + n * 977
	var deck: Array = []
	for c in 52:
		deck.append(c)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	var per := hand_size(n)
	var hands: Array = []
	for p in n:
		hands.append(deck.slice(p * per, (p + 1) * per))
	var rest: Array = deck.slice(n * per)
	var start := 0
	while is_eight(rest[start]):
		start += 1
	var top: int = rest[start]
	rest.remove_at(start)
	return {
		"players": n, "hands": hands, "stock": rest, "discard": [top], "turn": (maxi(number, 1) - 1) % n,
		"phase": "play", "suit": suit(top), "drew": 0, "passes": 0, "draw_one": draw_one,
		"reshuffles": 0, "result": {}, "number": number, "actions": actions, "dir": 1, "draw_any": draw_any,
	}


static func copy(st: Dictionary) -> Dictionary:
	var hands: Array = []
	for h in st["hands"]:
		hands.append((h as Array).duplicate())
	return {
		"players": st["players"], "hands": hands, "stock": (st["stock"] as Array).duplicate(),
		"discard": (st["discard"] as Array).duplicate(), "turn": st["turn"], "phase": st["phase"],
		"suit": st["suit"], "drew": st["drew"], "passes": st["passes"], "draw_one": st["draw_one"],
		"reshuffles": st["reshuffles"], "result": (st["result"] as Dictionary).duplicate(true), "number": st["number"],
		"actions": st.get("actions", false) == true, "dir": -1 if int(st.get("dir", 1)) < 0 else 1,
		"draw_any": st.get("draw_any", false) == true,
	}


static func key(st: Dictionary) -> String:
	return JSON.stringify([st["hands"], st["stock"], st["discard"], st["turn"], st["phase"], st["suit"], st["drew"], st["passes"], st.get("dir", 1)])


static func top(st: Dictionary) -> int:
	return (st["discard"] as Array).back()


# ── playing ─────────────────────────────────────────────────────────────────
static func can_play_card(st: Dictionary, c: int) -> bool:
	return is_eight(c) or suit(c) == int(st["suit"]) or rank(c) == rank(top(st))


static func legal_plays(st: Dictionary, who: int) -> Array:
	var out: Array = []
	if st["phase"] != "play" or int(st["turn"]) != who:
		return out
	for c in st["hands"][who]:
		if can_play_card(st, c):
			out.append(c)
	return out


static func can_play(st: Dictionary, who: int, c: int) -> bool:
	return c in legal_plays(st, who)


## You may draw when nothing matches and, with draw_any, also when you would rather keep a
## card back. A draw by choice takes only from the stock: it never reshuffles the pile.
static func can_draw(st: Dictionary, who: int) -> bool:
	if st["phase"] != "play" or int(st["turn"]) != who:
		return false
	if bool(st["draw_one"]) and int(st["drew"]) >= 1:
		return false
	if not legal_plays(st, who).is_empty():
		return st.get("draw_any", false) == true and not (st["stock"] as Array).is_empty()
	return not (st["stock"] as Array).is_empty() or (st["discard"] as Array).size() > 1


## Drawing is the only move: nothing in the hand matches.
static func must_draw(st: Dictionary, who: int) -> bool:
	return can_draw(st, who) and legal_plays(st, who).is_empty()


static func can_pass(st: Dictionary, who: int) -> bool:
	if st["phase"] != "play" or int(st["turn"]) != who:
		return false
	if st.get("draw_any", false) == true and bool(st["draw_one"]) and int(st["drew"]) >= 1:
		return true  # one card drawn: play or pass, whatever it was
	return legal_plays(st, who).is_empty() and not can_draw(st, who)


static func _next(n: Dictionary) -> void:
	var np := int(n["players"])
	n["turn"] = (int(n["turn"]) + int(n.get("dir", 1)) + np) % np
	n["drew"] = 0
	n["phase"] = "play"


## Passes the turn on, or ends the hand as blocked when it has gone round too long.
static func _advance(n: Dictionary) -> Dictionary:
	_next(n)
	if int(n["reshuffles"]) >= MAX_RESHUFFLES:
		return _finish(n, -1, "blocked")
	return n


## Draws the top card of the stock. An empty stock is refilled first by shuffling the
## discard pile (all but its top card), the same way for the same hand number.
static func draw(st: Dictionary, who: int) -> Dictionary:
	if not can_draw(st, who):
		return st
	var n := copy(st)
	_take(n, who)
	n["drew"] = int(n["drew"]) + 1
	return n


## Moves the top stock card into `who`'s hand, refilling an empty stock from the pile
## first (all but its top card, shuffled the same way for the same hand). Returns false
## when there is nothing left to draw. Works on `n` in place (callers pass a copy).
static func _take(n: Dictionary, who: int) -> bool:
	if (n["stock"] as Array).is_empty():
		if (n["discard"] as Array).size() <= 1:
			return false
		var pile: Array = n["discard"]
		var keep: int = pile.back()
		var rest: Array = pile.slice(0, pile.size() - 1)
		var rng := RandomNumberGenerator.new()
		rng.seed = int(n["number"]) * 7919 + int(n["reshuffles"]) * 104729 + 17
		for i in range(rest.size() - 1, 0, -1):
			var j := rng.randi_range(0, i)
			var t = rest[i]
			rest[i] = rest[j]
			rest[j] = t
		n["stock"] = rest
		n["discard"] = [keep]
		n["reshuffles"] = int(n["reshuffles"]) + 1
	var card: int = (n["stock"] as Array).pop_back()
	(n["hands"][who] as Array).append(card)
	return true


## What card `c` does under the house rule "Action cards": "draw2", "skip", "reverse" or "".
## With two players an ace skips, because reversing would change nothing.
static func action_of(st: Dictionary, c: int) -> String:
	if not st.get("actions", false):
		return ""
	match rank(c):
		TWO:
			return "draw2"
		QUEEN:
			return "skip"
		ACE:
			return "reverse" if int(st["players"]) > 2 else "skip"
	return ""


## The player who moves after `who` in the current direction.
static func next_seat(st: Dictionary, who: int) -> int:
	var np := int(st["players"])
	return (who + int(st.get("dir", 1)) + np) % np


## Plays a card. A card other than an 8 sets the suit and passes the turn. An 8 leaves
## the phase at "suit" until `choose_suit` is called (unless it was the last card).
static func play(st: Dictionary, who: int, c: int) -> Dictionary:
	if not can_play(st, who, c):
		return st
	var n := copy(st)
	(n["hands"][who] as Array).erase(c)
	(n["discard"] as Array).append(c)
	n["passes"] = 0
	if (n["hands"][who] as Array).is_empty():
		n["suit"] = suit(c)
		return _finish(n, who, "out")
	if is_eight(c):
		n["phase"] = "suit"
		return n
	n["suit"] = suit(c)
	match action_of(n, c):
		"reverse":
			n["dir"] = -int(n.get("dir", 1))
		"skip":
			_next(n)
		"draw2":
			_next(n)
			for i in 2:
				_take(n, int(n["turn"]))
	return _advance(n)


static func choose_suit(st: Dictionary, who: int, s: int) -> Dictionary:
	if st["phase"] != "suit" or int(st["turn"]) != who or s < 0 or s > 3:
		return st
	var n := copy(st)
	n["suit"] = s
	return _advance(n)


static func pass_turn(st: Dictionary, who: int) -> Dictionary:
	if not can_pass(st, who):
		return st
	var n := copy(st)
	# Only a pass with nothing left to draw counts towards a blocked table.
	n["passes"] = 0 if int(n["drew"]) > 0 else int(n["passes"]) + 1
	if int(n["passes"]) >= int(n["players"]):
		return _finish(n, -1, "blocked")
	return _advance(n)


## Ends the hand. `who` < 0 means a blocked table: the lowest hand wins (fewest cards
## breaks a tie, then the lowest seat). Everyone but the winner adds their hand's
## points to their score.
static func _finish(n: Dictionary, who: int, kind: String) -> Dictionary:
	var pts: Array = []
	for h in n["hands"]:
		pts.append(hand_points(h))
	var winner := who
	if winner < 0:
		winner = 0
		for p in range(1, int(n["players"])):
			var a: Array = n["hands"][p]
			var b: Array = n["hands"][winner]
			if pts[p] < pts[winner] or (pts[p] == pts[winner] and a.size() < b.size()):
				winner = p
	var added: Array = []
	for p in int(n["players"]):
		added.append(0 if p == winner else int(pts[p]))
	n["phase"] = "over"
	n["result"] = {"kind": kind, "winner": winner, "points": pts, "added": added}
	return n


# ── match scoring ───────────────────────────────────────────────────────────
static func add_score(scores: Array, result: Dictionary) -> Array:
	var out: Array = []
	var added: Array = result.get("added", [])
	for p in scores.size():
		out.append(int(scores[p]) + (int(added[p]) if p < added.size() else 0))
	return out


## The match winner, or -1. Playing to 100: once anyone reaches 100 the lowest total
## wins (ties go to the hand's winner, then the lowest seat). One hand only: whoever
## went out.
static func match_winner(scores: Array, single: bool = false, last_winner: int = -1) -> int:
	if single:
		return last_winner
	var hi := 0
	for s in scores:
		hi = maxi(hi, int(s))
	if hi < TARGET:
		return -1
	var best := 0
	for p in range(1, scores.size()):
		var a := int(scores[p])
		var b := int(scores[best])
		if a < b or (a == b and p == last_winner):
			best = p
	return best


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


static func _num(v: Variant) -> bool:
	return (v is int or v is float) and not is_nan(float(v)) and not is_inf(float(v))


static func normalised(st: Dictionary) -> Dictionary:
	var res: Dictionary = st.get("result", {}) if st.get("result") is Dictionary else {}
	var hands: Array = []
	for h in st["hands"]:
		hands.append(_ints(h, 0, 51))
	return {
		"players": int(st["players"]), "hands": hands, "stock": _ints(st["stock"], 0, 51),
		"discard": _ints(st["discard"], 0, 51), "turn": int(st["turn"]), "phase": str(st["phase"]),
		"suit": int(st["suit"]), "drew": int(st["drew"]), "passes": int(st["passes"]),
		"draw_one": st["draw_one"] == true, "reshuffles": int(st["reshuffles"]),
		"result": _norm_result(res), "number": int(st["number"]),
		"actions": st.get("actions", false) == true, "dir": -1 if _num(st.get("dir", 1)) and int(st.get("dir", 1)) < 0 else 1,
		"draw_any": st.get("draw_any", false) == true,
	}


static func _norm_result(res: Dictionary) -> Dictionary:
	if res.is_empty():
		return {}
	var out := {}
	for k in res:
		var v: Variant = res[k]
		if v is Array:
			var arr: Array = []
			for x in v:
				arr.append(int(x) if x is float else x)
			out[k] = arr
		elif v is float:
			out[k] = int(v)
		else:
			out[k] = v
	return out


static func valid(st: Variant) -> bool:
	if not st is Dictionary:
		return false
	for k in ["players", "hands", "stock", "discard", "turn", "phase", "suit", "drew", "passes", "draw_one", "reshuffles", "number"]:
		if not st.has(k):
			return false
	for k in ["players", "turn", "suit", "drew", "passes", "reshuffles", "number"]:
		if not _num(st[k]):
			return false
	if not st["draw_one"] is bool:
		return false
	if st.has("actions") and not st["actions"] is bool:
		return false
	if st.has("dir") and (not _num(st["dir"]) or not int(st["dir"]) in [-1, 1]):
		return false
	var n := int(st["players"])
	if n < MIN_PLAYERS or n > MAX_PLAYERS:
		return false
	if int(st["turn"]) < 0 or int(st["turn"]) >= n or int(st["suit"]) < 0 or int(st["suit"]) > 3:
		return false
	if int(st["drew"]) < 0 or int(st["passes"]) < 0 or int(st["passes"]) > n or int(st["reshuffles"]) < 0:
		return false
	if not str(st["phase"]) in ["play", "suit", "over"]:
		return false
	if not st["hands"] is Array or (st["hands"] as Array).size() != n:
		return false
	var seen := {}
	var groups: Array = []
	for h in st["hands"]:
		var hv: Variant = _ints(h, 0, 51)
		if hv == null:
			return false
		groups.append(hv)
	for key_name in ["stock", "discard"]:
		var gv: Variant = _ints(st[key_name], 0, 51)
		if gv == null:
			return false
		groups.append(gv)
	for g in groups:
		for c in g:
			if seen.has(c):
				return false
			seen[c] = true
	if seen.size() != 52 or (st["discard"] as Array).is_empty():
		return false
	if str(st["phase"]) == "suit" and not is_eight((st["discard"] as Array).back()):
		return false
	if str(st["phase"]) == "over":
		var res: Variant = st.get("result")
		if not res is Dictionary or not _num(res.get("winner")) or int(res["winner"]) < 0 or int(res["winner"]) >= n:
			return false
		if not res.get("points") is Array or not res.get("added") is Array:
			return false
		if (res["points"] as Array).size() != n or (res["added"] as Array).size() != n:
			return false
	return true
