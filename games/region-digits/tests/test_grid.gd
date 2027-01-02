extends SceneTree
# Rules of the board: neighbours, digit limits per region, repeats, touching digits, givens, completeness.

const Grid := preload("res://scripts/suguru/grid.gd")

var _checks := 0
var _failures := 0


func _check(ok: bool, label: String) -> void:
	_checks += 1
	if not ok:
		_failures += 1
		printerr("FAIL: " + label)


func _fixture() -> Dictionary:
	# 3x3 board. Region 0 = five cells (digits 1-5), region 1 = four cells (digits 1-4).
	return {
		"w": 3,
		"h": 3,
		"regions": [0, 0, 0, 0, 0, 1, 1, 1, 1],
		"givens": [2, 4, 0, 0, 0, 2, 1, 0, 0],
		"solution": [2, 4, 1, 3, 5, 2, 1, 4, 3],
	}


func _init() -> void:
	var puzzle := _fixture()
	var solved: Array = puzzle["solution"]

	var corner: Array = Grid.neighbors(3, 3, 0)
	corner.sort()
	_check(corner == [1, 3, 4], "corner cell has three neighbours")

	var centre: Array = Grid.neighbors(3, 3, 4)
	centre.sort()
	_check(centre == [0, 1, 2, 3, 5, 6, 7, 8], "centre cell has eight neighbours")

	_check(Grid.check_values(puzzle, solved).is_empty(), "known solution has no errors")
	_check(Grid.is_complete(puzzle, solved), "known solution is complete")

	var blank: Array = [2, 4, 0, 0, 0, 2, 1, 0, 0]
	_check(Grid.check_values(puzzle, blank).is_empty(), "blank cells are not errors")
	_check(not Grid.is_complete(puzzle, blank), "a board with blanks is not complete")

	var repeat: Array = solved.duplicate()
	repeat[2] = 2
	_check(Grid.check_values(puzzle, repeat).has("region_repeat"), "a digit repeated inside a region is reported")
	_check(Grid.check_values(puzzle, repeat).has("touching_equal"), "equal digits that touch are reported")

	var too_big: Array = solved.duplicate()
	too_big[7] = 5
	_check(Grid.check_values(puzzle, too_big).has("digit_out_of_range"), "a digit above the region size is reported")

	var moved_given: Array = solved.duplicate()
	moved_given[0] = 5
	_check(Grid.check_values(puzzle, moved_given).has("given_changed"), "changing a given digit is reported")

	print("test_grid: %d checks, %d failures" % [_checks, _failures])
	quit(1 if _failures > 0 else 0)
