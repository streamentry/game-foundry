extends RefCounted
## Pure hint logic for Akari Evening (contract in hint_log.gd).
## Mistakes first: a lamp off the solution, or a cross note on a solution lamp.
## Otherwise, in order: a numbered wall whose remaining lamps are forced (the
## open sides left equal the lamps it still needs), then a dark white square that
## only one open square can light, then the first missing lamp in reading order.

const Rules = preload("res://scripts/rules.gd")

const LAMP := 1
const CROSS := 2


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
	var n: int = Rules.size_of(level)
	var walls: Dictionary = Rules.wall_map(level)
	var answer := {}
	for index in solution:
		answer[int(index)] = true
	for i in range(entries.size()):
		var value := int(entries[i])
		if value == LAMP and not answer.has(i):
			return {"kind": "mistake", "cells": [i], "area": [i],
				"text": str(TranslationServer.translate("This lamp does not belong here. Tap it to change it."))}
		if value == CROSS and answer.has(i):
			return {"kind": "mistake", "cells": [i], "area": [i],
				"text": str(TranslationServer.translate("A lamp belongs on this square. Tap it to clear the cross."))}
	var placed: Array = Rules.lamps(entries)
	if placed.size() == solution.size():
		return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every lamp is in place."))}
	var blocked := _blocked(level, entries, placed, walls, n)
	var wall_keys: Array = walls.keys()
	wall_keys.sort()
	for w in wall_keys:
		var lit_sides := 0
		for q in Rules.neighbors(int(w), n):
			if int(entries[q]) == LAMP:
				lit_sides += 1
		var need: int = int(walls[w]) - lit_sides
		if need <= 0:
			continue
		var sides: Array = []
		for q in Rules.neighbors(int(w), n):
			if not blocked.has(q):
				sides.append(q)
		if sides.size() != need:
			continue
		var where := str(TranslationServer.translate("row %d, column %d")) % [int(w) / n + 1, int(w) % n + 1]
		var text := str(TranslationServer.translate("Look at the %d wall in %s: all %d of its open sides need lamps.")) % [
			int(walls[w]), where, sides.size()]
		if sides.size() == 1:
			text = str(TranslationServer.translate("Look at the %d wall in %s: its only open side needs a lamp.")) % [int(walls[w]), where]
		var area: Array = [int(w)]
		area.append_array(sides)
		return _reveal(int(sides[0]), area, text, n)
	for p in range(n * n):
		if walls.has(p) or Rules.illuminated(level, entries, p):
			continue
		var options: Array = []
		for q in range(n * n):
			if not blocked.has(q) and Rules.visible(p, q, walls, n):
				options.append(q)
		if options.size() == 1:
			var place := int(options[0])
			var text := str(TranslationServer.translate("Look at the dark square in row %d, column %d: only one open square can still light it.")) % [
				int(p) / n + 1, int(p) % n + 1]
			return _reveal(place, [p, place], text, n)
	for index in solution:
		var lamp := int(index)
		if int(entries[lamp]) == LAMP:
			continue
		var text := str(TranslationServer.translate("Look at row %d, column %d: a lamp fits on this square.")) % [lamp / n + 1, lamp % n + 1]
		return _reveal(lamp, [lamp], text, n)
	return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every lamp is in place."))}


## Squares where no lamp may go: walls, cross notes, and squares a placed lamp sees.
static func _blocked(level: Dictionary, entries: Array, placed: Array, walls: Dictionary, n: int) -> Dictionary:
	var out := {}
	for p in range(n * n):
		if walls.has(p) or int(entries[p]) == CROSS:
			out[p] = true
	for lamp in placed:
		for q in range(n * n):
			if Rules.visible(int(lamp), q, walls, n):
				out[q] = true
	return out


@warning_ignore("integer_division")
static func _reveal(cell: int, area: Array, text: String, n: int) -> Dictionary:
	return {"kind": "reveal", "cells": [cell], "value": LAMP, "area": area, "text": text,
		"reveal_text": str(TranslationServer.translate("A lamp belongs in row %d, column %d.")) % [cell / n + 1, cell % n + 1]}
