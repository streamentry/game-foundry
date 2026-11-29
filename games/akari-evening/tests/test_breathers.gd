extends SceneTree
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")
## Difficulty score (see DESIGN.md, Level plan): open squares + lamps + 2 per idea,
## where open squares = size*size - numbered walls.
const SCORE_PER_IDEA := 2
## Breathers sit at 9, 18, 27, ... up to the last board (QA checklist L6).
const BREATHER_STEP := 9

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func score_of(index: int) -> int:
	var puzzle: Dictionary = Factory.make(index)
	var n: int = int(puzzle["size"])
	var lamps: Array = Rules.lamps(Factory.reference_solution(index))
	puzzle["lamps"] = lamps
	var ideas: Array = LevelPlan.ideas_in(puzzle)
	return n * n - (puzzle["walls"] as Array).size() + lamps.size() + SCORE_PER_IDEA * ideas.size()


## p is 1-based. A breather scores below the mean of the 4 boards before it in the
## same size band, and below the board after it.
func is_breather(scores: Array, sizes: Array, p: int) -> bool:
	var i: int = p - 1
	if i < 4 or i + 1 >= scores.size():
		return false
	var before: int = 0
	var same_band: int = 0
	for k in range(i - 4, i):
		if int(sizes[k]) == int(sizes[i]):
			before += int(scores[k])
			same_band += 1
	if same_band < 4:
		return false
	return int(scores[i]) * 4 < before and scores[i] < scores[i + 1]


func _initialize() -> void:
	var count: int = Factory.COUNT
	var scores: Array = []
	var sizes: Array = []
	for index in range(count):
		scores.append(score_of(index))
		sizes.append(int(Factory.make(index)["size"]))
	print("scores by board 1..%d: %s" % [count, str(scores)])

	var easier: int = 0
	for index in range(count):
		if scores[index] < scores[0]:
			easier += 1
	expect(easier <= 2, "board 1 is among the 3 easiest (score %d, %d boards easier)" % [scores[0], easier])

	var breather_list: Array = []
	var p: int = BREATHER_STEP
	while p <= count:
		expect(is_breather(scores, sizes, p), "board %d is a breather" % p)
		breather_list.append("%d (score %d)" % [p, scores[p - 1]])
		p += BREATHER_STEP
	print("breathers: %s" % ", ".join(breather_list))

	print("Breathers: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
