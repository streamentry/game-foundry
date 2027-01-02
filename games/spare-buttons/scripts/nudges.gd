extends RefCounted
## Return nudges (DESIGN.md). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the one trigger and its lines. The trigger is real
## state: a line of three or more already started on the tray that was left.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines were written by the agent that
## built the game and have NOT been read by a person; AGENTS.md asks for that before any is sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const Tray = preload("res://scripts/tray.gd")
const Hint = preload("res://scripts/hint.gd")
const Palette = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")

const STARTED := [
	"Still on your tray, in a row: {context}.",
	"You left {context} lined up.",
	"{context}, waiting for company.",
	"The tin is closed. The tray still holds {context}.",
	"Nothing has moved since: {context}.",
	"Half a line is still a line: {context}.",
	"{context}. Two more would do it, or one.",
	"Your cloth still shows {context}.",
	"One for the kettle break: {context}.",
	"{context}. A tidy start, unfinished.",
	"Someone sorted {context} and stepped away.",
	"The thread is ready when you are: {context}.",
	"Where you stopped: {context}.",
	"{context}. Worth another look.",
	"A small job left on the table: {context}.",
	"{context}, and room to finish.",
	"No rush. {context} will keep.",
	"You were nearly there with {context}.",
	"On the linen as you left it: {context}.",
	"{context}. The next ones may surprise you.",
	"A line in progress: {context}.",
	"Quiet table, one thing on it: {context}.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications")


## "3 × coral round" for the longest started line, or {} when there is none.
static func earned(data: Dictionary) -> Dictionary:
	var tray: Dictionary = data["tray"]
	if tray["over"]:
		return {}
	var size := int(tray["size"])
	var most := 2
	var which := -1
	for cell in tray["board"].size():
		var kind := int(tray["board"][cell])
		if kind == Tray.EMPTY:
			continue
		var n: int = Hint._promise(tray["board"], size, cell, kind)["most"]
		if n > most:
			most = n
			which = kind
	if which < 0:
		return {}
	return {"type": "started_line", "context": "%d × %s" % [most, I18n.t(Palette.NAMES[which])], "bank": STARTED}


## The lines of a bank in the player's language.
static func spoken(bank: Array) -> Array:
	return bank.map(func(l: String) -> String: return I18n.t(l))


func offer(data: Dictionary, day: int) -> Dictionary:
	var e := earned(data)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], spoken(e["bank"]), day)
