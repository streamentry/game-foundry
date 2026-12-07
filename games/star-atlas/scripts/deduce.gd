extends RefCounted
## Reasoned hint steps for Star Atlas (pure, deterministic).
## Each step follows from the rules alone: a "place" step is a star the rules force,
## an "exclude" step is a square that cannot hold a star. Nothing here guesses.

const Rules = preload("res://scripts/rules.gd")

const PLACE := "place"
const EXCLUDE := "exclude"


## Squares that could still hold a star: not excluded, no star yet in their row,
## column or region, and not touching a star in any of the 8 directions.
@warning_ignore("integer_division")
static func candidates(level: Dictionary, stars: Array, excluded: Dictionary) -> Array:
	var n: int = int(level["size"])
	var regions: Array = level["regions"]
	var used_rows: Dictionary = {}
	var used_cols: Dictionary = {}
	var used_regions: Dictionary = {}
	for star in stars:
		used_rows[int(star) / n] = true
		used_cols[int(star) % n] = true
		used_regions[int(regions[int(star)])] = true
	var out: Array = []
	for i in range(n * n):
		if excluded.has(i) or used_rows.has(i / n) or used_cols.has(i % n) \
				or used_regions.has(int(regions[i])):
			continue
		var blocked := false
		for star in stars:
			if Rules.touching(i, int(star), n):
				blocked = true
				break
		if not blocked:
			out.append(i)
	return out


## The next forced step, or {} when none of the three reasons applies.
## Order: singles (rows, columns, regions), then confinement, then neighbour squeeze.
static func next_step(level: Dictionary, stars: Array, excluded: Dictionary) -> Dictionary:
	var n: int = int(level["size"])
	var open: Array = candidates(level, stars, excluded)
	var units: Array = _units(level)
	var starred: Dictionary = {}
	for star in stars:
		starred[int(star)] = true
	var single := _single(units, starred, open)
	if not single.is_empty():
		return single
	var confined := _confinement(level, units, starred, open)
	if not confined.is_empty():
		return confined
	return _squeeze(level, units, starred, open)


## Runs next_step from an empty board until the solution is complete or no step is left.
static func solve(level: Dictionary) -> Dictionary:
	var n: int = int(level["size"])
	var stars: Array = []
	var excluded: Dictionary = {}
	var steps := 0
	while stars.size() < n:
		var step := next_step(level, stars, excluded)
		if step.is_empty():
			break
		steps += 1
		if str(step["kind"]) == PLACE:
			stars.append(int(step["cells"][0]))
		else:
			for cell in step["cells"]:
				excluded[int(cell)] = true
	return {"stars": stars, "steps": steps, "complete": stars.size() == n}


## Rows, then columns, then regions, each in index order. Cells are ascending.
@warning_ignore("integer_division")
static func _units(level: Dictionary) -> Array:
	var n: int = int(level["size"])
	var regions: Array = level["regions"]
	var units: Array = []
	for r in range(n):
		var row: Array = []
		for c in range(n):
			row.append(r * n + c)
		units.append({"kind": "row", "id": r, "cells": row})
	for c in range(n):
		var col: Array = []
		for r in range(n):
			col.append(r * n + c)
		units.append({"kind": "col", "id": c, "cells": col})
	for id in range(n):
		var region: Array = []
		for i in range(n * n):
			if int(regions[i]) == id:
				region.append(i)
		units.append({"kind": "region", "id": id, "cells": region})
	return units


static func _single(units: Array, starred: Dictionary, open: Array) -> Dictionary:
	for unit in units:
		if _has_star(unit, starred):
			continue
		var here := _within(open, unit["cells"])
		if here.size() != 1:
			continue
		return {"kind": PLACE, "cells": [here[0]], "area": unit["cells"].duplicate(),
			"text": _single_text(unit)}
	return {}


