extends RefCounted
## Pyramid solitaire rules, pure and testable. Cards are 0..51: suit = c / 13 (0 clubs,
## 1 diamonds, 2 hearts, 3 spades), rank = c % 13 (0 = Ace .. 12 = King); value = rank + 1.
## A state is a Dictionary:
##   pyr      28 ints, row r has r+1 cards, index = r*(r+1)/2 + k; -1 once removed
##   stock    cards still face down (the last one is the next to turn)
##   waste    cards turned over (the last one is the top and may be played)
##   passes   passes through the stock still available, counting the current one (3 at the start)
## Locations ("loc") are ints: 0..27 for the pyramid, WASTE (28) for the top waste card.
## Moves are Dictionaries: {kind: "pair", a, b} | {kind: "king", a} | {kind: "draw"} | {kind: "recycle"}.
## Functions return NEW states.

const ROWS := 7
const PYR := 28
const WASTE := 28
const TARGET := 13
const START_PASSES := 3
const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["C", "D", "H", "S"]
const RANK_WORD := {0: "ace", 10: "jack", 11: "queen", 12: "king"}


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


static func value(c: int) -> int:
	return c % 13 + 1


static func row_of(idx: int) -> int:
	var r := 0
	while (r + 1) * (r + 2) / 2 <= idx:
		r += 1
	return r


static func idx_of(r: int, k: int) -> int:
	return r * (r + 1) / 2 + k


static func col_of(idx: int) -> int:
	var r := row_of(idx)
	return idx - r * (r + 1) / 2


## The two pyramid cards that overlap this one, or [] on the bottom row.
static func children(idx: int) -> Array:
	var r := row_of(idx)
	if r >= ROWS - 1:
		return []
	var k := idx - r * (r + 1) / 2
	return [idx_of(r + 1, k), idx_of(r + 1, k + 1)]


## A deal from a number: the same number always gives the same layout.
static func deal(number: int) -> Dictionary:
	var rng := RandomNumberGenerator.new()
	rng.seed = number * 2654435761 + 12345
	var deck: Array = []
	for c in 52:
		deck.append(c)
	for i in range(51, 0, -1):
		var j := rng.randi_range(0, i)
		var t = deck[i]
		deck[i] = deck[j]
		deck[j] = t
	return {"pyr": deck.slice(0, PYR), "stock": deck.slice(PYR), "waste": [], "passes": START_PASSES}


static func copy(st: Dictionary) -> Dictionary:
	return {"pyr": (st["pyr"] as Array).duplicate(), "stock": (st["stock"] as Array).duplicate(),
		"waste": (st["waste"] as Array).duplicate(), "passes": st["passes"]}


static func pyramid_left(st: Dictionary) -> int:
	var n := 0
	for c in st["pyr"]:
		if c != -1:
			n += 1
	return n


static func won(st: Dictionary) -> bool:
	return pyramid_left(st) == 0


static func card_at(st: Dictionary, loc: int) -> int:
	if loc == WASTE:
		var w: Array = st["waste"]
		return -1 if w.is_empty() else w[w.size() - 1]
	if loc < 0 or loc >= PYR:
		return -1
	return st["pyr"][loc]


## True if the card at `loc` is in play: nothing overlaps it (pyramid) or it is the top of the waste.
static func exposed(st: Dictionary, loc: int) -> bool:
	if card_at(st, loc) == -1:
		return false
	if loc == WASTE:
		return true
	for ch in children(loc):
		if st["pyr"][ch] != -1:
			return false
	return true


static func exposed_locs(st: Dictionary) -> Array:
	var out: Array = []
	for i in PYR:
		if exposed(st, i):
			out.append(i)
	if exposed(st, WASTE):
		out.append(WASTE)
	return out


static func can_pair(st: Dictionary, a: int, b: int) -> bool:
	if a == b or not exposed(st, a) or not exposed(st, b):
		return false
	return value(card_at(st, a)) + value(card_at(st, b)) == TARGET


static func can_king(st: Dictionary, a: int) -> bool:
	return exposed(st, a) and value(card_at(st, a)) == TARGET


static func can_draw(st: Dictionary) -> bool:
	return not (st["stock"] as Array).is_empty()


static func can_recycle(st: Dictionary) -> bool:
	return (st["stock"] as Array).is_empty() and not (st["waste"] as Array).is_empty() and int(st["passes"]) > 1


static func can_move(st: Dictionary, m: Dictionary) -> bool:
	match m.get("kind", ""):
		"pair":
			return can_pair(st, m["a"], m["b"])
		"king":
			return can_king(st, m["a"])
		"draw":
			return can_draw(st)
		"recycle":
			return can_recycle(st)
	return false


static func _remove(st: Dictionary, loc: int) -> void:
	if loc == WASTE:
		(st["waste"] as Array).pop_back()
	else:
		st["pyr"][loc] = -1


static func apply(st: Dictionary, m: Dictionary) -> Dictionary:
	var out := copy(st)
	match m["kind"]:
		"pair":
			_remove(out, m["a"])
			_remove(out, m["b"])
		"king":
			_remove(out, m["a"])
		"draw":
			(out["waste"] as Array).append((out["stock"] as Array).pop_back())
		"recycle":
			var w: Array = out["waste"]
			w.reverse()
			out["stock"] = w
			out["waste"] = []
			out["passes"] = int(out["passes"]) - 1
	return out


