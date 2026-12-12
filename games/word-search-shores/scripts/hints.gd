extends RefCounted
## Pure hint logic for Word Search Shores (contract in hint_log.gd).
## A mistake is a pending first letter that starts no word still to find; it is
## pointed out and left alone. Otherwise the next step is the shortest word still
## to find (ties: list order). The nudge highlights the straight line through that
## word's first letter; the reveal marks the word found, as a completed selection does.

const Rules = preload("res://scripts/rules.gd")
const SIZE := 6


@warning_ignore("integer_division")
static func next_hint(level: Dictionary, entries: Array, paths: Array, selected: int = -1) -> Dictionary:
	var words: Array = level["words"]
	var remaining: Array = []
	for i in range(words.size()):
		if int(entries[i]) == 0:
			remaining.append(i)
	if remaining.is_empty():
		return {"kind": "none", "cells": [], "area": [], "focus": -1, "text": _t("Every word is found.")}
	if selected >= 0 and not _starts_word(level, selected, remaining):
		return {"kind": "mistake", "cells": [selected], "area": [selected], "focus": selected,
			"text": _t("This first letter does not start a word still to find. Try another first letter.")}
	var word := -1
	for i in remaining:
		if word < 0 or str(words[i]).length() < str(words[word]).length():
			word = i
	var path: Array = paths[word]
	var first := int(path[0])
	var last := int(path[path.size() - 1])
	var dr := int(path[1]) / SIZE - first / SIZE
	var dc := int(path[1]) % SIZE - first % SIZE
	var letter := str(words[word]).left(1)
	var where := _line_phrase(first, dr, dc)
	return {"kind": "reveal", "cells": [word], "value": 1,
		"area": _line(first, dr, dc), "focus": first,
		"text": _t("Look along %s for a word that starts with %s. Tap Hint again to see it.") % [where, letter],
		"reveal_text": _t("Found %s: it runs from row %d, column %d to row %d, column %d.") % [
			str(words[word]), first / SIZE + 1, first % SIZE + 1, last / SIZE + 1, last % SIZE + 1]}


## True when `cell` is an end of a straight line that spells a word still to find.
static func _starts_word(level: Dictionary, cell: int, remaining: Array) -> bool:
	for other in range(SIZE * SIZE):
		if other != cell and remaining.has(Rules.matched_word(level, cell, other)):
			return true
	return false


## Every cell of the straight line through `first` with direction (dr, dc).
@warning_ignore("integer_division")
static func _line(first: int, dr: int, dc: int) -> Array:
	var r := first / SIZE
	var c := first % SIZE
	while r - dr >= 0 and r - dr < SIZE and c - dc >= 0 and c - dc < SIZE:
		r -= dr
		c -= dc
	var out: Array = []
	while r >= 0 and r < SIZE and c >= 0 and c < SIZE:
		out.append(r * SIZE + c)
		r += dr
		c += dc
	return out


@warning_ignore("integer_division")
static func _line_phrase(first: int, dr: int, dc: int) -> String:
	if dr == 0:
		return _t("row %d") % (first / SIZE + 1)
	if dc == 0:
		return _t("column %d") % (first % SIZE + 1)
	return _t("the diagonal through row %d, column %d") % [first / SIZE + 1, first % SIZE + 1]


## One plain sentence explaining the hint just given, for the help sheet's "Why?".
## `_entries` is unused: the sentence depends only on the hint and the level's paths.
@warning_ignore("integer_division")
static func why(level: Dictionary, _entries: Array, paths: Array, hint: Dictionary) -> String:
	match str(hint.get("kind", "")):
		"mistake":
			return _t("That letter starts no word still to find on any straight line.")
		"reveal":
			var words: Array = level["words"]
			var word := int(hint["cells"][0])
			var path: Array = paths[word]
			var first := int(path[0])
			var dr := int(path[1]) / SIZE - first / SIZE
			var dc := int(path[1]) % SIZE - first % SIZE
			var way := _t("across") if dr == 0 else (_t("down") if dc == 0 else _t("on a slant"))
			return _t("%s is the shortest word left. It starts with %s at row %d, column %d and runs %s.") % [
				str(words[word]), str(words[word]).left(1), first / SIZE + 1, first % SIZE + 1, way]
		_:
			return _t("Every word is found.")


## Translated hint sentence (the table holds the English keys).
static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
