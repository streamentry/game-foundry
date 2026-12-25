extends RefCounted
## Earned return nudges (DESIGN.md, Nudge voice). The rules (caps, quiet hours, back-off,
## rotation, banned phrases) live in foundry/nudge_scheduler.gd; this file owns the triggers and
## the lines. {context} is the neighbour's name. English only.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build has the native
## LocalNotifications bridge, and this build does not. The lines below were written by the agent
## that built the game and have NOT been read by a person yet; AGENTS.md asks for that review
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const R = preload("res://scripts/rules.gd")

const UNFINISHED := "unfinished"
const CLOSE_GAME := "close_game"
## A finished game counts as close when the neighbour won by this many discs or fewer.
const CLOSE_MARGIN := 6

const UNFINISHED_LINES := [
	"The board is set out as you left it, under the lamp.",
	"{context} has put the kettle on and left the discs where they are.",
	"The felt still shows where the last disc fell.",
	"{context} says the open game will keep until you are back.",
	"Nothing on the board has moved since you stood up.",
	"{context} left the lamp on over the walnut table.",
	"The game is paused in the middle, which is where the good part is.",
	"{context} is turning a disc over in one hand and waiting.",
	"The corners are exactly where you left them.",
	"The tea has gone cold. The game has not.",
	"{context} moved the lamp a little closer to the board, in case you come back.",
	"The discs have not wandered off while you were away.",
	"The table by the window is still set for one game in progress.",
	"A half-finished game is a fine thing to come back to with a cup of tea.",
	"The game is paused on the felt, not finished.",
	"{context} is pretending not to look at the board.",
	"A disc you placed is still on the felt, whatever has been flipped around it.",
	"{context} keeps the lamp on for the table and the game.",
	"Nothing is lost. The board is waiting and so is the lamp.",
	"{context} has covered the teapot and left the board alone.",
	"The discs will still be there when you come back, which is the nice thing about discs.",
	"{context} is in no rush, and the discs are patient.",
	"The board looks calm under the lamp. It is still your game.",
	"When you are ready, the felt is ready too.",
]

const CLOSE_LINES := [
	"That game went to {context} by a handful of discs.",
	"{context} won that one, and only just.",
	"The last game was close enough to count the discs twice.",
	"A few discs decided it, and {context} collected them.",
	"The board ended close. The discs are back in their bowl.",
	"Close games are the ones worth another cup of tea.",
	"{context} took the close game fair and square.",
	"Nobody lost by much. The felt is clean whenever you want a new board.",
	"The lamp was on for that one, and the margin was small.",
	"The discs favoured {context} by a few, which is not a lot.",
	"A narrow game makes a good reason to set out a fresh board.",
	"The gap at the end was a few discs. The next board can be empty whenever you want one.",
	"{context} keeps the rematch on the table, if you want one.",
	"That was close enough to be irritating, and {context} enjoyed it.",
	"A few discs is a small distance on this board.",
	"The count was tight at the end, and the discs took their time.",
	"It was a close one, and {context} has put the lamp back on.",
	"Narrow wins still count. {context} is pouring the tea.",
	"The discs were counted twice and still came out close.",
	"Close games make everyone careful at the end.",
	"A few discs made the difference, and {context} noticed.",
	"The game was decided by a handful of discs and a steady hand.",
	"Even the lamp looked interested in that finish.",
	"The score is on the card. {context} has read it twice.",
]

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## The nudge the saved game has earned: {type, context, bank}, or {} when there is nothing real to say.
## `history` entries are {board, side, last}; a move is an entry whose `last` is a cell and whose
## predecessor's `side` was Ink (1). A two-player game earns nothing.
static func earned(history: Array, side_to_move: int, board: Array, over: bool, two: bool, opponent: String) -> Dictionary:
	if two or board.size() != 64 or opponent.strip_edges().is_empty():
		return {}
	if not over:
		if _person_moved(history):
			return {"type": UNFINISHED, "context": opponent, "bank": UNFINISHED_LINES}
		return {}
	var ink := R.count(board, R.INK)
	var bone := R.count(board, R.BONE)
	if bone > ink and bone - ink <= CLOSE_MARGIN:
		return {"type": CLOSE_GAME, "context": opponent, "bank": CLOSE_LINES}
	return {}


## Tries to schedule the earned nudge. Returns the scheduler's result, or {"scheduled": false, "reason": "not_earned"}.
func offer(history: Array, side_to_move: int, board: Array, over: bool, two: bool, opponent: String, day: int) -> Dictionary:
	var e := earned(history, side_to_move, board, over, two, opponent)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)


static func _person_moved(history: Array) -> bool:
	for i in range(1, history.size()):
		var prev: Variant = history[i - 1]
		var cur: Variant = history[i]
		if prev is Dictionary and cur is Dictionary and int(prev.get("side", 0)) == R.INK and int(cur.get("last", -1)) >= 0:
			return true
	return false
