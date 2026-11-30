extends SceneTree
## Idea schedule (checklist L5, G6). Walks boards 1..COUNT in order, prints the schedule
## (board: the idea it introduces) and checks that:
##   (a) board 1 has the fewest ideas of all boards;
##   (b) each board adds at most one idea not seen on an earlier board;
##   (c) the gap between consecutive boards that add an idea is at most 12, and the last
##       idea appears at or after board COUNT - 12;
##   (d) every idea used has a name in LevelPlan.IDEA_NAMES.
const Factory = preload("res://scripts/level_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

const MAX_GAP: int = 12

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("level plan watchdog")
		quit(1))
	_run()


func _run() -> void:
	var count: int = Factory.COUNT
	var tags_by_board: Array = []
	for index in range(count):
		tags_by_board.append(LevelPlan.ideas_in(Factory.make(index)))

	var fewest: bool = true
	for index in range(1, count):
		if tags_by_board[index].size() < tags_by_board[0].size():
			fewest = false
	expect(fewest, "board 1 has the fewest ideas (%d)" % tags_by_board[0].size())

	var seen: Dictionary = {}
	var intro_boards: Array = []
	var schedule: PackedStringArray = PackedStringArray()
	for index in range(count):
		var fresh: Array = []
		for tag in tags_by_board[index]:
			if not seen.has(tag):
				fresh.append(tag)
		expect(fresh.size() <= 1, "board %d adds at most one new idea (found %s)" % [index + 1, str(fresh)])
		if fresh.size() == 1:
			intro_boards.append(index + 1)
			schedule.append("%d: %s" % [index + 1, fresh[0]])
		for tag in tags_by_board[index]:
			seen[tag] = true

	print("idea schedule (board: new idea): " + ", ".join(schedule))
	print("ideas used: %d over %d boards" % [seen.size(), count])

	var previous: int = 1
	var largest_gap: int = 0
	for board in intro_boards:
		largest_gap = maxi(largest_gap, int(board) - previous)
		previous = int(board)
	expect(not intro_boards.is_empty(), "at least one idea is introduced")
	# H4: the first new idea arrives on board 2 or 3, so a new player meets it early.
	expect(not intro_boards.is_empty() and int(intro_boards[0]) <= 3 and int(intro_boards[0]) >= 2,
		"the first new idea is on board 2 or 3 (found %s)" % str(intro_boards.slice(0, 1)))
	expect(largest_gap <= MAX_GAP, "ideas arrive at most %d boards apart (largest gap %d)" % [MAX_GAP, largest_gap])
	if not intro_boards.is_empty():
		var last: int = int(intro_boards[-1])
		expect(last >= count - MAX_GAP, "the last idea is at or after board %d (found %d)" % [count - MAX_GAP, last])

	for tag in seen:
		expect(LevelPlan.IDEA_NAMES.has(tag), "idea %s has a name" % tag)

	print("Level plan: checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)
