extends RefCounted
## Return nudges (DESIGN.md, Return nudges). The rules (caps, quiet hours, back-off,
## rotation) live in foundry/nudge_scheduler.gd; this file owns the triggers and the lines.
## {context} is another player's name. English only for now, so other languages get none.
## Nothing is offered or sent until a build carries the native LocalNotifications bridge.

const Scheduler = preload("res://scripts/foundry/nudge_scheduler.gd")
const R = preload("res://scripts/rules.gd")

const LOOSE_THREAD := [
	"There is a loose thread on the star. It is yours.",
	"{context} has been looking at one hole for some time now.",
	"Your buttons are somewhere between two points. So is the argument.",
	"{context} has not moved. It is your turn, and {context} is being tidy about it.",
	"There may be a pearl button at the back, pretending not to notice.",
	"The star is where you left it. {context} dusted round it.",
	"{context} has sorted the tin by size while waiting.",
	"A half sewn game keeps very well. This one is keeping.",
	"There is a gap on the star. {context} has seen it too.",
	"Your last button says it was told to wait here.",
	"{context} would like to point out whose turn it is.",
	"Somewhere on the star there may be a long hop with nobody on it.",
	"The needle is threaded. The rest is up to you.",
	"{context} has made tea and put it nowhere near the felt.",
	"Nobody has touched your buttons. {context} counted.",
	"Some buttons are hard to get out of the house. It happens.",
	"{context} is fairly sure you were about to do something clever.",
	"The game stopped mid stitch. It does not mind.",
	"Ten buttons, one gap, a whole evening.",
	"{context} has begun humming.",
]
const LAST_BUTTON := [
	"You had nearly all of them home. {context} knows exactly how many were not.",
	"One more turn and {context} would be the one explaining.",
	"{context} won by a button or two and is wearing one.",
	"That was close enough to measure with a thimble.",
	"Your last button arrived just after the applause.",
	"{context} calls it a comfortable win. It was not comfortable.",
	"You lost by about the width of a buttonhole.",
	"The star has been cleared. {context} has put the kettle on early.",
	"It came down to the last corner. There is always another corner.",
	"{context} has kept the winning button out of the tin.",
	"You nearly had it sewn up.",
	"{context} keeps saying it was never close. Nobody asked.",
	"It is always the last button. {context} agrees, generously.",
	"A tidy loss. {context} was impressed and will not say so.",
	"There is a fresh star, and {context} has a free evening.",
	"You were a hop or two short. Hops can be arranged.",
	"{context} finished first and then had to wait for a compliment.",
	"That last game would look different one gap to the left.",
	"The tin is full again. Everyone is back at their point.",
	"{context} says best of three. {context} did not say it before.",
]
const CLOSE_AT := 8  # buttons home when a lost game still counts as close

var scheduler := Scheduler.new()


static func available() -> bool:
	return Engine.has_singleton("LocalNotifications") and TranslationServer.get_locale().begins_with("en")


## Which nudge the saved game has earned: {} when there is nothing real to say.
static func earned(st: Dictionary, someone: String, lead: int = 0) -> Dictionary:
	if st.is_empty() or st["by"].slice(lead).count(0) == 0:
		return {}
	if not R.is_over(st):
		return {"type": "loose_thread", "context": someone, "bank": LOOSE_THREAD}
	if st["winner"] != 0 and R.home_count(st, 0) >= CLOSE_AT:
		return {"type": "last_button", "context": someone, "bank": LAST_BUTTON}
	return {}


## `lead`: moves that were already made when the game began.
func offer(st: Dictionary, someone: String, day: int, lead: int = 0) -> Dictionary:
	var e := earned(st, someone, lead)
	if e.is_empty():
		return {"scheduled": false, "reason": "not_earned"}
	return scheduler.try_schedule(e["type"], e["context"], e["bank"], day)