## A starless region whose open squares all share one row or column: that line's star
## is this region's, so the other open squares on that line are ruled out.
@warning_ignore("integer_division")
static func _confinement(level: Dictionary, units: Array, starred: Dictionary, open: Array) -> Dictionary:
	var n: int = int(level["size"])
	for unit in units:
		if str(unit["kind"]) != "region" or _has_star(unit, starred):
			continue
		var here := _within(open, unit["cells"])
		if here.is_empty():
			continue
		var letter := char(65 + int(unit["id"]))
		var same_row := true
		var same_col := true
		for cell in here:
			same_row = same_row and int(cell) / n == int(here[0]) / n
			same_col = same_col and int(cell) % n == int(here[0]) % n
		if same_row:
			var row: int = int(here[0]) / n
			var outside := _outside(open, unit["cells"], _line(n, "row", row))
			if not outside.is_empty():
				return {"kind": EXCLUDE, "cells": outside, "area": unit["cells"].duplicate(),
					"text": _t("Region %s can only take its star in row %d, so no other square of row %d can.") % [letter, row + 1, row + 1]}
		if same_col:
			var col: int = int(here[0]) % n
			var outside_col := _outside(open, unit["cells"], _line(n, "col", col))
			if not outside_col.is_empty():
				return {"kind": EXCLUDE, "cells": outside_col, "area": unit["cells"].duplicate(),
					"text": _t("Region %s can only take its star in column %d, so no other square of column %d can.") % [letter, col + 1, col + 1]}
	return {}


## An open square X such that every open square of a starless unit touches X (and X is
## outside that unit): if X held a star the unit could not get one, so X is excluded.
static func _squeeze(level: Dictionary, units: Array, starred: Dictionary, open: Array) -> Dictionary:
	var n: int = int(level["size"])
	for unit in units:
		if _has_star(unit, starred):
			continue
		var here := _within(open, unit["cells"])
		if here.is_empty():
			continue
		for x in open:
			if unit["cells"].has(x):
				continue
			var every := true
			for cell in here:
				if not Rules.touching(int(cell), int(x), n):
					every = false
					break
			if every:
				return {"kind": EXCLUDE, "cells": [x], "area": unit["cells"].duplicate(),
					"text": _squeeze_text(unit)}
	return {}


static func _has_star(unit: Dictionary, starred: Dictionary) -> bool:
	for cell in unit["cells"]:
		if starred.has(int(cell)):
			return true
	return false


static func _within(open: Array, cells: Array) -> Array:
	var out: Array = []
	for cell in open:
		if cells.has(cell):
			out.append(cell)
	return out


static func _outside(open: Array, unit_cells: Array, line_cells: Array) -> Array:
	var out: Array = []
	for cell in open:
		if line_cells.has(cell) and not unit_cells.has(cell):
			out.append(cell)
	return out


@warning_ignore("integer_division")
static func _line(n: int, kind: String, id: int) -> Array:
	var out: Array = []
	for i in range(n * n):
		if (kind == "row" and i / n == id) or (kind == "col" and i % n == id):
			out.append(i)
	return out


static func _single_text(unit: Dictionary) -> String:
	match str(unit["kind"]):
		"row":
			return _t("Row %d has only one square left that can hold a star.") % (int(unit["id"]) + 1)
		"col":
			return _t("Column %d has only one square left that can hold a star.") % (int(unit["id"]) + 1)
	return _t("Region %s has only one square left that can hold a star.") % char(65 + int(unit["id"]))


static func _squeeze_text(unit: Dictionary) -> String:
	match str(unit["kind"]):
		"row":
			return _t("Every square left in row %d touches this one, so it cannot hold a star.") % (int(unit["id"]) + 1)
		"col":
			return _t("Every square left in column %d touches this one, so it cannot hold a star.") % (int(unit["id"]) + 1)
	return _t("Every square left in region %s touches this one, so it cannot hold a star.") % char(65 + int(unit["id"]))


## Translated through the game's string table; English when no table matches.
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
