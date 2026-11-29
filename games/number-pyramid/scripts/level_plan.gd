extends RefCounted
## Idea tags for each board, computed from the printed clues (QL5/G6). Mirrors
## ideas_of() in tools/levelgen/number-pyramid.py; the two must agree.

const IDEA_NAMES := {
	"four_clues": "Four printed clues in all",
	"five_clues": "Five printed clues in all",
	"six_clues": "Six printed clues in all",
	"seven_clues": "Seven printed clues in all",
	"no_bottom": "No foundation digit printed; all four come from the sums",
	"one_bottom": "One foundation digit printed",
	"two_bottom": "Two foundation digits printed",
	"three_bottom": "Three foundation digits printed",
	"mid": "A sum printed on the middle row",
	"mid_all": "All three middle-row sums printed",
	"row2": "A sum printed on the second row from the top",
	"row2_both": "Both second-row sums printed",
	"apex": "The top stone printed",
	"outer_pair": "Both end foundation stones printed",
	"small_mid": "A middle-row sum of 4 or less",
	"big_mid": "A middle-row sum of 15 or more",
	"big_row2": "A second-row sum of 30 or more",
	"big_apex": "A top sum of 50 or more",
	"apex_small": "A top sum of 20 or less",
	"nine_bottom": "A foundation digit of 9 printed",
}

const DENSITY := {4: "four_clues", 5: "five_clues", 6: "six_clues", 7: "seven_clues"}
const BOTTOM_COUNT := ["no_bottom", "one_bottom", "two_bottom", "three_bottom"]


static func ideas_in(level: Dictionary) -> Array:
	var pos: Dictionary = {}
	for pair in level["clues"]:
		pos[int(pair[0])] = int(pair[1])
	var tags: Array = []
	if DENSITY.has(pos.size()):
		tags.append(DENSITY[pos.size()])
	var bottoms := 0
	var nine_bottom := false
	for p in pos:
		if p < 4:
			bottoms += 1
			if pos[p] == 9:
				nine_bottom = true
	if bottoms < BOTTOM_COUNT.size():
		tags.append(BOTTOM_COUNT[bottoms])
	if pos.has(4) or pos.has(5) or pos.has(6):
		tags.append("mid")
	if pos.has(4) and pos.has(5) and pos.has(6):
		tags.append("mid_all")
	if pos.has(7) or pos.has(8):
		tags.append("row2")
	if pos.has(7) and pos.has(8):
		tags.append("row2_both")
	if pos.has(9):
		tags.append("apex")
	if pos.has(0) and pos.has(3):
		tags.append("outer_pair")
	if _any_at(pos, [4, 5, 6], func(v: int) -> bool: return v <= 4):
		tags.append("small_mid")
	if _any_at(pos, [4, 5, 6], func(v: int) -> bool: return v >= 15):
		tags.append("big_mid")
	if _any_at(pos, [7, 8], func(v: int) -> bool: return v >= 30):
		tags.append("big_row2")
	if pos.has(9) and pos[9] >= 50:
		tags.append("big_apex")
	if pos.has(9) and pos[9] <= 20:
		tags.append("apex_small")
	if nine_bottom:
		tags.append("nine_bottom")
	return tags


static func _any_at(pos: Dictionary, positions: Array, test: Callable) -> bool:
	for p in positions:
		if pos.has(p) and test.call(pos[p]):
			return true
	return false
