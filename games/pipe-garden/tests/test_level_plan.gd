extends SceneTree
## Idea schedule for the whole board list. Walks boards 1..COUNT in order and checks that
## ideas arrive one at a time, keep arriving, and are all named. Prints the schedule.

const Factory = preload("res://scripts/level_factory.gd")
const Plan = preload("res://scripts/level_plan.gd")
const MAX_GAP := 12

var checks := 0
var failures := 0

func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)

func _board(index: int) -> Dictionary:
	var board: Dictionary = Factory.make(index)
	board["solution"] = Factory.reference_solution(index)
	return board

func _initialize() -> void:
	var count: int = Factory.COUNT
	var tags_by_board: Array = []
	for i in range(count):
		tags_by_board.append(Plan.ideas_in(_board(i)))

	# (a) board 1 has the fewest ideas.
	var fewest: int = 1 << 20
	for tags in tags_by_board:
		fewest = mini(fewest, (tags as Array).size())
	expect((tags_by_board[0] as Array).size() == fewest,
		"board 1 has the fewest ideas (%d, fewest is %d)" % [(tags_by_board[0] as Array).size(), fewest])

	# (b) each board adds at most one idea not seen on an earlier board; (c) collect the
	# boards that add one.
	var seen: Dictionary = {}
	var new_at: Array = []
	for i in range(count):
		var added: Array = []
		for tag in tags_by_board[i]:
			if not seen.has(tag):
				added.append(tag)
				seen[tag] = true
		expect(added.size() <= 1, "board %d adds at most one idea (adds %s)" % [i + 1, str(added)])
		if added.size() == 1:
			new_at.append(i + 1)
			print("board %3d  introduces %-20s %s" % [i + 1, str(added[0]),
				str(Plan.IDEA_NAMES.get(str(added[0]), "UNNAMED"))])

	expect(not new_at.is_empty() and int(new_at[0]) <= MAX_GAP + 1,
		"the first new idea arrives within %d boards of board 1" % (MAX_GAP + 1))
	for k in range(new_at.size() - 1):
		var gap: int = int(new_at[k + 1]) - int(new_at[k])
		expect(gap <= MAX_GAP, "ideas at boards %d and %d are %d apart (max %d)"
			% [int(new_at[k]), int(new_at[k + 1]), gap, MAX_GAP])
	expect(not new_at.is_empty() and int(new_at[new_at.size() - 1]) >= count - MAX_GAP,
		"the last new idea is at board %d or later (found %s)"
		% [count - MAX_GAP, str(new_at.back() if not new_at.is_empty() else "none")])

	# (d) every tag has a name.
	for tag in seen:
		expect(Plan.IDEA_NAMES.has(tag), "idea %s has a name" % str(tag))

	print("Pipe Garden idea schedule: %d boards, %d ideas, %d checks, %d failures"
		% [count, seen.size(), checks, failures])
	quit(0 if failures == 0 else 1)
