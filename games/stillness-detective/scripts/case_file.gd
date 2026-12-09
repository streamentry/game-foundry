extends RefCounted
## The case file: a keepsake of one solved case. Pure static helpers with no
## scene dependency. The summary lists the evidence in the case's own clue order
## and the finding the player chose; as_text formats it as plain readable text.

const Library = preload("res://scripts/case_library.gd")


## The case as data: title, clues in play order, the correct finding and the closing.
static func summary(spec: Dictionary) -> Dictionary:
	var clues: Array = []
	var index: Dictionary = spec.get("clue_index", {})
	for clue in spec["clues"]:
		var id: String = String(clue["id"])
		var full: Dictionary = index.get(id, clue)
		clues.append({"title": String(full["title"]), "note": String(full["note"])})
	return {
		"title": String(spec["title"]),
		"clues": clues,
		"answer": _answer_text(spec),
		"closing": String(spec["closing"]),
	}


## Plain text: the title, the evidence list, the finding and the closing line.
static func as_text(spec: Dictionary) -> String:
	var card: Dictionary = summary(spec)
	var lines: PackedStringArray = []
	lines.append(String(card["title"]))
	lines.append("")
	lines.append("Evidence")
	var number: int = 1
	for clue in card["clues"]:
		## Numbered title on its own line, the note under it, a gap before the next.
		lines.append("")
		lines.append("%d. %s" % [number, String(clue["title"])])
		lines.append(String(clue["note"]))
		number += 1
	lines.append("")
	lines.append("Finding: %s" % String(card["answer"]))
	lines.append("")
	lines.append(String(card["closing"]))
	return "\n".join(lines)


## Number of solved cases in a save document. Unknown case ids are ignored.
static func closed_count(data: Dictionary) -> int:
	var count: int = 0
	var cases: Variant = data.get("cases", {})
	if typeof(cases) != TYPE_DICTIONARY:
		return 0
	for id in cases:
		var entry: Variant = cases[id]
		if Library.get_case(String(id)).is_empty() or typeof(entry) != TYPE_DICTIONARY:
			continue
		if bool((entry as Dictionary).get("solved", false)):
			count += 1
	return count


static func _answer_text(spec: Dictionary) -> String:
	var correct: String = String(spec["correct"])
	for option in spec["options"]:
		if String(option["id"]) == correct:
			return String(option["text"])
	return ""
