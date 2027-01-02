extends RefCounted
# Rules of Region Digits. Pure logic: no scene, no randomness, no I/O.
#
# A puzzle is a Dictionary with:
#   "w", "h"     : board size in cells
#   "regions"    : Array of region ids, one per cell (row-major, index = y * w + x)
#   "givens"     : Array of clue digits, 0 where the cell is blank
#   "solution"   : Array of the full answer (used by tests and by the generator)
# A board is an Array of digits, 0 where the cell is blank.
#
# Rules: a region of N cells holds the digits 1 to N, each once. Equal digits never touch,
# orthogonally or diagonally. Givens stay as they are.

const ERROR_OUT_OF_RANGE := "digit_out_of_range"
const ERROR_REGION_REPEAT := "region_repeat"
const ERROR_TOUCHING := "touching_equal"
const ERROR_GIVEN_CHANGED := "given_changed"
const ERROR_GIVEN_MISSING := "given_missing"


static func neighbors(w: int, h: int, index: int) -> Array:
	var out: Array = []
	var x := index % w
	var y := int(index / w)
	for dy in [-1, 0, 1]:
		for dx in [-1, 0, 1]:
			if dx == 0 and dy == 0:
				continue
			var nx: int = x + dx
			var ny: int = y + dy
			if nx >= 0 and ny >= 0 and nx < w and ny < h:
				out.append(ny * w + nx)
	return out


static func region_sizes(regions: Array) -> Dictionary:
	var sizes := {}
	for region_id in regions:
		sizes[region_id] = int(sizes.get(region_id, 0)) + 1
	return sizes


# True when putting digit v in cell i would repeat it in the region or touch an equal digit.
# The cell's own current value is ignored.
static func conflicts(w: int, h: int, regions: Array, values: Array, i: int, v: int) -> bool:
	for j in range(values.size()):
		if j != i and int(values[j]) == v and regions[j] == regions[i]:
			return true
	for j in neighbors(w, h, i):
		if int(values[j]) == v:
			return true
	return false


# Lists every rule the board breaks. Blank cells are not errors; a blank given is.
static func check_values(puzzle: Dictionary, values: Array) -> Array:
	var w: int = puzzle["w"]
	var h: int = puzzle["h"]
	var regions: Array = puzzle["regions"]
	var givens: Array = puzzle["givens"]
	var sizes := region_sizes(regions)
	var errors: Array = []
	for i in range(w * h):
		var v := int(values[i])
		var g := int(givens[i])
		if g != 0 and v == 0:
			_add_once(errors, ERROR_GIVEN_MISSING)
		if g != 0 and v != 0 and v != g:
			_add_once(errors, ERROR_GIVEN_CHANGED)
		if v == 0:
			continue
		if v < 1 or v > int(sizes[regions[i]]):
			_add_once(errors, ERROR_OUT_OF_RANGE)
			continue
		for j in range(w * h):
			if j != i and int(values[j]) == v and regions[j] == regions[i]:
				_add_once(errors, ERROR_REGION_REPEAT)
		for j in neighbors(w, h, i):
			if int(values[j]) == v:
				_add_once(errors, ERROR_TOUCHING)
	return errors


static func is_complete(puzzle: Dictionary, values: Array) -> bool:
	for v in values:
		if int(v) == 0:
			return false
	return check_values(puzzle, values).is_empty()


static func _add_once(errors: Array, code: String) -> void:
	if not errors.has(code):
		errors.append(code)
