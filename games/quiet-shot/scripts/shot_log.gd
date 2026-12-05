extends RefCounted
## Shot notebook (G8, X1): the last few shots on this board as plain text, so a player never has
## to remember earlier angles. Pure and immutable: add() returns a new array. Not saved.

const LIMIT := 3


## Returns a new log with one more shot appended, keeping only the newest LIMIT shots.
## The input array is never changed.
static func add(entries: Array, angle: float, cleared: int, total: int) -> Array:
	var next: Array = entries.duplicate()
	next.append({"angle": roundi(angle), "cleared": cleared, "total": total})
	while next.size() > LIMIT:
		next.pop_front()
	return next


## One line for screen text and the notebook, or "" when no shot has been tried yet.
static func line(entries: Array) -> String:
	if entries.is_empty():
		return ""
	var parts := PackedStringArray()
	for entry in entries:
		parts.append(_t("%d° (%d of %d)") % [int(entry["angle"]), int(entry["cleared"]), int(entry["total"])])
	return _t("Earlier shots: %s") % " · ".join(parts)


static func _t(text: String) -> String:
	return str(TranslationServer.translate(text))