## Every way to remove cards right now (kings alone, then pairs), without draws.
static func removal_moves(st: Dictionary) -> Array:
	var out: Array = []
	var locs := exposed_locs(st)
	for a in locs:
		if can_king(st, a):
			out.append({"kind": "king", "a": a})
	for i in locs.size():
		for j in range(i + 1, locs.size()):
			if can_pair(st, locs[i], locs[j]):
				out.append({"kind": "pair", "a": locs[i], "b": locs[j]})
	return out


## Every legal move: removals first, then turning a card, then a recycle.
static func legal_moves(st: Dictionary) -> Array:
	var out := removal_moves(st)
	if can_draw(st):
		out.append({"kind": "draw"})
	if can_recycle(st):
		out.append({"kind": "recycle"})
	return out


## No removal, nothing left to turn and no pass left.
static func stuck(st: Dictionary) -> bool:
	return not won(st) and legal_moves(st).is_empty()


## Pyramid cards that a removal frees (exposed after, not exposed before).
static func uncovered(st: Dictionary, m: Dictionary) -> int:
	var after := apply(st, m)
	var n := 0
	for i in PYR:
		if exposed(after, i) and not exposed(st, i):
			n += 1
	return n


## How good a move looks for a hint: uncovering pyramid cards first, pyramid pairs over waste.
static func score(st: Dictionary, m: Dictionary) -> int:
	match m["kind"]:
		"draw":
			return -10
		"recycle":
			return -20
	var s := uncovered(st, m) * 10
	if m["kind"] == "pair" and m["a"] != WASTE and m["b"] != WASTE:
		s += 3
	if m["kind"] == "king":
		s += 2
	return s


## The move a hint points at: the best removal, else a turn of the stock, else {}.
static func best_move(st: Dictionary) -> Dictionary:
	var best: Dictionary = {}
	var best_s := -1000
	for m in legal_moves(st):
		var s := score(st, m)
		if s > best_s:
			best_s = s
			best = m
	return best


static func key(st: Dictionary) -> String:
	return ",".join((st["pyr"] as Array).map(func(x): return str(x))) + "|" + ",".join((st["stock"] as Array).map(func(x): return str(x))) \
		+ "|" + ",".join((st["waste"] as Array).map(func(x): return str(x))) + "|" + str(st["passes"])


## Depth-first search for a winning line, removals first. Returns the moves, or [] if the
## budget ran out or the deal cannot be won.
static func solve(start: Dictionary, budget: int = 30000) -> Array:
	var ctx := {"seen": {}, "steps": 0, "budget": budget}
	var path: Array = []
	if _dfs(start, path, ctx):
		return path
	return []


static func _dfs(st: Dictionary, path: Array, ctx: Dictionary) -> bool:
	if won(st):
		return true
	if ctx["steps"] >= ctx["budget"]:
		return false
	var k := key(st)
	if ctx["seen"].has(k):
		return false
	ctx["seen"][k] = true
	ctx["steps"] += 1
	var moves := legal_moves(st)
	var scored: Array = []
	for m in moves:
		scored.append([score(st, m), m])
	scored.sort_custom(func(x, y): return x[0] > y[0])
	for pair in scored:
		path.append(pair[1])
		if _dfs(apply(st, pair[1]), path, ctx):
			return true
		path.pop_back()
	return false


## The state after every stock card has been turned and the last pass is in use.
static func exhaust(st: Dictionary) -> Dictionary:
	var out := copy(st)
	var stock: Array = out["stock"]
	var waste: Array = out["waste"]
	while not stock.is_empty():
		waste.append(stock.pop_back())
	out["passes"] = 1
	return out


## True if a state is well formed: 28 pyramid slots, distinct cards 0..51, 1..3 passes.
static func valid(st: Variant) -> bool:
	if not (st is Dictionary) or not st.has("pyr") or not st.has("stock") or not st.has("waste") or not st.has("passes"):
		return false
	if not (st["pyr"] is Array) or st["pyr"].size() != PYR or not (st["stock"] is Array) or not (st["waste"] is Array):
		return false
	var p = st["passes"]
	if not (p is int or p is float) or float(p) != float(int(p)) or int(p) < 1 or int(p) > START_PASSES:
		return false
	var seen := {}
	var all: Array = []
	all.append_array(st["pyr"])
	all.append_array(st["stock"])
	all.append_array(st["waste"])
	for c in all:
		if not (c is int or c is float) or float(c) != float(int(c)):
			return false
		var ci := int(c)
		if ci == -1:
			continue
		if ci < 0 or ci > 51 or seen.has(ci):
			return false
		seen[ci] = true
	for c in st["stock"]:
		if int(c) == -1:
			return false
	for c in st["waste"]:
		if int(c) == -1:
			return false
	return true


## Same state with every number as an int (JSON loads numbers as floats).
static func normalised(st: Dictionary) -> Dictionary:
	var f := func(x): return int(x)
	return {"pyr": (st["pyr"] as Array).map(f), "stock": (st["stock"] as Array).map(f),
		"waste": (st["waste"] as Array).map(f), "passes": int(st["passes"])}


## The first deal number from `from` whose exhausted stock leaves no removal (QA and tests).
static func stuck_deal(from: int = 1) -> int:
	for n in range(from, from + 5000):
		if stuck(exhaust(deal(n))):
			return n
	return -1
