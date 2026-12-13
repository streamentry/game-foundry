extends RefCounted
## Pure hint logic for Kakuro Compass (contract in hint_log.gd). It never reads a
## reference answer for a logical step and never edits the entries it is given.
##
## Two layers:
##   - Logical steps (next_step): explain the next deduction from the rules alone, in
##     this order: a conflicting run, a forced digit, a digit only one square of a run can hold,
##     then run-combination deductions (digit sets that fit a sum) repeated to a fixpoint.
##   - Fallback (next_hint): a wrong digit first, then the run to look at, then one
##     square revealed. Used when no logical step is found, and the reveal is counted.
## hint_for_board() combines them: a wrong digit, then a logical step, then the fallback.

const Rules = preload("res://scripts/kakuro_rules.gd")
const ALL_DIGITS: Array = [1, 2, 3, 4, 5, 6, 7, 8, 9]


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


## The hint the Hint button shows. Returns a next_hint() dictionary (kinds mistake,
## reveal, none) or a logical step rendered in the same shape: "forced" becomes a
## reveal of its square, "conflict" becomes a nudge at the conflicting run.
static func hint_for_board(level: Dictionary, entries: Array, solution: Array) -> Dictionary:
	var fallback: Dictionary = next_hint(level, entries, solution)
	if str(fallback["kind"]) == "mistake":
		return fallback
	var logical: Dictionary = next_step(level, entries)
	var cell: int = int(logical["cell"])
	if str(logical["kind"]) == "forced":
		return {"kind": "reveal", "cells": [cell], "value": int(logical["digit"]), "area": [cell],
			"text": str(logical["text"]),
			"reveal_text": _t("Row %d, column %d is %d.") % [cell / int(level["size"]) + 1,
				cell % int(level["size"]) + 1, int(logical["digit"])]}
	if str(logical["kind"]) == "conflict":
		return {"kind": "nudge", "cells": [cell], "area": logical["area"], "text": str(logical["text"])}
	return fallback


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


## Next logical step: {kind, cell, digit, text}. Kinds: solved, conflict, forced,
## narrow (no forced square yet), none.
static func next_step(level: Dictionary, entries: Array) -> Dictionary:
	if Rules.complete(level, entries):
		return _step("solved", -1, 0, _t("The board is already solved."))
	var conflicting: Array = Rules.conflicts(level, entries)
	if not conflicting.is_empty():
		return _conflict_step(level, entries, level["runs"][conflicting[0]])
	var forced: Dictionary = _first_forced(level, entries)
	if not forced.is_empty():
		return forced
	var only: Dictionary = _only_place_step(level, entries)
	if not only.is_empty():
		return only
	var deduced: Dictionary = _deduction_step(level, entries)
	if not deduced.is_empty():
		return deduced
	return _narrow_step(level, entries)


static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))


static func _step(kind: String, cell: int, digit: int, text: String) -> Dictionary:
	return {"kind": kind, "cell": cell, "digit": digit, "text": text}


static func _direction_word(run: Dictionary) -> String:
	return _t("Across") if str(run["direction"]) == "A" else _t("Down")


## "row R" for an across run, "column C" for a down run, both 1-based.
static func _place(run: Dictionary, size: int) -> String:
	var first: int = int(run["cells"][0])
	if str(run["direction"]) == "A":
		return _t("row %d") % (int(first / size) + 1)
	return _t("column %d") % (first % size + 1)


static func _join(values: Array, separator: String) -> String:
	var parts: PackedStringArray = []
	for value in values:
		parts.append(str(value))
	return separator.join(parts)


## "3 or 5", "2, 4 or 7".
static func _or_list(values: Array) -> String:
	if values.size() <= 1:
		return _join(values, ", ")
	var head: Array = values.slice(0, values.size() - 1)
	return _t("%s or %s") % [_join(head, ", "), str(values[values.size() - 1])]


