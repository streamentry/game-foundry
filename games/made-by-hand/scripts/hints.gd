extends RefCounted
## Made by Hand: a pure hint. It looks one swipe ahead on the current board only and
## never reads the RNG, so it cannot know the next spawn. It never changes its input.

const Rules = preload("res://scripts/rules.gd")
const BAIT_WEIGHT: int = 100
const EMPTY_WEIGHT: int = 10


## The suggested changing direction as {dir, reason, score}, or {} when the game is
## over or no direction changes the board. A direction that makes Bait is only
## suggested when every changing direction makes Bait.
static func suggest(state: Dictionary) -> Dictionary:
	if bool(state.get("over", false)):
		return {}
	var board: Array = state["board"]
	var options: Array = []
	for dir in Rules.DIRECTIONS:
		var slid: Dictionary = Rules.slide_board(board, dir)
		if Rules.same_board(slid["board"], board):
			continue
		var events: Array = slid["events"]
		var bait_count: int = _count(events, "bait")
		var score: int = int(slid["gain"]) - BAIT_WEIGHT * bait_count \
			+ EMPTY_WEIGHT * Rules.empty_cells(slid["board"]).size()
		options.append({"dir": dir, "events": events, "score": score, "bait": bait_count > 0})
	if options.is_empty():
		return {}
	var best: Dictionary = options[0]
	for option in options:
		if _better(option, best):
			best = option
	var bait_elsewhere: bool = false
	for option in options:
		if option["dir"] != best["dir"] and bool(option["bait"]):
			bait_elsewhere = true
	return {
		"dir": best["dir"],
		"reason": reason(str(best["dir"]), best["events"], bait_elsewhere),
		"score": int(best["score"]),
	}


## One sentence for the chosen direction, most important reason first.
static func reason(dir: String, events: Array, makes_bait_elsewhere: bool) -> String:
	var name: String = dir.capitalize()
	var kinds: Array = []
	for event in events:
		kinds.append(event["type"])
	if kinds.has("eject"):
		return "Try %s: a Bloat slides off the edge for %d points." % [name, Rules.EJECT_BONUS]
	if kinds.has("merge") and not kinds.has("bait"):
		return "Try %s: real tiles merge and no Bait is made." % name
	if kinds.has("bloat"):
		return "Try %s: two Slop tiles become a Bloat, which you can slide off later." % name
	if makes_bait_elsewhere and not kinds.has("merge") and not kinds.has("bait"):
		return "Try %s: it avoids making Bait." % name
	return "Try %s: it keeps the most empty squares." % name


## A clean direction beats any direction that makes Bait; then higher score wins.
## Ties keep the earlier direction, because options are visited in DIRECTIONS order.
static func _better(candidate: Dictionary, best: Dictionary) -> bool:
	if bool(candidate["bait"]) != bool(best["bait"]):
		return not bool(candidate["bait"])
	return int(candidate["score"]) > int(best["score"])


static func _count(events: Array, kind: String) -> int:
	var total: int = 0
	for event in events:
		if event["type"] == kind:
			total += 1
	return total
