extends RefCounted
## Pure hint logic for Kakuro Compass (contract in hint_log.gd).
## Mistakes first (a digit that differs from the solution). Otherwise the run
## (across or down) with the fewest digit sets still possible for its empty
## squares, then the empty square in that run with the fewest candidates left.

const Rules = preload("res://scripts/kakuro_rules.gd")


## Flat solution: the answer digit for each cell index, -1 on clue cells.
## `answer` is Factory.reference_answer(): [row, column, digit] records.
@warning_ignore("integer_division")
static func solution_grid(level: Dictionary, answer: Array) -> Array:
	var n: int = int(level["size"])
	var grid: Array = []
	for index in range(n * n):
		grid.append(-1)
	for record in answer:
		grid[int(record[0]) * n + int(record[1])] = int(record[2])
	return grid


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
	var n: int = int(level["size"])
	for index in range(entries.size()):
		if Rules.open_cell(level, index) and int(entries[index]) != 0 \
				and int(entries[index]) != int(solution[index]):
			return {"kind": "mistake", "cells": [index], "area": [index],
				"text": str(TranslationServer.translate("This digit does not belong here. Tap it to change it."))}
	var best_run: Dictionary = {}
	var best_sets := 1 << 30
	for run in level["runs"]:
		if _blank_count(run, entries) == 0:
			continue
		var sets := _digit_sets(run, entries)
		if sets < best_sets:
			best_sets = sets
			best_run = run
	if best_run.is_empty():
		return {"kind": "none", "cells": [], "area": [], "text": str(TranslationServer.translate("Every square is filled in."))}
	var cell := -1
	var best_options := 1 << 30
	for index in best_run["cells"]:
		var i := int(index)
		if int(entries[i]) != 0:
			continue
		var options: int = Rules.candidates(level, entries, i)["both"].size()
		if options < best_options:
			best_options = options
			cell = i
	var first := int(best_run["cells"][0])
	var row := first / n + 1
	var column := first % n + 1
	var target := int(best_run["target"])
	var text := ""
	if str(best_run["direction"]) == "A":
		text = str(TranslationServer.translate("Look at the across run summing to %d in row %d. Tap Hint again to see one of its squares.")) % [target, row]
	else:
		text = str(TranslationServer.translate("Look at the down run summing to %d in column %d. Tap Hint again to see one of its squares.")) % [target, column]
	var cell_row := cell / n + 1
	var cell_column := cell % n + 1
	return {"kind": "reveal", "cells": [cell], "value": int(solution[cell]),
		"area": best_run["cells"].duplicate(), "text": text,
		"reveal_text": str(TranslationServer.translate("Row %d, column %d is %d.")) % [cell_row, cell_column, int(solution[cell])]}


static func _blank_count(run: Dictionary, entries: Array) -> int:
	var blank := 0
	for index in run["cells"]:
		if int(entries[int(index)]) == 0:
			blank += 1
	return blank


## How many different sets of digits could still fill the run's empty squares
## (distinct digits, exact remaining sum). Smaller means more constrained.
static func _digit_sets(run: Dictionary, entries: Array) -> int:
	var used: Dictionary = {}
	var remaining: int = int(run["target"])
	for index in run["cells"]:
		var digit := int(entries[int(index)])
		if digit != 0:
			used[digit] = true
			remaining -= digit
	var free: Array = []
	for digit in range(1, 10):
		if not used.has(digit):
			free.append(digit)
	return _sets(free, 0, _blank_count(run, entries), remaining)


static func _sets(free: Array, start: int, slots: int, remaining: int) -> int:
	if slots == 0:
		return 1 if remaining == 0 else 0
	var total := 0
	for i in range(start, free.size()):
		if free.size() - i < slots or int(free[i]) > remaining:
			break
		total += _sets(free, i + 1, slots - 1, remaining - int(free[i]))
	return total
