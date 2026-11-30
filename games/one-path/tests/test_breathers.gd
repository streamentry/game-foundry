extends SceneTree
## Breathers (QA checklist L6, DESIGN.md Level plan). Difficulty score of a board =
## lines + 2 per idea (LevelPlan.ideas_in). Boards 9, 18, 27, ... up to the last board
## score below the mean of the 4 boards before them, and below the board after.
## Board 1 is among the 3 easiest.
const Factory = preload("res://scripts/graph_factory.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")
const BREATHER_STEP := 9
const SCORE_PER_IDEA := 2

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func score_of(index: int) -> int:
	var puzzle: Dictionary = Factory.make(index)
	var lines: int = (puzzle["edges"] as Array).size()
	return lines + SCORE_PER_IDEA * LevelPlan.ideas_in(puzzle).size()


## p is 1-based. Compares with the 4 boards before p that have the same dot count.
func is_breather(scores: Array, p: int) -> bool:
	var i: int = p - 1
	if i < 4 or i + 1 >= scores.size():
		return false
	var before: int = 0
	for k in range(i - 4, i):
		before += int(scores[k])
	return int(scores[i]) * 4 < before and int(scores[i]) < int(scores[i + 1])


func _initialize() -> void:
	var count: int = Factory.COUNT
	var scores: Array = []
	for index in range(count):
		scores.append(score_of(index))
	print("scores by board 1..%d: %s" % [count, str(scores)])

	var easier: int = 0
	for index in range(count):
		if scores[index] < scores[0]:
			easier += 1
	expect(easier <= 2, "board 1 is among the 3 easiest (score %d, %d boards easier)" % [scores[0], easier])

	var breather_list: Array = []
	var p: int = BREATHER_STEP
	while p <= count:
		expect(is_breather(scores, p), "board %d is a breather" % p)
		breather_list.append("%d (score %d)" % [p, scores[p - 1]])
		p += BREATHER_STEP
	print("breathers: %s" % ", ".join(breather_list))

	print("Breathers: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
