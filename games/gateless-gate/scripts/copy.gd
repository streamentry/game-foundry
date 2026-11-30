extends RefCounted
## Player-facing text for onboarding and controls. Plain words only.
## HOW_TO_PLAY explains the controls and nothing about what solves a room.

const GAME_TITLE: String = "The Gateless Gate"
const FIRST_RUN_TITLE: String = "How to play"
const START_BUTTON: String = "Start"

const HOW_TO_PLAY: String = """Arrow buttons move you, or tap a square. SIT, PUT DOWN and WAIT are the other buttons. PUT DOWN sets down what your hands hold. A refused press says why. Menu has rooms and hints. Nothing is timed."""

## Words and phrases that would give the twist away. HOW_TO_PLAY must contain none
## of them (case-insensitive). Control names such as PUT DOWN are not listed.
const HIDDEN_RULE_WORDS: PackedStringArray = [
	"walk away", "step away", "step back", "come back", "go back", "stop trying",
	"do nothing", "the opposite", "let go", "stop pressing", "stay still", "be still",
	"keep still", "turn away", "opposite way", "backwards", "reverse",
]

const LABEL_UP: String = "UP"
const LABEL_DOWN: String = "DOWN"
const LABEL_LEFT: String = "LEFT"
const LABEL_RIGHT: String = "RIGHT"
const LABEL_SIT: String = "SIT"
const LABEL_PUT_DOWN: String = "PUT DOWN"
const LABEL_WAIT: String = "WAIT"
const LABEL_OPEN_LID: String = "Open lid"
const LABEL_SHUT_LID: String = "Shut lid"
const LABEL_HINT: String = "HINT"
const LABEL_RESTART: String = "Restart this room"
const LABEL_RESTART_CONFIRM: String = "Confirm: restart this room"
const LABEL_PREVIOUS: String = "PREVIOUS ROOM"
const LABEL_NEXT: String = "NEXT ROOM"
const LABEL_MENU: String = "Menu"
const LABEL_CLOSE: String = "CLOSE"
const LABEL_ROOMS: String = "ROOMS"
const LABEL_SETTINGS: String = "SETTINGS"
const LABEL_HOW_TO: String = "HOW TO PLAY"
const LABEL_PACE_STANDARD: String = "PACE: STANDARD"
const LABEL_PACE_GENTLE: String = "PACE: GENTLE"
const LABEL_MOTION_ON: String = "REDUCE MOTION: ON"
const LABEL_MOTION_OFF: String = "REDUCE MOTION: OFF"
const LABEL_LOCKED: String = "Locked"
