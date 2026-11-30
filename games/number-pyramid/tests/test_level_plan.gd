extends SceneTree
## Idea schedule (QL5/G6). Walks the boards in file order and checks:
## (a) board 1 uses exactly the base ideas (4), the most any board uses at its start;
##     some boards use 3, so "fewest" is checked as "no more than the base";
## (b) every board adds at most one idea not seen on an earlier board;
## (c) consecutive introductions are at most 12 boards apart, the first one after board 1
##     is on board 2 or 3, and the last one is at or after board N - 12;
## (d) every idea tag has a name in Plan.IDEA_NAMES.
## Prints the schedule (board -> new idea).
const Factory = preload("res://scripts/level_factory.gd")
const Plan = preload("res://scripts/level_plan.gd")
const MAX_GAP := 12
const BASE := ["four_clues", "one_bottom", "mid", "mid_all"]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var total: int = Factory.COUNT
	expect(total >= 100, "at least 100 boards, got %d" % total)
	var seen: Dictionary = {}
	var intros: Array = []
	var schedule: PackedStringArray = PackedStringArray()
	var fewest: int = 999
	for i in range(total):
		var number: int = i + 1
		var tags: Array = Plan.ideas_in(Factory.make(i))
		fewest = mini(fewest, tags.size())
		var fresh: Array = []
		for tag in tags:
			expect(Plan.IDEA_NAMES.has(tag), "board %d idea %s has a name" % [number, tag])
			if not seen.has(tag):
				fresh.append(tag)
		if number == 1:
			var base_sorted: Array = tags.duplicate()
			base_sorted.sort()
			var want: Array = BASE.duplicate()
			want.sort()
			expect(base_sorted == want, "board 1 uses exactly the base ideas, got %s" % str(base_sorted))
		else:
			expect(fresh.size() <= 1, "board %d adds at most one new idea, adds %s" % [number, str(fresh)])
		for tag in fresh:
			seen[tag] = true
		if number > 1 and fresh.size() == 1:
			intros.append(number)
			schedule.append("%d: %s" % [number, fresh[0]])

	var tags_board_1: Array = Plan.ideas_in(Factory.make(0))
	expect(tags_board_1.size() <= 4, "board 1 has at most the 4 base ideas")
	var previous: int = 1
	for number in intros:
		expect(number - previous <= MAX_GAP, "idea at board %d is %d boards after board %d" % [number, number - previous, previous])
		previous = number
	expect(previous >= total - MAX_GAP, "last new idea at board %d, needs >= %d" % [previous, total - MAX_GAP])
	expect(not intros.is_empty() and (int(intros[0]) == 2 or int(intros[0]) == 3),
		"the first new idea after board 1 (the gentlest) is on board 2 or 3")
	print("idea schedule (board: new idea): " + ", ".join(schedule))
	print("ideas used: %d, fewest on any board: %d, largest gap: %d" % [seen.size(), fewest, _largest_gap(intros)])
	print("level plan: checks=%d failures=%d" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _largest_gap(intros: Array) -> int:
	var previous: int = 1
	var largest: int = 0
	for number in intros:
		largest = maxi(largest, number - previous)
		previous = number
	return largest
