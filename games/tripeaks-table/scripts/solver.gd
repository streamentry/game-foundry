extends RefCounted
## Finds lines that clear the table, for one deal at a time.
##
## Every position of a deal is (cards cleared, stock cards turned, rank on the pile). The suit
## of the pile card never matters, and each move clears a card or turns one, so positions never
## repeat along a line. A position proven to have no winning line is remembered for as long as
## this object lives: the next hint, or a look back through the undo history, starts from
## everything already proven.
##
## A search has three outcomes, and callers must keep them apart: WON (a line was found), LOST
## (every line was tried: there is none) and UNSURE (the node budget ran out).

const R = preload("res://scripts/rules.gd")

enum { WON, LOST, UNSURE }

var nodes := 0  # positions looked at by the last search
var line: Array = []  # the moves of the last WON search

var _rank: PackedInt32Array = []  # rank at each peak position
var _bits: PackedInt32Array = []  # peak positions, best first
var _draws: PackedInt32Array = []  # ranks of the stock cards, in the order they turn
var _cover: PackedInt32Array = []
var _dead := {}
var _budget := 0


## start is the deal as dealt (R.deal). Later positions of the same deal can be searched.
func _init(start: Dictionary) -> void:
	for i in R.TAB:
		_rank.append(R.rank(start["tab"][i]))
		_cover.append(R.cover_mask(i))
		_bits.append(i)
	var stock: Array = start["stock"]
	for k in range(stock.size() - 1, -1, -1):
		_draws.append(R.rank(stock[k]))


## A line that clears a deal from its start, or [] when there is none.
static func solve(start: Dictionary) -> Array:
	var solver = load("res://scripts/solver.gd").new(start)
	solver.search(start, 1 << 40)
	return solver.line


## Searches from st, a position of this deal. Sets `line` when the answer is WON.
func search(st: Dictionary, budget: int) -> int:
	var mask := 0
	for i in R.TAB:
		if st["tab"][i] == -1:
			mask |= 1 << i
	nodes = 0
	line = []
	_budget = budget
	var turned := _draws.size() - (st["stock"] as Array).size()
	var res := _dfs(mask, turned, R.rank(R.top(st)))
	if res == WON:
		line.reverse()
	return res


func _dfs(mask: int, turned: int, pile: int) -> int:
	if mask == R.FULL_MASK:
		return WON
	var key := (mask << 9) | (turned << 4) | pile
	if _dead.has(key):
		return LOST
	nodes += 1
	if nodes > _budget:
		return UNSURE
	var res := LOST
	for i in _bits:
		if mask & (1 << i):
			continue
		var cm := _cover[i]
		if (mask & cm) != cm:
			continue
		var d := absi(_rank[i] - pile)
		if d != 1 and d != 12:
			continue
		var sub := _dfs(mask | (1 << i), turned, _rank[i])
		if sub == WON:
			line.append({"t": "play", "i": i})
			return WON
		if sub == UNSURE:
			return UNSURE
	if turned < _draws.size():
		var sub := _dfs(mask, turned + 1, _draws[turned])
		if sub == WON:
			line.append({"t": "draw"})
			return WON
		res = sub
	if res == LOST:
		_dead[key] = true
	return res
