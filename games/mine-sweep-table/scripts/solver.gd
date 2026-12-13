extends RefCounted
## Pure deduction for mine-clearing boards. No scene, no randomness.
##
## `known` is a flat Array of ints, one per cell: -1 for a square the player cannot see, otherwise
## the number of mines around that revealed square. Three rules, each monotone (more revealed
## squares never remove a conclusion):
##   sat    a number whose mines are all accounted for clears its other neighbours; a number
##          whose unknown neighbours all must be mines marks them;
##   subset when one number's unknown squares sit inside another's, the difference is decided;
##   count  when the mines still unfound equal zero (or equal the unknown squares), the rest is decided.
## A board is "solvable without guessing" when these rules alone, repeated, clear every safe square.


static func nbrs(w: int, h: int, i: int) -> Array:
	var out: Array = []
	var x := i % w
	var y := i / w
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var nx: int = x + dx
			var ny: int = y + dy
			if nx >= 0 and nx < w and ny >= 0 and ny < h:
				out.append(ny * w + nx)
	return out


## Mines around every square; mine squares hold -1.
static func adj_counts(w: int, h: int, mines: Array) -> Array:
	var is_mine := PackedByteArray()
	is_mine.resize(w * h)
	for m in mines:
		is_mine[int(m)] = 1
	var out: Array = []
	out.resize(w * h)
	for i in w * h:
		if is_mine[i] == 1:
			out[i] = -1
			continue
		var c := 0
		for j in nbrs(w, h, i):
			c += is_mine[j]
		out[i] = c
	return out


## Returns {"safe": {cell: fact}, "mine": {cell: fact}}. A fact is
## {"kind": "sat"|"subset"|"count", "anchor": cell, "anchor2": cell, "mines": [cells]}.
static func deduce(w: int, h: int, total: int, known: Array) -> Dictionary:
	var mine := {}
	var safe := {}
	var guard := 0
	while guard < 400:
		guard += 1
		var cons := _constraints(w, h, known, mine, safe)
		var progress := false
		for c in cons:
			var cells: Array = c["cells"]
			var need: int = c["need"]
			if need == 0:
				for j in cells:
					if not safe.has(j):
						safe[j] = {"kind": "sat", "anchor": c["cell"], "anchor2": -1, "mines": c["found"]}
						progress = true
			elif need == cells.size():
				for j in cells:
					if not mine.has(j):
						mine[j] = {"kind": "sat", "anchor": c["cell"], "anchor2": -1, "mines": []}
						progress = true
		if progress:
			continue
		progress = _subsets(cons, mine, safe)
		if progress:
			continue
		progress = _count_rule(w * h, total, known, mine, safe)
		if not progress:
			break
	return {"safe": safe, "mine": mine}


static func _constraints(w: int, h: int, known: Array, mine: Dictionary, safe: Dictionary) -> Array:
	var cons: Array = []
	for i in w * h:
		if int(known[i]) <= 0:
			continue
		var unknown: Array = []
		var found: Array = []
		for j in nbrs(w, h, i):
			if int(known[j]) >= 0:
				continue
			if mine.has(j):
				found.append(j)
			elif not safe.has(j):
				unknown.append(j)
		if unknown.is_empty():
			continue
		cons.append({"cell": i, "cells": unknown, "need": int(known[i]) - found.size(), "found": found})
	return cons


static func _subsets(cons: Array, mine: Dictionary, safe: Dictionary) -> bool:
	var progress := false
	var by_cell := {}
	for ci in cons.size():
		for j in cons[ci]["cells"]:
			if not by_cell.has(j):
				by_cell[j] = []
			by_cell[j].append(ci)
	for ai in cons.size():
		var a: Dictionary = cons[ai]
		var a_cells: Array = a["cells"]
		var first: int = a_cells[0]
		for bi in by_cell[first]:
			if bi == ai:
				continue
			var b: Dictionary = cons[bi]
			var b_cells: Array = b["cells"]
			if a_cells.size() >= b_cells.size():
				continue
			var inside := true
			for j in a_cells:
				if not b_cells.has(j):
					inside = false
					break
			if not inside:
				continue
			var diff: Array = []
			for j in b_cells:
				if not a_cells.has(j):
					diff.append(j)
			var dneed: int = int(b["need"]) - int(a["need"])
			if dneed == 0:
				for j in diff:
					if not safe.has(j):
						safe[j] = {"kind": "subset", "anchor": a["cell"], "anchor2": b["cell"], "mines": []}
						progress = true
			elif dneed == diff.size():
				for j in diff:
					if not mine.has(j):
						mine[j] = {"kind": "subset", "anchor": a["cell"], "anchor2": b["cell"], "mines": []}
						progress = true
	return progress


static func _count_rule(n_cells: int, total: int, known: Array, mine: Dictionary, safe: Dictionary) -> bool:
	var rest: Array = []
	for i in n_cells:
		if int(known[i]) < 0 and not mine.has(i) and not safe.has(i):
			rest.append(i)
	if rest.is_empty():
		return false
	var left := total - mine.size()
	if left == 0:
		for j in rest:
			safe[j] = {"kind": "count", "anchor": -1, "anchor2": -1, "mines": []}
		return true
	if left == rest.size():
		for j in rest:
			mine[j] = {"kind": "count", "anchor": -1, "anchor2": -1, "mines": []}
		return true
	return false


## Opens `start` (and its zero-number region) on a known-array using the true counts.
static func open_region(w: int, h: int, counts: Array, known: Array, start: int) -> void:
	var queue: Array = [start]
	while not queue.is_empty():
		var i: int = queue.pop_back()
		if int(known[i]) >= 0 or int(counts[i]) < 0:
			continue
		known[i] = counts[i]
		if int(counts[i]) == 0:
			for j in nbrs(w, h, i):
				if int(known[j]) < 0:
					queue.append(j)


## True when the three rules alone clear every safe square after a first dig at `first`.
static func solvable(w: int, h: int, mines: Array, first: int) -> bool:
	var counts := adj_counts(w, h, mines)
	var known: Array = []
	known.resize(w * h)
	known.fill(-1)
	open_region(w, h, counts, known, first)
	var safe_total := w * h - mines.size()
	for _round in 200:
		var opened := 0
		for v in known:
			if int(v) >= 0:
				opened += 1
		if opened == safe_total:
			return true
		var d := deduce(w, h, mines.size(), known)
		var fresh := false
		for j in d["safe"]:
			if int(known[j]) < 0:
				open_region(w, h, counts, known, int(j))
				fresh = true
		if not fresh:
			return false
	return false
