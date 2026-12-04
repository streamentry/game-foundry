extends RefCounted
## All player-facing onboarding and hint text. Onboarding explains the controls only.
## HIDDEN_RULE_WORDS must never appear in HOW_TO_PLAY (tests/test_copy.gd checks it).

const HOW_TO_PLAY: String = "Thoughts drift in from the edge of the courtyard toward the ring in the middle.\n\n" \
    + "Name a thought by pressing its name button under the courtyard while the thought is inside the ring. Each button shows the name and a shape.\n\n" \
    + "Hold a gold thought to grab it. Keep holding until the ring around it fills, or tap it and press Hold on.\n\n" \
    + "To strike a red thought, swipe across it, or tap it and press Push away.\n\n" \
    + "Thoughts that reach the centre add to the clutter count. Five ends the session. A session clears only when every thought has left the courtyard and none reached the centre.\n\n" \
    + "Start again replays the same session. Clearing one session opens the next. Menu holds Sessions and Settings.\n\n"

const HIDDEN_RULE_WORDS: PackedStringArray = [
    "split", "splits", "splitting", "dissolve", "dissolves", "dissolved", "dissolving",
    "don't grab", "don't strike", "do not grab", "do not strike",
    "naming makes", "noting makes", "naming clears", "naming removes", "makes more",
    "two smaller", "more thoughts", "let it go", "lets it go",
]

## First-run panel: controls only, short enough to read without scrolling at 100% text.
const FIRST_RUN_TIP: String = "Thoughts drift toward the ring. Name a thought with its button while it is inside the ring. Hold a gold thought, or tap it and press Hold on, to grab it. Swipe a red thought, or tap it and press Push away, to strike it. The full guide is under Menu, How to play."

const HINT_QUESTION: String = "Hint: What happened to the thoughts you grabbed?"
const HINT_PLAIN: String = "Hint: Grabbing and striking make more thoughts. Naming a thought while it is in the ring is what clears it."

const MSG_NAMED: String = "Named: %s."
const MSG_NOT_IN_RING: String = "Nothing named %s is in the ring right now."
const MSG_GRABBED: String = "Grabbed. The number that fades is not a score."
const MSG_STRUCK: String = "Struck."
const MSG_HOLD: String = "Keep holding to grab. %d%% of the way."
const MSG_HOLD_SHORT: String = "Hold a gold thought a little longer to grab it."
const MSG_SWIPE: String = "Swipe across a red thought to strike it."
const MSG_SELECTED: String = "Selected. Press Push away, or swipe across it, to strike it."
const MSG_SELECTED_GOLD: String = "Selected. Press Hold on to grab it, or keep holding the thought."
const MSG_NEUTRAL: String = "%s cannot be grabbed or struck. Name it while it is in the ring."
const MSG_CANCELLED: String = "That was a drag, not a hold. Hold still on a gold thought to grab it."
const MSG_CLEARED: String = "Session cleared. Every thought left the board and the centre stayed empty."
const MSG_FAILED: String = "The centre filled with clutter. Start again when ready."
const MSG_LEFT_CENTRE: String = "Some thoughts reached the centre, so this session did not clear. Start again when ready."
const MSG_ENDED_LAST: String = "All sessions are cleared. Replay any session from the list."
const MSG_STARTED: String = "Session %d, %s. Watch the ring."
const MSG_CHAPTER_DONE: String = "Chapter complete: %s. A stone is set on the rim."
const MSG_RESUMED: String = "Resumed where you left off."
