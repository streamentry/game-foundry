extends SceneTree
## Idea schedule for the 130 boards (QA L5: one idea at a time; G6: ideas keep arriving).
## Ideas are computed from each board's data by scripts/level_plan.gd. Checks:
##   (a) board 1 has the fewest ideas of all boards,
##   (b) every board adds at most one idea not seen on an earlier board,
##   (c) consecutive boards that add an idea are at most 12 apart, the first new idea after
##       board 1 is on board 2 or 3, and the last new idea is at or after board N - 12,
##   (d) every idea has a plain description in IDEA_NAMES.
## Prints the schedule (board -> new idea) and the idea list.

const Factory = preload("res://scripts/level_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

const GAP_LIMIT := 12

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	var count: int = Factory.COUNT
	var tags_per_board: Array = []
	for index in range(count):
		var level := Factory.make(index)
		level["solution"] = Factory.reference_solution(index)
		tags_per_board.append(LevelPlan.ideas_in(level))

	var fewest := true
	for index in range(count):
		if tags_per_board[0].size() > tags_per_board[index].size():
			fewest = false
	expect(fewest, "board 1 has the fewest ideas (%d)" % tags_per_board[0].size())

	var seen: Dictionary = {}
	var introductions: Array = []
	for index in range(count):
		var fresh: Array = []
		for tag in tags_per_board[index]:
			if not seen.has(tag):
				fresh.append(tag)
				seen[tag] = true
		expect(fresh.size() <= 1, "board %d adds at most one idea (%s)" % [index + 1, ", ".join(PackedStringArray(fresh))])
		if not fresh.is_empty():
			introductions.append(index + 1)
			print("board %3d  new idea: %-15s %s" % [index + 1, fresh[0], LevelPlan.IDEA_NAMES.get(fresh[0], "?")])

	for tag in seen.keys():
		expect(LevelPlan.IDEA_NAMES.has(tag), "idea %s has a plain description" % tag)

	expect(not introductions.is_empty() and int(introductions[0]) <= GAP_LIMIT,
		"first new idea is within board %d" % GAP_LIMIT)
	expect(introductions.size() > 1 and (int(introductions[1]) == 2 or int(introductions[1]) == 3),
		"the first new idea after board 1 (the gentlest) is on board 2 or 3")
	for i in range(1, introductions.size()):
		var gap: int = int(introductions[i]) - int(introductions[i - 1])
		expect(gap <= GAP_LIMIT, "gap %d between boards %d and %d is at most %d" % [
			gap, introductions[i - 1], introductions[i], GAP_LIMIT])
	var last: int = int(introductions[introductions.size() - 1]) if not introductions.is_empty() else 0
	expect(last >= count - GAP_LIMIT, "last new idea (board %d) is at or after board %d" % [last, count - GAP_LIMIT])

	print("ideas: %d of %d described; introduced on boards %s" % [
		seen.size(), LevelPlan.IDEA_NAMES.size(), str(introductions)])
	print("level plan: checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