static func _is_empty_open(level: Dictionary, entries: Array, index: int) -> bool:
	return Rules.open_cell(level, index) and int(entries[index]) == 0


static func _conflict_step(level: Dictionary, entries: Array, run: Dictionary) -> Dictionary:
	var cell: int = int(run["cells"][0])
	for index in run["cells"]:
		if int(entries[int(index)]) != 0:
			cell = int(index)
			break
	var text: String = _t("Start here: %s %d in %s cannot be completed as it stands. Change or erase one of its digits.") % [
		_direction_word(run), int(run["target"]), _place(run, int(level["size"]))]
	var step: Dictionary = _step("conflict", cell, 0, text)
	step["area"] = run["cells"].duplicate()
	return step


static func _first_forced(level: Dictionary, entries: Array) -> Dictionary:
	for index in range(entries.size()):
		if not _is_empty_open(level, entries, index):
			continue
		var options: Dictionary = Rules.candidates(level, entries, index)
		var both: Array = options["both"]
		if both.size() == 1:
			return _step("forced", index, int(both[0]), _forced_text(level, index, options))
	return {}


## "Only place": a run must contain digit d, and only one empty square of that run can hold d.
static func _only_place_step(level: Dictionary, entries: Array) -> Dictionary:
	for run in level["runs"]:
		for digit in range(1, 10):
			var step: Dictionary = _only_place_for_run(level, entries, run, digit)
			if not step.is_empty():
				return step
	return {}


static func _only_place_for_run(level: Dictionary, entries: Array, run: Dictionary, digit: int) -> Dictionary:
	var placed: Dictionary = {}
	var sum_placed: int = 0
	var blanks: int = 0
	var holders: Array = []
	for index in run["cells"]:
		var cell: int = int(index)
		var value: int = int(entries[cell])
		if value != 0:
			placed[value] = true
			sum_placed += value
		else:
			blanks += 1
			var both: Array = Rules.candidates(level, entries, cell)["both"]
			if both.has(digit):
				holders.append(cell)
	if placed.has(digit) or holders.size() != 1:
		return {}
	# The run needs d when its empty squares cannot reach the target without using d.
	var without: Dictionary = placed.duplicate()
	without[digit] = true
	if Rules._can_fill(blanks, int(run["target"]) - sum_placed, without):
		return {}
	var text: String = _t("%s %d in %s needs the digit %d, and this is the only square in that run where %d fits both sums.") % [
		_direction_word(run), int(run["target"]), _place(run, int(level["size"])), digit, digit]
	return _step("forced", int(holders[0]), digit, text)


static func _forced_text(level: Dictionary, index: int, options: Dictionary) -> String:
	var size: int = int(level["size"])
	var crossing: Dictionary = Rules.intersecting(level, index)
	var across_run: Dictionary = crossing["across"]
	var down_run: Dictionary = crossing["down"]
	var across_options: Array = options["across"]
	var down_options: Array = options["down"]
	if across_options.size() == 1:
		return _t("%s %d in %s leaves only one digit for this square. Look at which numbers its sum allows.") % [
			_direction_word(across_run), int(across_run["target"]), _place(across_run, size)]
	if down_options.size() == 1:
		return _t("%s %d in %s leaves only one digit for this square. Look at which numbers its sum allows.") % [
			_direction_word(down_run), int(down_run["target"]), _place(down_run, size)]
	return _t("Across %d allows %s; Down %d allows %s. Only one digit is in both lists.") % [
		int(across_run["target"]), _join(across_options, ", "),
		int(down_run["target"]), _join(down_options, ", ")]


