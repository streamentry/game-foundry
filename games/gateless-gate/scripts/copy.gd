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
const LABEL_UNDO: String = "UNDO LAST MOVE"
const UNDONE: String = "Last move undone."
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

## One sentence per koan kind, shown after a room is passed. Past tense, what the player did.
const REFLECTIONS: Dictionary = {
	"gate": "You walked away, and the gate opened.",
	"return": "You left the start and came back to it.",
	"stillness": "You stayed still long enough for the way to show.",
	"chest": "You shut the lid and walked on.",
	"guardian": "You set down what you carried, or sat, and the guardian let you by.",
	"mirror": "You rested and sat, and the glass let go of your moves.",
	"rotate": "You sat, and the floor stopped turning.",
	"echoes": "You let the room go quiet between steps.",
	"key": "You put the key down on the pad and left it there.",
}
const REFLECTION_CLOSE: String = "Each part of the room asked for one thing."

## Shown on the Menu at these passed-room counts. Rooms 1 to 8 each ask for one kind;
## rooms 17 to 23 ask for two kinds; room 24 asks for three.
const MILESTONE_LINES: Dictionary = {
	8: "Eight rooms passed. Each room so far has asked for one thing.",
	16: "Sixteen rooms passed. From here the rooms ask for two things at once.",
	24: "All twenty-four rooms passed. Any room can be walked again from the Menu.",
}
const LABEL_PASSED: String = "passed"

## Board description limit for screen readers.
const BOARD_LIMIT: int = 300
const NO_CELL: Vector2i = Vector2i(-1, -1)


## Joins the reflections of a room's kinds in order. Unknown kinds are skipped.
## With more than two known kinds, the first two are used and a closing line is added.
static func reflection(kinds: Array) -> String:
	var lines: PackedStringArray = PackedStringArray()
	for kind in kinds:
		var key: String = str(kind)
		if REFLECTIONS.has(key):
			lines.append(str(REFLECTIONS[key]))
	if lines.is_empty():
		return ""
	if lines.size() > 2:
		return "%s %s %s" % [lines[0], lines[1], REFLECTION_CLOSE]
	return " ".join(lines)


static func rooms_heading(passed: int, total: int) -> String:
	return "ROOMS — %d OF %d PASSED" % [passed, total]


## One string for a screen reader, at most BOARD_LIMIT characters. Columns and rows
## are 1-based. Object sentences are dropped from the end when the text is too long.
static func board_description(state: Dictionary, room_name: String, shut_reason: String) -> String:
	var pos: Vector2i = state["pos"]
	var seat: String = ", seated" if bool(state["seated"]) else ""
	var exit_cell: Vector2i = state["exit"]
	var way: String = "way open"
	if shut_reason != "":
		way = "way shut: %s" % _lower_first(shut_reason.trim_suffix("."))
	var head: String = "Board for %s. You are at %s%s. Exit at %s, %s." % [
		room_name, _at(pos), seat, _at(exit_cell), way,
	]
	var items: Array[String] = _object_lines(state)
	var text: String = _with_items(head, items)
	while text.length() > BOARD_LIMIT and not items.is_empty():
		items.pop_back()
		text = _with_items(head, items)
	return text


static func _object_lines(state: Dictionary) -> Array[String]:
	var out: Array[String] = []
	var kinds: Array = state["kinds"]
	var held: String = str(state["held"])
	if held != "":
		out.append("You hold the %s." % held)
	var staff: Vector2i = state["staff"]
	if staff != NO_CELL:
		out.append("Staff at %s." % _at(staff))
	var key: Vector2i = state["key"]
	if key != NO_CELL:
		out.append("Key at %s." % _at(key))
	var pad: Vector2i = state["pad"]
	if pad != NO_CELL:
		out.append("Pad at %s." % _at(pad))
	var guardian: Vector2i = state["guardian"]
	if guardian != NO_CELL:
		out.append("Guardian at %s." % _at(guardian))
	if "chest" in kinds:
		var chest: Vector2i = state["chest"]
		var lid: String = "open" if bool(state["chest_open"]) else "shut"
		out.append("Chest at %s, lid %s." % [_at(chest), lid])
	if "mirror" in kinds and not bool(state["mirror_off"]):
		out.append("Glass wall up.")
	var echoes: Array = state["echoes"]
	if not echoes.is_empty():
		var noise: String = "loud" if bool(state["echo_loud"]) else "quiet"
		out.append("Crowded squares: %d, the room is %s." % [echoes.size(), noise])
	if bool(state["rotating"]):
		out.append("The floor is turning.")
	return out


static func _with_items(head: String, items: Array[String]) -> String:
	var text: String = head
	for item in items:
		text += " " + item
	return text


static func _at(cell: Vector2i) -> String:
	return "column %d, row %d" % [cell.x + 1, cell.y + 1]


static func _lower_first(text: String) -> String:
	if text == "":
		return text
	return text.substr(0, 1).to_lower() + text.substr(1)
