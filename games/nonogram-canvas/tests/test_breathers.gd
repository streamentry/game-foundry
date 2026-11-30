extends SceneTree
## Nonogram breathers: board 1 is among the 3 easiest, and every 8-10 boards there is
## an easier "breather" board. Difficulty score (same formula as
## tools/levelgen/nonogram-canvas.py difficulty()):
##   score = size * 1000 + min(rounds, 9) * 100 + clue_runs + 20 * ideas
## size = side length, rounds = passes of line-by-line deduction from a blank board
## until every square is known (9 when line logic stalls), clue_runs = number of
## filled runs across all row and column clues, plus 20 per idea the board uses
## (score = size * 1000 + min(rounds, 9) * 100 + clue_runs + 20 * ideas). Lower is easier.
## Breather rule: score is lower than the average of the 4 boards before it AND lower
## than the board after it. Across the 5x5 to 6x6 boundary the 4 prior boards are
## restricted to the same size band, since size dominates the score there.

const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const LevelPlan = preload("res://scripts/level_plan.gd")

const UNSOLVED_ROUNDS := 9
const WINDOWS := [[8, 10], [17, 19], [26, 28], [35, 37], [44, 46], [53, 55], [62, 64], [71, 73], [80, 82], [89, 91], [98, 100], [107, 109], [116, 118], [125, 127]]

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var scores: Array = []
	var sizes: Array = []
	var rounds_list: Array = []
	for index in range(Factory.COUNT):
		var level := Factory.make(index)
		var rounds: int = _rounds(level)
		var size: int = Rules.side(level)
		var runs: int = 0
		for clue in level["rows"]:
			runs += clue.size()
		for clue in level["cols"]:
			runs += clue.size()
		var capped: int = UNSOLVED_ROUNDS if rounds == -1 else min(rounds, UNSOLVED_ROUNDS)
		level["solution"] = Factory.reference_solution(index)
		scores.append(size * 1000 + capped * 100 + runs + 20 * LevelPlan.ideas_in(level).size())
		sizes.append(size)
		rounds_list.append(rounds)

	for index in range(Factory.COUNT):
		print("board %2d %s score=%d rounds=%s" % [
			index + 1, Factory.make(index)["name"], scores[index],
			"none" if rounds_list[index] == -1 else str(rounds_list[index])])

	var rank := 1
	for index in range(1, Factory.COUNT):
		if scores[index] < scores[0]:
			rank += 1
	expect(rank <= 3, "board 1 is among the 3 easiest (rank %d)" % rank)

	for window in WINDOWS:
		var found: int = -1
		for p in range(window[0], window[1] + 1):
			if _is_breather(scores, sizes, p):
				found = p
				break
		expect(found != -1, "a breather exists in boards %d-%d" % [window[0], window[1]])
		if found != -1:
			print("breather window %d-%d: board %d score=%d" % [window[0], window[1], found, scores[found - 1]])

	# Ramp (QA checklist L4): no board is a spike. Board i is a spike when its score is above
	# max(1.25 * next, next + 1), next = the hardest of the five boards after it.
	var spikes: int = 0
	var worst: float = 0.0
	for i in range(scores.size() - 5):
		var next: int = 0
		for k in range(1, 6):
			next = maxi(next, int(scores[i + k]))
		var score: int = int(scores[i])
		worst = maxf(worst, float(score) / float(maxi(next, 1)))
		if float(score) > maxf(1.25 * float(next), float(next + 1)):
			spikes += 1
			push_error("spike at board %d (score %d, next max %d)" % [i + 1, score, next])
	print("nonogram-canvas ramp spikes=%d worst_ratio=%.3f" % [spikes, worst])
	expect(spikes == 0, "no ramp spike (%d found)" % spikes)

	quit(1 if failures > 0 else 0)


## True when board p (1-based) is easier than the average of up to 4 prior boards
## (same size band only) and easier than the next board.
func _is_breather(scores: Array, sizes: Array, p: int) -> bool:
	var i: int = p - 1
	if i < 1 or i + 1 >= scores.size():
		return false
	var prior: Array = []
	for j in range(max(0, i - 4), i):
		if sizes[j] == sizes[i]:
			prior.append(scores[j])
	if prior.is_empty():
		return false
	var total: int = 0
	for value in prior:
		total += int(value)
	var average: float = float(total) / prior.size()
	return float(scores[i]) < average and scores[i] < scores[i + 1]


## Passes of line deduction from a blank board until every square is known.
## Returns -1 when line logic stalls before the board is finished.
func _rounds(level: Dictionary) -> int:
	var n: int = Rules.side(level)
	var rows: Array = level["rows"]
	var cols: Array = level["cols"]
	var grid: Array = []
	for r in range(n):
		var blank_row: Array = []
		blank_row.resize(n)
		blank_row.fill(0)
		grid.append(blank_row)
	for rnd in range(1, 2 * n * n + 1):
		var changed: bool = false
		for r in range(n):
			var forced: Array = Hints._forced(rows[r], grid[r].duplicate())
			for c in range(n):
				if int(forced[c]) != 0 and int(grid[r][c]) != int(forced[c]):
					grid[r][c] = int(forced[c])
					changed = true
		for c in range(n):
			var known: Array = []
			for r in range(n):
				known.append(int(grid[r][c]))
			var forced_col: Array = Hints._forced(cols[c], known)
			for r in range(n):
				if int(forced_col[r]) != 0 and int(grid[r][c]) != int(forced_col[r]):
					grid[r][c] = int(forced_col[r])
					changed = true
		var all_known: bool = true
		for r in range(n):
			for c in range(n):
				if int(grid[r][c]) == 0:
					all_known = false
		if all_known:
			return rnd
		if not changed:
			return -1
	return -1
