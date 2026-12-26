extends RefCounted
## What Hint says at any position (bookkeeping of the two presses is in hint_log.gd):
##   step  the next word of a shortest route from here: `letter` (0 to 3) and `word`
##   back  the goal is out of reach of the rungs left: go back `undo` steps, never more than needed
##   none  the goal is reached
const Rules = preload("res://scripts/rules.gd")
const Solver = preload("res://scripts/solver.gd")


static func next_hint(level: Dictionary, path: Array) -> Dictionary:
	if Rules.current(level, path) == level["goal"]:
		return {"kind": "none"}
	for undo in path.size() + 1:
		var kept := path.slice(0, path.size() - undo)
		if Solver.distance(level, kept) > int(level["limit"]) - kept.size():
			continue
		if undo > 0:
			return {"kind": "back", "undo": undo}
		var now := Rules.current(level, path)
		var word := Solver.next_word(level, path)
		var letter := 0
		while word[letter] == now[letter]:
			letter += 1
		return {"kind": "step", "letter": letter, "word": word}
	return {"kind": "none"}


## First press: where to look. Second press: the letter.
static func text(level: Dictionary, hint: Dictionary, second: bool) -> String:
	match str(hint["kind"]):
		"back":
			var undo := int(hint["undo"])
			var line := _t("%s is out of reach from here. Undo %d step.") if undo == 1 else _t("%s is out of reach from here. Undo %d steps.")
			return line % [level["goal"], undo]
		"step":
			if second:
				return _t("Try %s: %s. Press Climb.") % [hint["word"][int(hint["letter"])], hint["word"]]
			return _where(int(hint["letter"]))
	return ""


## Whole sentences: other languages bend "first" and "second" to fit.
static func _where(letter: int) -> String:
	match letter:
		0:
			return _t("Change the first letter. Tap Hint again for the new one.")
		1:
			return _t("Change the second letter. Tap Hint again for the new one.")
		2:
			return _t("Change the third letter. Tap Hint again for the new one.")
	return _t("Change the last letter. Tap Hint again for the new one.")


## The reason behind the last hint, for the "?" sheet.
static func why(level: Dictionary, path: Array, hint: Dictionary) -> String:
	var rungs := int(level["limit"]) - path.size()
	var steps := Solver.distance(level, path)
	match str(hint["kind"]):
		"back":
			if rungs == 0:
				return _t("Every rung is used and %s is not reached.") % level["goal"]
			if steps >= Solver.UNREACHABLE:
				return _t("No unused word leads on from %s.") % Rules.current(level, path)
			return _t("Fewest steps from %s to %s: %d. Rungs left: %d.") % [Rules.current(level, path), level["goal"], steps, rungs]
		"step":
			return _t("Fewest steps from %s to %s: %d. This change is the first.") % [Rules.current(level, path), level["goal"], steps]
	return ""


static func _t(line: String) -> String:
	return str(TranslationServer.translate(line))
