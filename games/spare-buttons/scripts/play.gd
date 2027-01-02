extends RefCounted
## What a turn does to the saved game: the step kept for taking back, the best scores, and which
## events count as a finished round (a filled card, a full tray).

const Tray = preload("res://scripts/tray.gd")

const BACK_LIMIT := 30


## The result of Tray.move with "card" (a card was filled for the first time on this tray) and
## "ended" (the tray became full for the first time).
static func move(data: Dictionary, from: int, to: int) -> Dictionary:
	var tray: Dictionary = data["tray"]
	var before := tray.duplicate(true)
	var result := Tray.move(tray, from, to)
	result["card"] = false
	result["ended"] = false
	if not result["ok"]:
		return result
	var back: Array = data["back"]
	back.append(before)
	while back.size() > BACK_LIMIT:
		back.pop_front()
	if result["points"] > 0:
		var best: Dictionary = data["best"][str(int(tray["size"]))]
		var column := "own" if int(tray["undone"]) == 0 else "helped"
		best[column] = maxi(int(best[column]), int(tray["score"]))
	var cards := Tray.cards(int(tray["sewn"]))
	if cards > int(data["card_high"]):
		data["card_high"] = cards
		data["finished"] = int(data["finished"]) + 1
		result["card"] = true
	if tray["over"] and not data["ended"]:
		data["ended"] = true
		data["finished"] = int(data["finished"]) + 1
		result["ended"] = true
	return result


## Puts the tray back as it was before the last move. The coming buttons come back with it.
static func take_back(data: Dictionary) -> bool:
	var back: Array = data["back"]
	if back.is_empty():
		return false
	var undone := int(data["tray"]["undone"]) + 1
	data["tray"] = back.pop_back()
	data["tray"]["undone"] = undone
	return true


static func new_tray(data: Dictionary, tray: Dictionary) -> void:
	data["tray"] = tray
	data["back"] = []
	data["card_high"] = 0
	data["ended"] = false