static func _narrow_step(level: Dictionary, entries: Array) -> Dictionary:
	var best: int = -1
	var best_options: Array = []
	for index in range(entries.size()):
		if not _is_empty_open(level, entries, index):
			continue
		var both: Array = Rules.candidates(level, entries, index)["both"]
		if best < 0 or both.size() < best_options.size():
			best = index
			best_options = both
	if best < 0:
		return _step("none", -1, 0, _t("No empty square is left to hint at."))
	if best_options.is_empty():
		return _step("narrow", best, 0,
			_t("No square is forced yet. This one fits no digit under both sums, so a digit already placed in its runs is probably wrong. Check the digits in its across and down runs."))
	return _step("narrow", best, 0,
		_t("No square is forced yet. This one has the fewest choices: %s. Try each in your head against both sums.") % _or_list(best_options))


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


## Run-combination deduction. Every fixpoint pass works on fresh copies of the candidate
## sets; entries and level are only read. Returns the first forced square (index order).
static func _deduction_step(level: Dictionary, entries: Array) -> Dictionary:
	var state: Dictionary = _deduce(level, entries)
	if bool(state["bad"]):
		return {}
	var cands: Dictionary = state["cands"]
	var reason: Dictionary = state["reason"]
	var cells: Array = cands.keys()
	cells.sort()
	for cell in cells:
		var options: Array = cands[cell]
		if options.size() == 1 and reason.has(cell):
			return _deduction_forced(level, int(cell), int(options[0]), reason[cell])
	return {}


## Fixpoint over candidate sets: run combinations, hidden singles and peer removal.
static func _deduce(level: Dictionary, entries: Array) -> Dictionary:
	var cands: Dictionary = {}
	var reason: Dictionary = {}
	for index in range(entries.size()):
		if _is_empty_open(level, entries, index):
			cands[index] = Rules.candidates(level, entries, index)["both"].duplicate()
	var changed := true
	while changed:
		changed = false
		for run in level["runs"]:
			if _run_deduce(entries, run, cands, reason):
				changed = true
		if _peer_deduce(level, cands, reason):
			changed = true
	var bad := false
	for cell in cands.keys():
		if cands[cell].is_empty():
			bad = true
	return {"cands": cands, "reason": reason, "bad": bad}


## One run: keep only digits used by some digit set that fits the sum (distinct digits, placed
## digits excluded, each empty square matched to its own digit). A digit in every surviving
## set must appear in the run, so a single square that can hold it takes it.
static func _run_deduce(entries: Array, run: Dictionary, cands: Dictionary, reason: Dictionary) -> bool:
	var blanks: Array = []
	var used: Dictionary = {}
	var remaining: int = int(run["target"])
	for index in run["cells"]:
		var cell: int = int(index)
		var value: int = int(entries[cell])
		if value != 0:
			used[value] = true
			remaining -= value
		elif cands.has(cell):
			blanks.append(cell)
	if blanks.is_empty():
		return false
	var free: Array = []
	for digit in ALL_DIGITS:
		if not used.has(digit):
			free.append(digit)
	var survivors: Array = []
	_collect_sets(free, 0, blanks.size(), remaining, [], blanks, cands, survivors)
	if survivors.is_empty():
		return false
	var union: Dictionary = {}
	for combo in survivors:
		for digit in combo:
			union[int(digit)] = true
	var changed := false
	for cell in blanks:
		var kept: Array = []
		var removed: Array = []
		for digit in cands[cell]:
			if union.has(int(digit)):
				kept.append(int(digit))
			else:
				removed.append(int(digit))
		if removed.is_empty():
			continue
		cands[cell] = kept
		reason[cell] = {"kind": "sets", "run": run, "sets": survivors, "removed": removed}
		changed = true
	for digit in ALL_DIGITS:
		if not _in_every_set(survivors, digit):
			continue
		var holders: Array = []
		for cell in blanks:
			if cands[cell].has(digit):
				holders.append(cell)
		if holders.size() == 1 and cands[holders[0]].size() > 1:
			cands[holders[0]] = [digit]
			reason[holders[0]] = {"kind": "hidden", "run": run, "digit": digit}
			changed = true
	return changed


static func _in_every_set(survivors: Array, digit: int) -> bool:
	for combo in survivors:
		if not combo.has(digit):
			return false
	return true


