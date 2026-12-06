extends RefCounted
## Words on screen for Slowstep. HOW_TO_PLAY explains the controls only. It must
## never state the hidden rule; test_copy.gd checks it against HIDDEN_RULE_WORDS.

const TITLE: String = "Slowstep"
const HOW_TO_PLAY: String = "Tap Step, or the space bar, as each foot lands.\nChoose Short, Medium or Long before you begin.\nFinished walks go to the Gallery."
const START_HINT: String = "Choose a walk length, then tap Step as each foot lands."
const FIRST_STEP: String = "Tap Step as each foot lands. Your first step paints the first mark."
const SAVE_RECOVERED: String = "Your saved walks could not be read, so a fresh page is ready."
const WALKING: String = "Keep walking. Tap Step as each foot lands."
const FINISHED: String = "Walk finished. Clean strokes: %d. Smudges: %d. Saved to the Gallery."
const HINT_QUESTION: String = "What did the ink do when you hurried?"
const HINT_PLAIN: String = "Steps that come too fast, or that change speed suddenly, smudge the ink."
const HIDDEN_RULE_WORDS: PackedStringArray = [
    "slowly", "slow", "steady", "steadily", "don't rush", "do not rush", "rush",
    "hurry", "hurried", "smudge", "clean", "even", "take your time", "unhurried", "rhythm",
]


static func hint_for(stage: int) -> String:
    if stage == 1:
        return HINT_QUESTION
    if stage >= 2:
        return HINT_PLAIN
    return ""
