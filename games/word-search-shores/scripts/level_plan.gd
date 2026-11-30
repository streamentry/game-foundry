extends RefCounted
## Idea tags a Word Search Shores board uses, read from the board data itself:
## each target word's one straight line (Rules.match_paths), its length, its
## direction, and where the lines cross. The generator
## (tools/levelgen/word-search-shores.py, ideas_of) uses the same rules.

const Rules = preload("res://scripts/rules.gd")

## Used by the level-plan tests and the generator only; no player sees these labels.
const IDEA_NAMES := {
	"across": "Words read left to right along a row (the core rule)", # z4: not ui
	"down": "Words run down a column, top to bottom", # z4: not ui
	"diag_se": "Diagonal words that run down and to the right", # z4: not ui
	"left": "Words read right to left", # z4: not ui
	"up": "Words read bottom to top", # z4: not ui
	"diag_ne": "Diagonal words that run up and to the right", # z4: not ui
	"diag_sw": "Diagonal words that run down and to the left", # z4: not ui
	"diag_nw": "Diagonal words that run up and to the left", # z4: not ui
	"len4": "Four-letter target words", # z4: not ui
	"len5": "Five-letter target words", # z4: not ui
	"len6": "Six-letter target words", # z4: not ui
	"cross": "Two words share a letter where they cross", # z4: not ui
	"cross_end": "A shared letter is the first or last letter of one of the words", # z4: not ui
	"cross2": "Two separate crossings on one board", # z4: not ui
	"edge": "A word lies along the outer edge of the grid", # z4: not ui
	"centre": "A word passes through one of the four centre cells", # z4: not ui
	"corner": "A word starts or ends in a corner cell", # z4: not ui
}

const IDEA_ORDER := ["across", "down", "diag_se", "left", "up", "diag_ne", "diag_sw",
	"diag_nw", "len4", "len5", "len6", "cross", "cross_end", "cross2", "edge", "centre",
	"corner"]

const CORNERS := [0, 5, 30, 35]
const CENTRE := [14, 15, 20, 21]

## Step from the first cell of a word to the last, as (row step, column step).
const DIRECTION_TAGS := {
	Vector2i(0, 1): "across",
	Vector2i(1, 0): "down",
	Vector2i(1, 1): "diag_se",
	Vector2i(0, -1): "left",
	Vector2i(-1, 0): "up",
	Vector2i(-1, 1): "diag_ne",
	Vector2i(1, -1): "diag_sw",
	Vector2i(-1, -1): "diag_nw",
}


## The idea tags of one board, in IDEA_ORDER. Words without exactly one match are
## skipped here; the tests check uniqueness separately.
static func ideas_in(level: Dictionary) -> Array:
	var size: int = int(level["size"])
	var tags: Dictionary = {}
	var paths: Array = []
	for word in level["words"]:
		var text: String = str(word)
		var found: Array = Rules.match_paths(level, text)
		if found.size() != 1:
			continue
		var a: int = int(found[0][0])
		var b: int = int(found[0][1])
		var path: Array = Rules.path_between(level, a, b)
		paths.append(path)
		var step := Vector2i(signi(b / size - a / size), signi(b % size - a % size))
		tags[DIRECTION_TAGS[step]] = true
		if text.length() == 4:
			tags["len4"] = true
		elif text.length() == 5:
			tags["len5"] = true
		elif text.length() == 6:
			tags["len6"] = true
		var on_edge := true
		for p in path:
			var r: int = int(p) / size
			var c: int = int(p) % size
			if r != 0 and r != size - 1 and c != 0 and c != size - 1:
				on_edge = false
		if on_edge:
			tags["edge"] = true
		if CORNERS.has(int(path[0])) or CORNERS.has(int(path[path.size() - 1])):
			tags["corner"] = true
		for p in path:
			if CENTRE.has(int(p)):
				tags["centre"] = true
	var crossings: int = 0
	for i in range(paths.size()):
		for j in range(i + 1, paths.size()):
			var shared: Array = []
			for p in paths[i]:
				if paths[j].has(p):
					shared.append(p)
			if shared.is_empty():
				continue
			crossings += 1
			tags["cross"] = true
			var ends: Array = [paths[i][0], paths[i][paths[i].size() - 1],
				paths[j][0], paths[j][paths[j].size() - 1]]
			for p in shared:
				if ends.has(p):
					tags["cross_end"] = true
	if crossings >= 2:
		tags["cross2"] = true
	var out: Array = []
	for tag in IDEA_ORDER:
		if tags.has(tag):
			out.append(tag)
	return out
