extends RefCounted
## FreeCell rules, pure and testable. Cards are 0..51: suit = c / 13 (0 clubs,
## 1 diamonds, 2 hearts, 3 spades), rank = c % 13 (0 = Ace .. 12 = King).
## A state is a Dictionary: cols (8 arrays, bottom first), cells (4 ints, -1 empty),
## found (4 ints, cards on each foundation). Functions return NEW states.

const COLS := 8
const CELLS := 4
const RANKS := ["A", "2", "3", "4", "5", "6", "7", "8", "9", "10", "J", "Q", "K"]
const SUITS := ["C", "D", "H", "S"]
const RANK_WORD := {0: "ace", 10: "jack", 11: "queen", 12: "king"}


static func suit(c: int) -> int:
	return c / 13


static func rank(c: int) -> int:
	return c % 13


static func is_red(c: int) -> bool:
	var s := c / 13
	return s == 1 or s == 2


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
	var cols: Array = []
	for _i in COLS:
		cols.append([])
	for i in 52:
		cols[i % COLS].append(deck[i])
	return {"cols": cols, "cells": [-1, -1, -1, -1], "found": [0, 0, 0, 0]}


static func copy(st: Dictionary) -> Dictionary:
	var cols: Array = []
	for col in st["cols"]:
		cols.append((col as Array).duplicate())
	return {"cols": cols, "cells": (st["cells"] as Array).duplicate(), "found": (st["found"] as Array).duplicate()}


static func free_cells(st: Dictionary) -> int:
	var n := 0
	for c in st["cells"]:
		if c == -1:
			n += 1
	return n


static func empty_cols(st: Dictionary) -> int:
	var n := 0
	for col in st["cols"]:
		if (col as Array).is_empty():
			n += 1
	return n


static func won(st: Dictionary) -> bool:
	for f in st["found"]:
		if f != 13:
			return false
	return true


static func can_stack(top: int, under: int) -> bool:
	## true if card `top` may sit on card `under` (one rank lower, other colour).
	return rank(top) == rank(under) - 1 and is_red(top) != is_red(under)


## How many cards you may move onto a column in one go.
static func max_run(st: Dictionary, to_empty: bool) -> int:
	var e := empty_cols(st)
	if to_empty:
		e -= 1
	return (free_cells(st) + 1) * (1 << maxi(e, 0))


## Length of the ordered, alternating run at the end of a column.
static func run_len(col: Array) -> int:
	var n := 0
	var i := col.size() - 1
	while i >= 0:
		n += 1
		if i == 0 or not can_stack(col[i], col[i - 1]):
			break
		i -= 1
	return n


static func can_found(st: Dictionary, c: int) -> bool:
	return st["found"][suit(c)] == rank(c)


## Moves are Dictionaries {from: "col"|"cell", i: int, to: "col"|"cell"|"found", j: int, n: int}.
static func can_move(st: Dictionary, m: Dictionary) -> bool:
	var n: int = m.get("n", 1)
	var card := -1
	if m["from"] == "cell":
		card = st["cells"][m["i"]]
		if card == -1 or n != 1:
			return false
	else:
		var col: Array = st["cols"][m["i"]]
		if n < 1 or n > col.size() or n > run_len(col):
			return false
		card = col[col.size() - n]
	match m["to"]:
		"found":
			if n != 1:
				return false
			return can_found(st, card)
		"cell":
			return n == 1 and st["cells"][m["j"]] == -1 and m["from"] != "cell"
		"col":
			if m["from"] == "col" and m["i"] == m["j"]:
				return false
			var dest: Array = st["cols"][m["j"]]
			if dest.is_empty():
				return n <= max_run(st, true)
			return can_stack(card, dest[dest.size() - 1]) and n <= max_run(st, false)
	return false


static func apply(st: Dictionary, m: Dictionary) -> Dictionary:
	var out := copy(st)
	var n: int = m.get("n", 1)
	var moved: Array = []
	if m["from"] == "cell":
		moved = [out["cells"][m["i"]]]
		out["cells"][m["i"]] = -1
	else:
		var col: Array = out["cols"][m["i"]]
		moved = col.slice(col.size() - n)
		col.resize(col.size() - n)
	match m["to"]:
		"found":
			out["found"][suit(moved[0])] += 1
		"cell":
			out["cells"][m["j"]] = moved[0]
		"col":
			(out["cols"][m["j"]] as Array).append_array(moved)
	return out


## Every legal single move (supermoves use the full run to a column).
static func legal_moves(st: Dictionary) -> Array:
	var out: Array = []
	var free_cell := -1
	for k in CELLS:
		if st["cells"][k] == -1:
			free_cell = k
			break
	var sources: Array = []
	for k in CELLS:
		if st["cells"][k] != -1:
			sources.append({"from": "cell", "i": k, "n": 1})
	for i in COLS:
		var col: Array = st["cols"][i]
		for n in range(1, run_len(col) + 1):
			sources.append({"from": "col", "i": i, "n": n})
	for s in sources:
		var m: Dictionary = s.duplicate()
		m["to"] = "found"
		m["j"] = 0
		if can_move(st, m):
			out.append(m)
		if s["n"] == 1 and free_cell >= 0 and s["from"] == "col":
			m = s.duplicate()
			m["to"] = "cell"
			m["j"] = free_cell
			out.append(m)
		for j in COLS:
			m = s.duplicate()
			m["to"] = "col"
			m["j"] = j
			if can_move(st, m):
				out.append(m)
	return out


