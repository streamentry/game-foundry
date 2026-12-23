extends RefCounted
## Return nudges (DESIGN.md › Return nudges). The rules (caps, quiet hours, back-off,
## rotation) live in foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the opponent's name. English only for now, so other languages get none.
## Nothing is offered or sent until a build carries the native LocalNotifications bridge.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_GATE := [
	"You left a gate open. {context} has noticed and is being polite about it.",
	"Half a field, two owners and nobody planting. {context} is leaning on a post.",
	"The hedges are where you left them. {context} checked twice.",
	"There is still a safe hedge out there. {context} would rather you did not look.",
	"It is your turn. {context} has started naming the sheep.",
	"Your field is part planted, like most fields.",
	"{context} says take your time, then sighs at a hedge.",
	"One of those lanes is longer than it looks.",
	"The map is still on the table. {context} has put a mug on the corner.",
	"Nobody has touched your wheat. {context} would like that noted.",
	"There is an unfinished lane with your name on one end.",
	"{context} has counted the lanes. You could count them too.",
	"Your move has been waiting quietly, as moves do.",
	"The field is open on one side. So is the argument.",
	"{context} is pretending to fix a gate until you are back.",
	"You stopped just before the interesting part.",
	"Posts in, hedges half done. {context} calls that a Tuesday.",
	"There are fewer safe hedges than there were. Still enough.",
	"{context} has not planted anything behind your back. It is all on the map.",
	"A good place to stop, and a better one to start again.",
]
const CLOSE_CALL := [
	"That last game came down to one lane. {context} knows which one.",
	"You were a field or two short. {context} has gone rather quiet about it.",
	"{context} won narrowly and is telling it as a landslide.",
	"One hedge earlier and that was your field.",
	"The last lane decided it. There is a new map today.",
	"{context} kept the last lane. You could keep the next.",
	"Near enough to be annoying. A fresh field is pegged out.",
	"{context} says it was never in doubt. It was.",
	"You nearly had the long lane. It was the short one that did it.",
	"A field in it, no more. {context} has stopped measuring.",
	"There was a hedge that would have changed that. Lanes would show it.",
	"{context} has replanted. The posts are in the same places, oddly.",
	"Close games are the ones worth another cup of tea.",
	"You lost by less than a hedge is wide.",
	"{context} would accept a rematch, if pressed.",
	"That was nearly your harvest.",
	"The count was tight. {context} counted it three times, hopefully.",
	"Two fields left on purpose, and you spotted it a move late.",
	"{context} is hoping you do not start with the corners this time.",
	"New ground, same neighbour. {context} is already at the gate.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned: {} when there is nothing real to say.
static func earned(st: Dictionary, two: bool, opponent: String) -> Dictionary:
	if two or st.is_empty() or st["by"].count(0) == 0:
		return {}
	if st["log"].size() < st["drawn"].size():
		return {"type": "open_gate", "context": opponent, "bank": OPEN_GATE}
	var short: int = st["score"][1] - st["score"][0]
	if short == 1 or short == 2:
		return {"type": "close_call", "context": opponent, "bank": CLOSE_CALL}
	return {}


func offer(st: Dictionary, two: bool, opponent: String, day: int) -> Dictionary:
	var e := earned(st, two, opponent)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
