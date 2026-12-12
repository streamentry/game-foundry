extends RefCounted
## Pure hint logic for Star Atlas (contract in hint_log.gd).
## Mistakes first (a star off the solution, or a dot on a solution star); else the
## region with the fewest squares that can still hold its star, then its star.

const Deduce = preload("res://scripts/deduce.gd")
const Rules = preload("res://scripts/rules.gd")

const STAR := 1
const DOT := 2


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
	var n: int = int(level["size"])
	var regions: Array = level["regions"]
	var answer := {}
	for index in solution:
		answer[int(index)] = true
	for i in range(entries.size()):
		var value := int(entries[i])
		if value == STAR and not answer.has(i):
			return {"kind": "mistake", "cells": [i], "area": [i],
				"text": _t("This star does not belong here. Tap it to change it.")}
		if value == DOT and answer.has(i):
			return {"kind": "mistake", "cells": [i], "area": [i],
				"text": _t("A star belongs under this dot.")}
	var placed: Array = []
	for index in solution:
		if int(entries[int(index)]) == STAR:
			placed.append(int(index))
	if placed.size() == solution.size():
		return {"kind": "none", "cells": [], "area": [], "text": _t("Every star is in place.")}
	# Every star on the board is correct here, so the rules can give a reasoned step.
	var dotted_off := {}
	for i in range(entries.size()):
		if int(entries[i]) == DOT and not answer.has(i):
			dotted_off[i] = true
	var step: Dictionary = Deduce.next_step(level, placed, dotted_off)
	if str(step.get("kind", "")) == Deduce.PLACE and answer.has(int(step["cells"][0])):
		var cell := int(step["cells"][0])
		return {"kind": "reveal", "cells": [cell], "value": STAR, "area": step["area"],
			"text": str(step["text"]) + " " + _t("Tap Hint again to see it."),
			"reveal_text": _t("A star goes in row %d, column %d.") % [cell / n + 1, cell % n + 1]}
	var best_region := -1
	var best_open := 1 << 30
	var best_star := -1
	for index in solution:
		var star := int(index)
		if placed.has(star):
			continue
		var region := int(regions[star])
		var open := _open_cells(level, entries, placed, region).size()
		if open < best_open or (open == best_open and region < best_region):
			best_open = open
			best_region = region
			best_star = star
	var letter := Rules.region_letter(level, best_region)
	var area: Array = []
	for i in range(regions.size()):
		if int(regions[i]) == best_region:
			area.append(i)
	var where := _t("only one square") if best_open == 1 else _t("%d squares") % best_open
	return {"kind": "reveal", "cells": [best_star], "value": STAR, "area": area,
		"text": _t("Look at region %s: %s can still hold its star. Tap Hint again to see it.") % [letter, where],
		"reveal_text": _t("Region %s's star is in row %d, column %d.") % [letter, best_star / n + 1, best_star % n + 1]}


## Squares in a region not dotted and not ruled out by stars already placed correctly.
@warning_ignore("integer_division")
static func _open_cells(level: Dictionary, entries: Array, placed: Array, region: int) -> Array:
	var n: int = int(level["size"])
	var out: Array = []
	for i in range(entries.size()):
		if int(level["regions"][i]) != region or int(entries[i]) == DOT:
			continue
		var blocked := false
		for star in placed:
			if star / n == i / n or star % n == i % n \
					or (absi(star / n - i / n) <= 1 and absi(star % n - i % n) <= 1):
				blocked = true
				break
		if not blocked:
			out.append(i)
	return out


## Translated through the game's string table (QA Z4); English when no table matches.
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
