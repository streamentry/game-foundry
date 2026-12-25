extends RefCounted
## Return nudges (DESIGN.md › Return nudges). The rules (caps, quiet hours, back-off,
## rotation) live in foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the opponent's name. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const R = preload("res://scripts/rules.gd")

const OPEN_SLATE := [
	"The slate is where you left it. {context} has not touched a pebble.",
	"{context} is skipping stones on the pond until you are back.",
	"Your move is still chalked on the slate.",
	"Half a game is sitting by the water. {context} is guarding it from the ducks.",
	"{context} says take your time, and has started counting ripples.",
	"A mill is one stone from closing. Whose, {context} will not say.",
	"The pebbles are dry and the game is not finished.",
	"{context} has dusted the slate twice. The stones are where they were.",
	"It is your turn. The heron has not moved either.",
	"Nobody has moved your stones. {context} wants that written down.",
	"The game by the pond is still open. So is the argument about that corner.",
	"{context} is pretending to mend the sluice until you return.",
	"You stopped just before the interesting part.",
	"Your stones are waiting in a line, more or less.",
	"{context} left the chalk out for you.",
	"There is a slate with your name nearly on it.",
	"The pond is calm. The board is not.",
	"{context} has thought about the next move for a while now. So could you.",
	"A good place to stop, and a better one to start again.",
	"The mill wheel turned all night. Your game did not.",
]
const CLOSE_CALL := [
	"{context} was down to a few stones and still got away. There is a fresh slate.",
	"That last game was a stone or two from being yours.",
	"{context} won it narrowly and tells it as a rout.",
	"One mill the other way and you would be the quiet one.",
	"It was close down to the last pebbles. {context} knows it.",
	"{context} took that one. The next slate is clean.",
	"Near enough to be annoying. The stones are back in their bags.",
	"{context} says it was never in doubt. It was.",
	"You nearly had the last mill. {context} nearly did not.",
	"A rematch costs nothing. {context} has checked.",
	"{context} has chalked the lines again, a little straighter.",
	"Close games are the ones worth another cup of tea.",
	"You lost by about the width of a pebble.",
	"{context} would accept a rematch, if pressed.",
	"That was nearly your game.",
	"{context} spent the end of that game looking at the pond a lot.",
	"The gap was small enough to step over.",
	"{context} hopes you forget about the top corner next time.",
	"Same slate, same neighbour. {context} is already by the water.",
	"The stones remember nothing. You might.",
]
## A loss counts as close when the winner was down to this many stones or fewer.
const CLOSE_STONES := 4

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned: {} when there is nothing real to say.
static func earned(st: Dictionary, two: bool, opponent: String) -> Dictionary:
	if two or st.is_empty() or st["by"].count(0) == 0:
		return {}
	if not R.is_over(st):
		return {"type": "open_slate", "context": opponent, "bank": OPEN_SLATE}
	if R.winner(st) == 1 and R.count(st, 1) <= CLOSE_STONES:
		return {"type": "close_call", "context": opponent, "bank": CLOSE_CALL}
	return {}


func offer(st: Dictionary, two: bool, opponent: String, day: int) -> Dictionary:
	var e := earned(st, two, opponent)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
