extends RefCounted
## Return nudges (DESIGN.md). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the one trigger and its lines. The trigger is real
## state: the panel on the bench is begun and has at most eight empty squares.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines were written by the agent that
## built the game, have NOT been read by a person and are not translated; all three come first.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Save = preload("res://scripts/save.gd")
const Shelf = preload("res://scripts/shelf.gd")
const NEARLY := 8

## {context} is the number of empty squares.
const ALMOST := [
	"Empty squares left on your panel: {context}.",
	"{context} to go, and the wood is patient.",
	"Your panel stopped at {context} empty squares.",
	"The bench is as you left it. Still open: {context}.",
	"{context} squares between you and a polished panel.",
	"One of the last {context} squares gives the rest away.",
	"Left to fill: {context}. The hard part may be behind you.",
	"{context} squares. About one cup of tea.",
	"The cloth is out. {context} squares to go first.",
	"Somebody left {context} squares bare. No names.",
	"Nothing has warped. {context} squares still open.",
	"A panel with {context} gaps is on your bench.",
	"The glue is dry. {context} squares remain.",
	"It looked finished from the door. {context} to go.",
	"{context} bare squares, and the whole evening.",
	"You were closer than it felt: {context} left.",
	"On the bench: one panel, {context} squares short.",
	"The corner you avoided is among the last {context}.",
	"{context} left. The neighbours already know the answer.",
	"Same bench, same panel, {context} squares.",
	"A quiet job for later: {context} squares.",
	"The last {context} usually go quickly.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications")


static func earned(data: Dictionary) -> Dictionary:
	var entry: Dictionary = data["panels"].get(data["at"], {})
	if entry.is_empty() or entry["done"]:
		return {}
	var open_squares: int = entry["values"].count("0")
	var given: int = Shelf.panel(data["at"])["givens"].filter(func(d: int) -> bool: return d > 0).size()
	if open_squares < 1 or open_squares > NEARLY or entry["values"].length() - open_squares <= given:
		return {}
	return {"type": "nearly_done", "context": str(open_squares), "bank": ALMOST}


func offer(data: Dictionary, day: int) -> Dictionary:
	var e := earned(data)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
