extends SceneTree
## Level plan guard (ideas one at a time, ideas keep arriving). Walks the boards in
## play order and checks: (a) board 1 has the fewest idea tags, (b) each board adds at
## most one idea not seen before, (c) new ideas arrive at most 12 boards apart and the
## last one at or after board N - 12, (d) every idea has a plain-language name.
## Prints the idea schedule. Mirrors tools/levelgen/futoshiki-terrace.py (ideas_of).
const Factory = preload("res://scripts/level_factory.gd")
const Plan = preload("res://scripts/level_plan.gd")
const MAX_GAP: int = 12

var count: int = 0
var errors: int = 0


func expect(ok: bool, note: String) -> void:
	count += 1
	if not ok:
		errors += 1
		push_error("FAIL: " + note)


func _initialize() -> void:
	var total: int = Factory.COUNT
	var seen: Dictionary = {}
	var fewest: int = 1000
	var board_one_tags: int = 0
	var introductions: Array = []  # [board number, idea]

	for index in range(total):
		var tags: Array = Plan.ideas_in(Factory.make(index))
		if index == 0:
			board_one_tags = tags.size()
		fewest = mini(fewest, tags.size())
		var fresh: Array = []
		for tag in tags:
			if not seen.has(tag):
				fresh.append(tag)
			expect(Plan.IDEA_NAMES.has(tag), "board %d idea %s has a name" % [index + 1, tag])
		expect(fresh.size() <= 1, "board %d adds at most one idea (adds %s)" % [index + 1, str(fresh)])
		for tag in fresh:
			introductions.append([index + 1, tag])
		for tag in tags:
			seen[tag] = true

	expect(board_one_tags == fewest, "board 1 has the fewest ideas (%d, fewest %d)" % [board_one_tags, fewest])
	expect(not introductions.is_empty() and int(introductions[0][0]) == 1, "board 1 introduces an idea")
	expect(introductions.size() > 1 and int(introductions[1][0]) <= 3,
		"the first new idea after board 1 is on board 2 or 3 (board %d)" % (int(introductions[1][0]) if introductions.size() > 1 else 0))

	var previous: int = 0
	for item in introductions:
		var board: int = int(item[0])
		expect(board - previous <= MAX_GAP, "new idea at board %d comes within %d boards of the last" % [board, MAX_GAP])
		previous = board
	expect(previous >= total - MAX_GAP, "last new idea (board %d) at or after board %d" % [previous, total - MAX_GAP])
	expect(seen.size() == Plan.IDEA_NAMES.size(), "every named idea appears on some board (%d of %d)" % [seen.size(), Plan.IDEA_NAMES.size()])

	print("futoshiki-terrace idea schedule (board: new idea):")
	for item in introductions:
		print("  %3d  %s" % [int(item[0]), str(item[1])])
	print("futoshiki-terrace level plan: %d checks, %d failures" % [count, errors])
	quit(0 if errors == 0 else 1)
