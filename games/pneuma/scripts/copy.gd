extends RefCounted
## All player-facing text that teaches or hints. Onboarding explains the
## controls only. HIDDEN_RULE_WORDS must never appear in HOW_TO_PLAY (test_onboarding.gd).

const APP_NAME: String = "Pneuma"

const HOW_TO_PLAY: String = "Press and hold the board, or the big button, to lift the kite. Let go to glide and sink.\n\nFly through each gap without touching the ground, the ceiling or a gap edge."

const HIDDEN_RULE_WORDS: PackedStringArray = [
	"turbulence", "quick", "rapid", "switch", "tap", "rhythm", "steady", "slowly",
	"breathe", "breath", "buffet", "panic", "slow rhythm", "steady breath", "don't tap",
	"do not tap", "breathe slowly", "slow breath",
]

const HINT_QUESTION: String = "Hint: What did quick presses do to the air?"
const HINT_PLAIN: String = "Hint: Quick presses stir the air. Try even holds."

const BUTTON_HOLD: String = "HOLD to lift"
const BUTTON_HOLDING: String = "Lifting: keep holding"
const BUTTON_RESTART: String = "Restart course"
const CONFIRM_RESTART: String = "Restart this course? The run in progress is lost."
const BUTTON_CONFIRM_RESTART: String = "Yes, restart"
const BUTTON_KEEP_FLYING: String = "Keep flying"
const BUTTON_MENU: String = "Menu"
const BUTTON_COURSES: String = "Courses"
const TAP_TO_START: String = "Tap here to start flying"
const MENU_TITLE: String = "Menu"
const BUTTON_SETTINGS: String = "Settings"
const BUTTON_HELP: String = "How to play"
const BUTTON_BACK: String = "Back to flying"
const BUTTON_START_FLYING: String = "Start flying"
const OVERLAY_TITLE: String = "How to play"

const STATUS_IDLE: String = "Hold the board to begin."
const STATUS_RISE: String = "Lifting. Let go to glide."
const STATUS_GLIDE: String = "Gliding and sinking."
const STATUS_CLEARED: String = "Cleared. Next course is open."
const STATUS_LAST_CLEARED: String = "Cleared. That was the last course."
const STATUS_CLEARED_SHORT: String = "Cleared."
const BUTTON_NEXT: String = "Next course"
const STATUS_RESTART: String = "Hold to try again."

const COURSE_TITLE: String = "Courses"
const COURSE_HELP: String = "Finish a course to open the next one. Locked courses stay closed until then."
const SETTINGS_TITLE: String = "Settings"
const SETTINGS_TEXT: String = "Text size"
const SETTINGS_PACE: String = "Pace"
const SETTINGS_MOTION: String = "Reduce motion"
const SETTINGS_NOTE: String = "Slow pace stretches the whole flight. Reduce motion stills the guide ring. The air still moves the kite, because that is part of the course."
const ON: String = "on"
const OFF: String = "off"
const PACE_NORMAL: String = "Normal"
const PACE_SLOW: String = "Slow"
const SETTINGS_VIBRATION: String = "Vibration"
const VIBRATION_NOTE: String = "Vibration gives a light tick at each gap and a soft pattern when a course is cleared."

const NO_SOUND_NOTE: String = "This version has no sound."
