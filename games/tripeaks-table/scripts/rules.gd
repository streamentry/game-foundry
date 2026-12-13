extends RefCounted
## TriPeaks rules, pure and testable. Cards are 0..51: suit = c / 13 (0 clubs,
## 1 diamonds, 2 hearts, 3 spades), rank = c % 13 (0 = Ace .. 12 = King).
## A state is a Dictionary:
##   tab   28 ints, one per peak position (see X2), card id or -1 once cleared
##   stock array of card ids, the next card to turn is the LAST element
##   waste array of card ids, the pile card is the LAST element
##   run   int, tableau cards played in a row since the stock was last turned
## Functions return NEW states; they never change their argument.
## Moves are Dictionaries {t: "play", i: position} or {t: "draw"}.

const TAB := 28
const STOCK_START := 23  # 28 + 23 + 1 pile card = 52
const FULL_MASK := (1 << 28) - 1
const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["C", "D", "H", "S"]
const RANK_WORD := {0: "ace", 10: "jack", 11: "queen", 12: "king"}
## Row of each position (rows of 3, 6, 9 and 10 cards, top to bottom).
const ROW_OF := [0, 0, 0, 1, 1, 1, 1, 1, 1, 2, 2, 2, 2, 2, 2, 2, 2, 2, 3, 3, 3, 3, 3, 3, 3, 3, 3, 3]
## Horizontal place of each position in half card steps: the bottom row is 0, 2 .. 18.
const X2 := [3, 9, 15, 2, 4, 8, 10, 14, 16, 1, 3, 5, 7, 9, 11, 13, 15, 17, 0, 2, 4, 6, 8, 10, 12, 14, 16, 18]

static var _covers: Array = []
static var _parents: Array = []
static var _cover_masks: Array = []


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


static func is_red(c: int) -> bool:
	var s := c / 13
	return s == 1 or s == 2


static func _build() -> void:
	if not _covers.is_empty():
		return
	for i in TAB:
		var cov: Array = []
		if ROW_OF[i] < 3:
			for j in TAB:
				if ROW_OF[j] == ROW_OF[i] + 1 and absi(X2[j] - X2[i]) == 1:
					cov.append(j)
		_covers.append(cov)
		_parents.append([])
		var m := 0
		for j in cov:
			m |= 1 << j
		_cover_masks.append(m)
	for i in TAB:
		for j in _covers[i]:
			(_parents[j] as Array).append(i)


## The two positions that sit on top of position i (empty for the bottom row).
static func covers(i: int) -> Array:
	_build()
	return _covers[i]


## The positions that position i helps to cover.
static func parents(i: int) -> Array:
	_build()
	return _parents[i]


static func cover_mask(i: int) -> int:
	_build()
	return _cover_masks[i]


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
	var tab: Array = deck.slice(0, TAB)
	var waste: Array = [deck[TAB]]
	var stock: Array = deck.slice(TAB + 1)
	return {"tab": tab, "stock": stock, "waste": waste, "run": 0}


static func copy(st: Dictionary) -> Dictionary:
	return {"tab": (st["tab"] as Array).duplicate(), "stock": (st["stock"] as Array).duplicate(),
		"waste": (st["waste"] as Array).duplicate(), "run": int(st["run"])}


static func cleared(st: Dictionary) -> int:
	var n := 0
	for c in st["tab"]:
		if c == -1:
			n += 1
	return n


static func won(st: Dictionary) -> bool:
	return cleared(st) == TAB


static func top(st: Dictionary) -> int:
	var w: Array = st["waste"]
	return -1 if w.is_empty() else w[w.size() - 1]


## Ranks one apart count as neighbours; the Ace and the King wrap around.
static func adjacent(a: int, b: int) -> bool:
	if a < 0 or b < 0:
		return false
	var d := absi(rank(a) - rank(b))
	return d == 1 or d == 12


## True when no card still lies on top of position i and it holds a card.
static func exposed(st: Dictionary, i: int) -> bool:
	var tab: Array = st["tab"]
	if tab[i] == -1:
		return false
	for j in covers(i):
		if tab[j] != -1:
			return false
	return true


static func can_play(st: Dictionary, i: int) -> bool:
	return exposed(st, i) and adjacent(st["tab"][i], top(st))


## How many face-down cards turn face up when position i is cleared.
static func uncovers(st: Dictionary, i: int) -> int:
	var tab: Array = st["tab"]
	var n := 0
	for p in parents(i):
		if tab[p] == -1:
			continue
		var open := true
		for j in covers(p):
			if j != i and tab[j] != -1:
				open = false
		if open:
			n += 1
	return n


static func can_draw(st: Dictionary) -> bool:
	return not (st["stock"] as Array).is_empty()


static func apply(st: Dictionary, m: Dictionary) -> Dictionary:
	var nx := copy(st)
	if m["t"] == "draw":
		var stock: Array = nx["stock"]
		(nx["waste"] as Array).append(stock.pop_back())
		nx["run"] = 0
	else:
		var i: int = m["i"]
		(nx["waste"] as Array).append(nx["tab"][i])
		nx["tab"][i] = -1
		nx["run"] = int(nx["run"]) + 1
	return nx


