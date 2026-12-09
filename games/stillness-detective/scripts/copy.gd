extends RefCounted
## Every player-facing string outside the case files. The onboarding describes
## the controls only. HIDDEN_RULE_WORDS lists phrasings that would give away the
## rule that waiting without touching reveals clues; tests check the onboarding,
## the case intros and the progress cues against it.

const APP_TITLE: String = "Stillness Detective"
const HOW_TO_TITLE: String = "How to play"
const HOW_TO_PLAY: String = "Each case is one quiet room with five clues. Touch and hold an object to rest your finger on it. Close eyes dims the room. The notebook lists the clues you find. The menu holds the settings."
const HIDDEN_RULE_WORDS: PackedStringArray = [
	"stay still", "hold still", "keep still", "be still", "do nothing", "stop tapping",
	"wait without", "without touching", "be patient", "do not touch", "don't touch",
	"no touch", "stillness", "waiting", "patience",
]

## Hints appear after about a minute of touching in a case without a new clue.
## The first is a question; the second is plainer.
const HINTS: Array = [
	"Has anything in the room moved on its own?",
	"Try lifting your finger off the screen for a few seconds, with no touch at all, and watch the room.",
]

const IDLE_TEXT: String = "Nothing has started to answer yet. Touch and hold an object, or close your eyes near one."
const STIRRED_TEXT: String = "The room stirred, so that hold starts again."
const RESTART_TEXT: String = "A new morning. The same room, with the clues out of sight."
const WRONG_TEXT: String = "Not quite. Check the notebook and try another answer."
const EARLY_TEXT: String = "Find all five clues before you answer."
const CORRECT_TEXT: String = "Correct. The case is closed in your notebook."
const CASE_CLOSED_STAMP: String = "CASE CLOSED"
const SOLVED_STATUS: String = "Case solved. The notebook holds all five clues."
const LOCKED_TEXT: String = "Locked. Solve the case before this one to open it."
const NOTE_EMPTY: String = "No note open. Found clues stay in the notebook."
const NOTEBOOK_EMPTY: String = "Notebook: nothing found yet."
const CASE_FILE_BUTTON: String = "Read the case file"
const CASE_FILE_CLOSE: String = "Back to the cases"
const CASES_CLOSED: String = "%d of %d cases closed"