## Depth-first list of digit sets with the run's remaining sum and size that can be matched
## one digit per empty square.
static func _collect_sets(free: Array, start: int, slots: int, remaining: int, chosen: Array,
		blanks: Array, cands: Dictionary, out: Array) -> void:
	if slots == 0:
		if remaining == 0 and _matchable(blanks, 0, chosen, cands, {}):
			out.append(chosen.duplicate())
		return
	for i in range(start, free.size()):
		var digit: int = int(free[i])
		if free.size() - i < slots or digit > remaining:
			break
		chosen.append(digit)
		_collect_sets(free, i + 1, slots - 1, remaining - digit, chosen, blanks, cands, out)
		chosen.pop_back()


static func _matchable(blanks: Array, position: int, digits: Array, cands: Dictionary, taken: Dictionary) -> bool:
	if position == blanks.size():
		return true
	var options: Array = cands[blanks[position]]
	for digit in digits:
		if taken.has(digit) or not options.has(digit):
			continue
		taken[digit] = true
		if _matchable(blanks, position + 1, digits, cands, taken):
			return true
		taken.erase(digit)
	return false


## A square that is the only holder of a digit's place in a run removes that digit from the
## other empty squares of both its runs (no repeats).
static func _peer_deduce(level: Dictionary, cands: Dictionary, reason: Dictionary) -> bool:
	var changed := false
	for cell in cands.keys():
		var options: Array = cands[cell]
		if options.size() != 1:
			continue
		var digit: int = int(options[0])
		var crossing: Dictionary = Rules.intersecting(level, int(cell))
		for key in ["across", "down"]:
			var run: Dictionary = crossing[key]
			if run.is_empty():
				continue
			for peer in run["cells"]:
				var other: int = int(peer)
				if other == int(cell) or not cands.has(other) or not cands[other].has(digit):
					continue
				cands[other] = _without(cands[other], digit)
				reason[other] = {"kind": "peer", "run": run, "from": int(cell), "digit": digit}
				changed = true
	return changed


static func _without(options: Array, digit: int) -> Array:
	var kept: Array = []
	for value in options:
		if int(value) != digit:
			kept.append(int(value))
	return kept


static func _deduction_forced(level: Dictionary, cell: int, digit: int, why: Dictionary) -> Dictionary:
	var size: int = int(level["size"])
	var run: Dictionary = why["run"]
	var text := ""
	if str(why["kind"]) == "sets":
		text = _t("%s %d in %s can only be %s, so this square cannot be %s.") % [
			_direction_word(run), int(run["target"]), _place(run, size),
			_sets_text(why["sets"]), _or_list(why["removed"])]
	elif str(why["kind"]) == "hidden":
		text = _t("%s %d in %s needs the digit %d, and this is the only square in that run where %d can go.") % [
			_direction_word(run), int(run["target"]), _place(run, size), int(why["digit"]), int(why["digit"])]
	else:
		var source: int = int(why["from"])
		text = _t("%s %d in %s has the digit %d at row %d, column %d, so this square cannot be %d.") % [
			_direction_word(run), int(run["target"]), _place(run, size), int(why["digit"]),
			source / size + 1, source % size + 1, int(why["digit"])]
	return _step("forced", cell, digit, text)


## "1 + 3 or 2 + 4" for up to three digit sets, else "one of 1, 2, 3 or 4" (their union).
static func _sets_text(sets: Array) -> String:
	if sets.size() <= 3:
		var parts: Array = []
		for combo in sets:
			parts.append(_join(combo, " + "))
		return _or_list(parts)
	var union: Array = []
	for digit in ALL_DIGITS:
		if _in_any_set(sets, digit):
			union.append(digit)
	return _t("one of %s") % _or_list(union)


static func _in_any_set(sets: Array, digit: int) -> bool:
	for combo in sets:
		if combo.has(digit):
			return true
	return false