static func legal_moves(st: Dictionary) -> Array:
	var out: Array = []
	for i in TAB:
		if can_play(st, i):
			out.append({"t": "play", "i": i})
	if can_draw(st):
		out.append({"t": "draw"})
	return out


static func can_move(st: Dictionary, m: Dictionary) -> bool:
	if m.get("t") == "draw":
		return can_draw(st)
	if m.get("t") == "play" and m.get("i") is int and m["i"] >= 0 and m["i"] < TAB:
		return can_play(st, m["i"])
	return false


## Nothing left to do: the stock is empty and no open card fits the pile card.
static func stuck(st: Dictionary) -> bool:
	if won(st) or can_draw(st):
		return false
	for i in TAB:
		if can_play(st, i):
			return false
	return true


static func key(st: Dictionary) -> String:
	return "%s|%s|%s|%d" % [st["tab"], st["stock"], st["waste"], st["run"]]


## The playable card a hint should point at: the one that uncovers the most cards,
## then the one that leaves the most follow-up plays. Returns -1 if none fits.
static func best_play(st: Dictionary) -> int:
	var best := -1
	var best_score := -1
	for i in TAB:
		if not can_play(st, i):
			continue
		var follow := 0
		var nx := apply(st, {"t": "play", "i": i})
		for j in TAB:
			if can_play(nx, j):
				follow += 1
		var score := uncovers(st, i) * 10 + follow
		if score > best_score:
			best_score = score
			best = i
	return best


## Depth-first search for a line that clears the table. Returns the moves, or an
## empty array if none was found within max_nodes states (not the same as "unsolvable").
static func solve(st: Dictionary, max_nodes: int = 60000) -> Array:
	_build()
	var mask := 0
	for i in TAB:
		if st["tab"][i] == -1:
			mask |= 1 << i
	var draws: Array = (st["stock"] as Array).duplicate()
	draws.reverse()
	var ctx := {"tab": st["tab"], "draws": draws, "seen": {}, "nodes": 0, "max": max_nodes, "path": []}
	if _dfs(ctx, mask, 0, top(st)):
		return ctx["path"]
	return []


static func _dfs(ctx: Dictionary, mask: int, si: int, pile: int) -> bool:
	if mask == FULL_MASK:
		return true
	var k := (mask << 12) | (si << 6) | pile
	var seen: Dictionary = ctx["seen"]
	if seen.has(k):
		return false
	seen[k] = true
	ctx["nodes"] += 1
	if ctx["nodes"] > ctx["max"]:
		return false
	var tab: Array = ctx["tab"]
	var path: Array = ctx["path"]
	for i in TAB:
		var bit := 1 << i
		if mask & bit:
			continue
		var cm: int = _cover_masks[i]
		if (mask & cm) != cm or not adjacent(tab[i], pile):
			continue
		path.append({"t": "play", "i": i})
		if _dfs(ctx, mask | bit, si, tab[i]):
			return true
		path.pop_back()
	var draws: Array = ctx["draws"]
	if si < draws.size():
		path.append({"t": "draw"})
		if _dfs(ctx, mask, si + 1, draws[si]):
			return true
		path.pop_back()
	return false


## Plays the greedy line (best hint card, else draw) until the table is cleared or stuck.
static func autoplay(st: Dictionary) -> Array:
	var moves: Array = []
	var cur := copy(st)
	var guard := 0
	while guard < 200 and not won(cur) and not stuck(cur):
		guard += 1
		var i := best_play(cur)
		var m: Dictionary = {"t": "play", "i": i} if i >= 0 else {"t": "draw"}
		moves.append(m)
		cur = apply(cur, m)
	return moves


static func _ints(v: Variant) -> Array:
	var out: Array = []
	for x in v:
		out.append(int(x))
	return out


## True if v is a well-formed state: 52 distinct cards across the open tableau,
## the stock and the waste, with the right shape. Damaged saves fail this.
static func valid(st: Variant) -> bool:
	if not st is Dictionary:
		return false
	for k in ["tab", "stock", "waste"]:
		if not st.get(k) is Array:
			return false
	var r: Variant = st.get("run")
	if not (r is int or r is float) or is_nan(float(r)) or is_inf(float(r)) or float(r) < 0.0 or float(r) > 1000.0:
		return false
	if (st["tab"] as Array).size() != TAB:
		return false
	var seen := {}
	var open := 0
	for group in ["tab", "stock", "waste"]:
		for c in st[group]:
			if not (c is int or c is float) or is_nan(float(c)) or is_inf(float(c)):
				return false
			var v := int(c)
			if group == "tab" and v == -1:
				continue
			if v < 0 or v > 51 or seen.has(v) or float(c) != float(v):
				return false
			seen[v] = true
			open += 1
	return open == 52 and (st["waste"] as Array).size() >= 1


## A saved (JSON) state with every number turned back into an int.
static func normalised(st: Dictionary) -> Dictionary:
	return {"tab": _ints(st["tab"]), "stock": _ints(st["stock"]), "waste": _ints(st["waste"]), "run": int(st["run"])}
