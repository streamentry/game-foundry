extends RefCounted
## Return nudges (DESIGN.md › Nudges). The rules (caps, quiet hours, back-off, rotation) live in
## foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is the opponent's name. English only, so other languages get none.
##
## NOT SHIPPED AS A FEATURE: nothing is offered or sent until a build carries the native
## LocalNotifications bridge, and this build does not. The lines below were written by the
## agent that built the game and have NOT been read by a person; AGENTS.md asks for that
## before any of them may be sent.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")

const OPEN_BOARD := [
	"The board is where you left it. {context} has not moved a stone.",
	"One stone is still hanging on a single breath. Look before it goes.",
	"{context} is waiting with an empty bowl and no opinion yet.",
	"The game stopped at a good moment. Your move, whenever you like.",
	"Half a game is on the board. {context} thinks it was going your way.",
	"Your last stone is still the newest thing on the board.",
	"{context} has counted the breaths twice and says nothing. Your move.",
	"A quiet board, a fair position, and one move that is yours.",
	"The lacquer keeps. The stones keep. {context} keeps waiting.",
	"There is a group that could use a second look from you.",
	"{context} is in no rush. The board is not going anywhere either.",
	"Nothing has changed since you stopped. That is the point of a board.",
	"Your bowl still holds what you took. Come and see how it ends.",
	"The game is open. {context} would like to know what you were planning.",
	"One breath can decide a whole group. Yours is on the board.",
	"Sit down with the board for a minute. It is not finished yet.",
	"The position is saved, stone by stone, exactly as you left it.",
	"{context} keeps the last move in mind. You may want to do the same.",
	"A game left in the middle is still a game. Pick up where you stopped.",
	"The shell stones are cool and the black ones are waiting for you.",
]
const CLOSE_GAME := [
	"That game came down to the last stones. {context} will want a rematch.",
	"The count came out a few points apart. Close enough to play again.",
	"{context} won that one by less than a bowl's worth. Shall we see?",
	"A close count is the best kind of argument. The board is clean now.",
	"You were a few points from winning. The next game starts empty.",
	"{context} counted carefully and got there just ahead. Your turn to try.",
	"Narrow win or narrow loss, the same board is ready for the next one.",
	"The margin was small. Small margins are where the reading gets good.",
	"A few points decided it. A few more could decide the next.",
	"{context} says the last group was the difference. Check it again.",
	"That was tight to the end. The score sheet is still on the table.",
	"You were close. The board remembers where the close points were.",
	"{context} is clearing the stones off the board. There is room for a new game.",
	"Close games teach the most. This one is worth a quiet look.",
	"A point either way and the result would read differently.",
	"The count was closer than the sheet made it sound.",
	"{context} would like to try the opening again, from the same side.",
	"Two sides, a few points apart. A good evening's reading.",
	"The last stones were the deciding ones. Start a new game when ready.",
	"Narrow games are the best ones to come back to.",
]
## A game is close when the margin is at most this many points.
const CLOSE_POINTS := 3.0

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned: {} when there is nothing real to say.
## `counted` says the game was counted; `margin` is its margin, `won` whether you won it.
static func earned(st: Dictionary, two: bool, opponent: String, counted: bool, margin: float, won: bool) -> Dictionary:
	if two or st.is_empty() or (st["log"] as Array).is_empty():
		return {}
	if not counted:
		return {"type": "open_board", "context": opponent, "bank": OPEN_BOARD}
	if margin <= CLOSE_POINTS and not won:
		return {"type": "close_game", "context": opponent, "bank": CLOSE_GAME}
	return {}


func offer(st: Dictionary, two: bool, opponent: String, day: int, counted: bool = false, margin: float = 0.0, won: bool = false) -> Dictionary:
	var e := earned(st, two, opponent, counted, margin, won)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
