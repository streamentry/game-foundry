extends RefCounted
## All onboarding, hint and hidden-rule copy in one place. Pure constants, no scene.

const TITLE: String = "The Difficult Guest"
const HOW_TO_PLAY: String = "A tea stall at night. Guests come one at a time, and you answer each one.\n- Tap one of the four replies under the guest's line.\n- Pour tea is always there. It takes no turn.\n- The Ledger in the Menu lists tonight's visits.\n- When a visit ends, press Next guest."

## Words and phrases that would give the hidden rule away. HOW_TO_PLAY must contain none.
const HIDDEN_RULE_WORDS: Array = [
	"listening reveals", "listening opens", "listening replies", "listen to", "don't be witty",
	"witty replies", "witty reply", "witty closes", "be kind", "reveals the worry", "drives them away",
]

const HINT_QUESTION: String = "What did the last guest say right before they left?"
const HINT_TRACK: String = "Watch the marker above the guest after each reply. Which way did it move?"
const HINT_PLAIN: String = "Listening replies move a guest toward what is bothering them. Witty replies move them away."

const OUTCOME_CUES: Dictionary = {"revealed": "Opened up", "stormed": "Walked out", "left": "Left"}
const LOCKED_CUE: String = "Finish the night before this one."
