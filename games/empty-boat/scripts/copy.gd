extends RefCounted
## Player-facing sentences that are not live readouts. Onboarding names the controls only.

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
