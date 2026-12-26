extends RefCounted
## The rules of a ladder, without a screen. `level` is {start, goal, par, limit, ...}; `path` is the
## Array of words climbed so far, START not included.
const Words = preload("res://scripts/words.gd")
const LENGTH := 4


static func one_letter(a: String, b: String) -> bool:
	if a.length() != LENGTH or b.length() != LENGTH:
		return false
	var changed := 0
	for i in LENGTH:
		changed += int(a[i] != b[i])
	return changed == 1


static func valid_level(level: Dictionary) -> bool:
	var start := str(level.get("start", ""))
	var goal := str(level.get("goal", ""))
	return start != goal and Words.is_word(start) and Words.is_word(goal) \
		and int(level.get("par", 0)) >= 1 and int(level.get("limit", 0)) >= int(level.get("par", 0))


static func current(level: Dictionary, path: Array) -> String:
	return str(level["start"]) if path.is_empty() else str(path[-1])


static func complete(level: Dictionary, path: Array) -> bool:
	return not path.is_empty() and path[-1] == level["goal"] and valid_path(level, path)


## Why `word` cannot be the next step: "" when it can, otherwise "done" (goal already reached),
## "full" (no rung left), "same", "many" (more than one letter), "unknown" or "used".
static func check_step(level: Dictionary, path: Array, word: String) -> String:
	var now := current(level, path)
	if now == level["goal"]:
		return "done"
	if path.size() >= int(level["limit"]):
		return "full"
	if word == now:
		return "same"
	if not Words.is_word(word):
		return "unknown"
	if not one_letter(now, word):
		return "many"
	if word == level["start"] or path.has(word):
		return "used"
	return ""


## True for any climb the player could really have made. Safe on data read from disk.
static func valid_path(level: Dictionary, path: Variant) -> bool:
	if typeof(path) != TYPE_ARRAY or (path as Array).size() > int(level["limit"]):
		return false
	var climbed: Array = []
	for word in path:
		if typeof(word) != TYPE_STRING or check_step(level, climbed, word) != "":
			return false
		climbed.append(word)
	return true
