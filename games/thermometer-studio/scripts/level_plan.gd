extends RefCounted
## Idea tags a board uses (LEVEL_ROUND_BRIEF L5). Tags are computed from the board data
## (tubes, row totals and column totals), not from the board's position. The same rules
## are in ideas_of() in tools/levelgen/thermometer-studio.py; keep them in step.

const IDEA_NAMES := {
	"zero_line": "a row or column total of 0, so its cells stay empty", # z4: not ui
	"full_line": "a row or column total of 4, so its cells all fill", # z4: not ui
	"double_zero": "two empty rows or columns at once", # z4: not ui
	"double_full": "two full rows or columns at once", # z4: not ui
	"sparse": "five or fewer filled cells in all", # z4: not ui
	"half_full": "exactly eight filled cells", # z4: not ui
	"dense": "eleven or more filled cells in all", # z4: not ui
	"spread": "row and column totals that differ by four or more", # z4: not ui
	"many_up": "four or more thermometers whose tips point up", # z4: not ui
	"many_left": "four or more thermometers whose tips point left", # z4: not ui
	"many_right": "four or more thermometers whose tips point right", # z4: not ui
}


static func ideas_in(level: Dictionary) -> Array:
	var rows: Array = level["rows"]
	var cols: Array = level["cols"]
	var tags: Array = []
	var zeros: int = 0
	var fulls: int = 0
	var lowest: int = 99
	var highest: int = -99
	var filled: int = 0
	for total in rows:
		filled += int(total)
	for total in rows + cols:
		var value: int = int(total)
		lowest = mini(lowest, value)
		highest = maxi(highest, value)
		if value == 0:
			zeros += 1
		elif value == 4:
			fulls += 1
	if zeros > 0:
		tags.append("zero_line")
	if fulls > 0:
		tags.append("full_line")
	if zeros >= 2:
		tags.append("double_zero")
	if fulls >= 2:
		tags.append("double_full")
	if filled <= 5:
		tags.append("sparse")
	if filled == 8:
		tags.append("half_full")
	if filled >= 11:
		tags.append("dense")
	if highest - lowest >= 4:
		tags.append("spread")
	var up: int = 0
	var left: int = 0
	var right: int = 0
	for tube in level["tubes"]:
		var bulb: int = int(tube[0])
		var tip: int = int(tube[1])
		var dr: int = int(tip / 4) - int(bulb / 4)
		var dc: int = tip % 4 - bulb % 4
		if dr < 0:
			up += 1
		elif dr > 0:
			pass
		elif dc < 0:
			left += 1
		elif dc > 0:
			right += 1
	if up >= 4:
		tags.append("many_up")
	if left >= 4:
		tags.append("many_left")
	if right >= 4:
		tags.append("many_right")
	return tags
