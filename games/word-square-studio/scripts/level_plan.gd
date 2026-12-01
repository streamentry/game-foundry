extends RefCounted
## Idea tags for word-square boards (level plan: one new idea at a time, ideas keep
## arriving). ideas_in() reads the board data: its shown cards, and its unique square,
## found by search. The same rules are in tools/levelgen/word-square-studio.py (ideas_of).

## Used by the level-plan tests and the generator only; no player sees these labels.
const IDEA_NAMES := {
	"size4": "4x4 squares", # z4: not ui
	"decoy_1": "one spare card", # z4: not ui
	"decoy_2": "two spare cards", # z4: not ui
	"decoy_3": "three spare cards", # z4: not ui
	"decoy_top": "a spare card that starts like the top row", # z4: not ui
	"double_letter": "a word with a double letter", # z4: not ui
	"answer_double": "a double letter in the answer", # z4: not ui
	"diag_repeat": "a repeated letter on the diagonal", # z4: not ui
	"shared_start": "two cards that start with the same letter", # z4: not ui
	"shared_end": "two cards that end with the same letter", # z4: not ui
	"rare_J": "the letter J", # z4: not ui
	"rare_K": "the letter K", # z4: not ui
	"rare_Q": "the letter Q", # z4: not ui
	"rare_V": "the letter V", # z4: not ui
	"rare_X": "the letter X", # z4: not ui
	"rare_Z": "the letter Z", # z4: not ui
}

const RARE_LETTERS := ["J", "K", "Q", "V", "X", "Z"]


## Sorted idea tags of one board. An unsolvable board returns no tags.
static func ideas_in(level: Dictionary) -> Array:
	var size: int = int(level.get("size", 0))
	var words: Array = level.get("words", [])
	var rows: Array = solution_rows(level)
	var tags: Array = []
	if size == 0 or rows.size() != size:
		return tags
	var answer: Dictionary = {}
	for row in rows:
		answer[row] = true
	if size == 4:
		tags.append("size4")
	var spare: int = words.size() - size
	if spare >= 1 and spare <= 3:
		tags.append("decoy_%d" % spare)
	if _has_spare_starting_like_top(words, answer, rows):
		tags.append("decoy_top")
	if _any_double(words):
		tags.append("double_letter")
	if _any_double(rows):
		tags.append("answer_double")
	if _diagonal_repeats(rows, size):
		tags.append("diag_repeat")
	if _shares_edge_letter(words, 0):
		tags.append("shared_start")
	if _shares_edge_letter(words, -1):
		tags.append("shared_end")
	for letter in RARE_LETTERS:
		if _any_contains(words, letter):
			tags.append("rare_" + letter)
	tags.sort()
	return tags


## The unique square of the board as row words (empty when there is none).
static func solution_rows(level: Dictionary) -> Array:
	var size: int = int(level.get("size", 0))
	var rows: Array = []
	_find(level.get("words", []), size, [], rows)
	return rows


static func _find(words: Array, size: int, chosen: Array, out: Array) -> bool:
	if chosen.size() == size:
		var rows: Array = []
		for id in chosen:
			rows.append(str(words[id]))
		if _is_square(rows):
			out.append_array(rows)
			return true
		return false
	for i in words.size():
		if chosen.has(i):
			continue
		chosen.append(i)
		var found: bool = _find(words, size, chosen, out)
		chosen.pop_back()
		if found:
			return true
	return false


static func _is_square(rows: Array) -> bool:
	var n: int = rows.size()
	for r in n:
		for c in n:
			if str(rows[r]).substr(c, 1) != str(rows[c]).substr(r, 1):
				return false
	return true


static func _has_spare_starting_like_top(words: Array, answer: Dictionary, rows: Array) -> bool:
	var top: String = str(rows[0]).substr(0, 1)
	for w in words:
		if not answer.has(w) and str(w).substr(0, 1) == top:
			return true
	return false


static func _any_double(words: Array) -> bool:
	for w in words:
		var text: String = str(w)
		for i in range(text.length() - 1):
			if text.substr(i, 1) == text.substr(i + 1, 1):
				return true
	return false


static func _diagonal_repeats(rows: Array, size: int) -> bool:
	var seen: Dictionary = {}
	for i in size:
		var letter: String = str(rows[i]).substr(i, 1)
		if seen.has(letter):
			return true
		seen[letter] = true
	return false


## True when two cards share their first letter (edge 0) or last letter (edge -1).
static func _shares_edge_letter(words: Array, edge: int) -> bool:
	var seen: Dictionary = {}
	for w in words:
		var text: String = str(w)
		var letter: String = text.substr(0, 1) if edge == 0 else text.substr(text.length() - 1, 1)
		if seen.has(letter):
			return true
		seen[letter] = true
	return false


static func _any_contains(words: Array, letter: String) -> bool:
	for w in words:
		if str(w).find(letter) != -1:
			return true
	return false
