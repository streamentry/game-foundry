extends RefCounted
## Return notes for a game left in the middle.
##
## NOT SENT BY THIS BUILD. It has no local-notification bridge, asks for no permission, shows no
## reminder switch and schedules nothing; no screen reads this file. The lines are English only,
## were written by the agent that built the game and have NOT been read by a person yet.
## AGENTS.md asks for that, and for translation, before any of them is sent.
##
## The only thing that would earn a note is a saved game with at least one throw and no winner.
## The lines carry no score and no count of the player's pieces, invent nobody, and press for
## nothing.

const Rules = preload("res://scripts/rules.gd")

const LINES := [
	"Your pieces are still on the lapis, exactly where you left them.",
	"The middle row is quiet. It rarely stays that way.",
	"Nothing on the board has moved, and that includes the other side.",
	"People raced pieces like these about 4,500 years ago. Yours can wait a day.",
	"The rosettes are where they were. They are very good at that.",
	"A scribe would record it like this: game unfinished, both sides hopeful.",
	"Your half-played game has kept its place.",
	"The next throw has not been seen by anyone at the table.",
	"Twenty squares, two sides, one game still open.",
	"Lapis does not fade in an afternoon. Your game has not either.",
	"There is unfinished business on the shared row.",
	"The ivory pieces have not wandered off. They are not able to.",
	"Somebody still has to win this one.",
	"The board is set exactly as you left it, dice and all.",
	"No clay tablet needed: the game is written down where it stopped.",
	"Your race home is paused halfway down the board.",
	"The dark stones are standing very still. Suspiciously still.",
	"One game of Ur, mid-move, waiting politely.",
	"The four dice are resting. The board is not finished with them.",
	"The way to the last square is open whenever you are.",
]


## True when a saved game is worth a note: under way and not won.
static func earned(data: Dictionary) -> bool:
	var game: Dictionary = data.get("game", {})
	if game.is_empty():
		return false
	var state: Dictionary = game.get("state", {})
	return int(state.get("winner", -1)) < 0 and not (state.get("history", []) as Array).is_empty()


## Lines rotate: the one after `last` (-1 before the first).
static func next_line(last: int) -> int:
	return posmod(last + 1, LINES.size())
