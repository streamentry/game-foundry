extends RefCounted
## Pure play-flow helpers (no scene). Host: main.gd. Tests: tests/test_flow.gd.

## Pitch steps for the line-balanced chime: a major pentatonic ladder, so each
## balanced line on a page sounds one step higher than the last.
const LADDER: Array[float] = [1.0, 1.125, 1.25, 1.5, 1.6667, 2.0, 2.25, 2.5]


## Pitch for the k-th balanced line on a page (k counts from 1); clamps at the top.
static func ladder_pitch(k: int) -> float:
	return LADDER[clampi(k - 1, 0, LADDER.size() - 1)]


## After a number is written into blank `from`, the empty blank to select next, or -1
## when every blank is filled. Prefers a blank that shares a line with `from`, then the
## one whose lines have the fewest gaps (the most constrained, so the clearest next
## deduction), then reading order after `from`.
static func next_blank(puzzle: Dictionary, eqs: Array, assign: Array, from: int) -> int:
	var blanks: Array = puzzle.get("blanks", [])
	var count := assign.size()
	if count == 0 or blanks.size() != count:
		return -1
	var blank_of := {}
	for b in count:
		blank_of[_key(blanks[b])] = b
	var gaps: Array = []
	var lines_of := {}
	for e in eqs.size():
		var g := 0
		for cell in eqs[e]["cells"]:
			var b: int = int(blank_of.get(_key(cell), -1))
			if b < 0:
				continue
			if not lines_of.has(b):
				lines_of[b] = []
			lines_of[b].append(e)
			if int(assign[b]) < 0:
				g += 1
		gaps.append(g)
	var from_lines: Array = lines_of.get(from, [])
	var best := -1
	var best_score := 1 << 30
	for b in count:
		if int(assign[b]) >= 0:
			continue
		var shares := false
		var fewest := 99
		for e in lines_of.get(b, []):
			if from_lines.has(e):
				shares = true
			fewest = mini(fewest, int(gaps[e]))
		var order := posmod(b - from, count)
		var score := (0 if shares else 100000) + fewest * 1000 + order
		if score < best_score:
			best_score = score
			best = b
	return best


static func _key(cell: Variant) -> int:
	return int(cell[0]) * 1000 + int(cell[1])
