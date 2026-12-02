extends RefCounted
## Player-facing sentences that are not live readouts. Onboarding names the controls only.

const Stretches = preload("res://scripts/stretches.gd")

const TITLE: String = "Empty Boat"
const TAGLINE: String = "A short river run, one stretch at a time."
const HOW_TO_PLAY: String = "Hold Left or Right, or drag the river, to steer. A piece button drops a piece when the message on the river says it is ready. Reach the mouth before Fluster reaches 100."

## Words that would give the hidden rule away. Onboarding must contain none of them.
const HIDDEN_RULE_WORDS: PackedStringArray = [
	"lighter", "lighten", "lightweight", "heavier", "heavy", "weight", "mass",
	"smaller", "let go of", "stop steering", "drop everything", "stillness",
	"release the controls", "lose weight", "shed",
]

const HINT_AFTER_QUESTION: int = 2
const HINT_AFTER_PLAIN: int = 4
const HINT_QUESTION: String = "What happens when you stop fighting the current for a moment?"
const HINT_PLAIN: String = "Try a piece button only when the message above the river says it is ready. Watch the boat after each one."


## A hint appears only after the same stretch has been lost twice. The first hint is a question.
static func hint_for(losses: int) -> String:
	if losses >= HINT_AFTER_PLAIN:
		return HINT_PLAIN
	if losses >= HINT_AFTER_QUESTION:
		return HINT_QUESTION
	return ""


## Cleared-count milestones that earn a line under the win.
const MILESTONE_COUNTS: Array = [10, 25, 50, 60]
const MILESTONE_LINES: Dictionary = {
	10: "Ten stretches cleared. The river has stopped introducing itself.",
	25: "Twenty-five stretches cleared. Nobody is counting, except this line.",
	50: "Fifty stretches cleared. The sea is starting to smell close.",
	60: "All sixty stretches cleared. The river has nothing more to add.",
}


## One dry line under a first-time win, or "". A count milestone wins over a reach end.
## Re-clearing a stretch (no change in the cleared count) never gives a line.
static func milestone_for(cleared_before: int, cleared_after: int, index: int) -> String:
	if cleared_after <= cleared_before:
		return ""
	var reached: int = 0
	for count in MILESTONE_COUNTS:
		if cleared_before < count and count <= cleared_after:
			reached = count
	if reached > 0:
		return MILESTONE_LINES[reached]
	if Stretches.is_reach_end(index):
		return "%s behind you. Twelve stretches of it." % Stretches.reach_name(index)
	return ""