## Cards that can go to the foundations for free: both opposite-colour cards one rank
## below are already home (or it is an ace or a two), so nothing needs it on a column.
static func safe_to_found(st: Dictionary, c: int) -> bool:
	if not can_found(st, c):
		return false
	var r := rank(c)
	if r <= 1:
		return true
	var f: Array = st["found"]
	if is_red(c):
		return f[0] >= r and f[3] >= r
	return f[1] >= r and f[2] >= r


## The next automatic move to a foundation, or {} if none.
static func auto_move(st: Dictionary) -> Dictionary:
	for k in CELLS:
		var c: int = st["cells"][k]
		if c != -1 and safe_to_found(st, c):
			return {"from": "cell", "i": k, "to": "found", "j": 0, "n": 1}
	for i in COLS:
		var col: Array = st["cols"][i]
		if not col.is_empty() and safe_to_found(st, col[col.size() - 1]):
			return {"from": "col", "i": i, "to": "found", "j": 0, "n": 1}
	return {}


## The position with every safe card sent home, one move at a time (pure).
static func settle_all(st: Dictionary) -> Dictionary:
	var out := st
	var guard := 0
	while guard < 60:
		guard += 1
		var m := auto_move(out)
		if m.is_empty():
			break
		out = apply(out, m)
	return out


static func key(st: Dictionary) -> String:
	var cols: Array = []
	for col in st["cols"]:
		cols.append(",".join((col as Array).map(func(x): return str(x))))
	cols.sort()
	var cells: Array = (st["cells"] as Array).duplicate()
	cells.sort()
	return "|".join(cols) + "#" + ",".join(cells.map(func(x): return str(x))) + "#" + ",".join((st["found"] as Array).map(func(x): return str(x)))


static func _score(st: Dictionary) -> int:
	var s := 0
	for f in st["found"]:
		s += f * 12
	s -= (4 - free_cells(st)) * 3
	for col in st["cols"]:
		if (col as Array).is_empty():
			s += 6
		else:
			s += run_len(col) * 2
	return s


## Best-first search for a winning line. Returns the moves, or [] if the budget ran out.
## settled: every position has its safe cards sent home first, as the table does after a move,
## so the line is playable on a table that settles (hints use it when auto-home is on).
## max_ms > 0 also stops the search after that many milliseconds (hints keep the table responsive).
static func solve(start: Dictionary, budget: int = 60000, settled := false, max_ms := 0) -> Array:
	var t0 := Time.get_ticks_msec()
	var s0 := settle_all(start) if settled else start
	var open: Array = [[_score(s0), 0, s0, []]]
	var seen := {key(s0): true}
	var steps := 0
	var tick := 0
	while not open.is_empty() and steps < budget:
		var best := 0
		for k in open.size():
			if open[k][0] > open[best][0]:
				best = k
		var node: Array = open[best]
		open.remove_at(best)
		var st: Dictionary = node[2]
		if won(st):
			return node[3]
		steps += 1
		if max_ms > 0 and Time.get_ticks_msec() - t0 > max_ms:
			break
		var moves := legal_moves(st)
		for m in moves:
			var nx := apply(st, m)
			if settled:
				nx = settle_all(nx)
			var k2 := key(nx)
			if seen.has(k2):
				continue
			seen[k2] = true
			tick += 1
			var path: Array = (node[3] as Array).duplicate()
			path.append(m)
			open.append([_score(nx) - path.size() / 4, tick, nx, path])
		if open.size() > 4000:
			open.sort_custom(func(a, b): return a[0] > b[0])
			open.resize(2000)
	return []


## True if a state holds each of the 52 cards exactly once (foundation cards are implied).
static func valid(st: Variant) -> bool:
	if not (st is Dictionary) or not st.has("cols") or not st.has("cells") or not st.has("found"):
		return false
	if not (st["cols"] is Array) or st["cols"].size() != COLS or not (st["cells"] is Array) or st["cells"].size() != CELLS or not (st["found"] is Array) or st["found"].size() != 4:
		return false
	var seen := {}
	for f in st["found"]:
		if not (f is int or f is float) or int(f) < 0 or int(f) > 13 or float(f) != float(int(f)):
			return false
	for s in 4:
		for r in int(st["found"][s]):
			seen[s * 13 + r] = true
	var all: Array = []
	for col in st["cols"]:
		if not (col is Array):
			return false
		all.append_array(col)
	all.append_array(st["cells"])
	for c in all:
		if not (c is int or c is float) or float(c) != float(int(c)):
			return false
		var ci := int(c)
		if ci == -1:
			continue
		if ci < 0 or ci > 51 or seen.has(ci):
			return false
		seen[ci] = true
	return seen.size() == 52


## Same state with every number as an int (JSON loads numbers as floats).
static func normalised(st: Dictionary) -> Dictionary:
	var cols: Array = []
	for col in st["cols"]:
		cols.append((col as Array).map(func(x): return int(x)))
	return {"cols": cols, "cells": (st["cells"] as Array).map(func(x): return int(x)), "found": (st["found"] as Array).map(func(x): return int(x))}
