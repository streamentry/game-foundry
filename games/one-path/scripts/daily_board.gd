extends RefCounted
## Today's board, kept across app restarts (QA checklist G7). The game stores the daily
## board's own state (the same dictionary shape as its journey save) here, apart from the
## journey save, with the date and whether the daily board was open when last saved.
## A board saved on another date is never returned. Corrupted files start fresh.
const PATH := "user://daily_board.json"


## Saves today's board state. `open` is true while the daily board is on screen.
static func save(date: String, open: bool, state: Dictionary) -> bool:
	var temporary := PATH + ".tmp"
	var file := FileAccess.open(temporary, FileAccess.WRITE)
	if file == null:
		return false
	file.store_string(JSON.stringify({"date": date, "open": open, "state": state}))
	file.flush()
	file.close()
	return DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary),
		ProjectSettings.globalize_path(PATH)) == OK


## The saved daily state for `date`, or {} when none was saved that day.
static func state_for(date: String) -> Dictionary:
	var data := _read()
	if str(data.get("date", "")) != date or typeof(data.get("state")) != TYPE_DICTIONARY:
		return {}
	return (data["state"] as Dictionary).duplicate(true)


## True when the daily board for `date` was on screen at the last save.
static func was_open(date: String) -> bool:
	var data := _read()
	return str(data.get("date", "")) == date and data.get("open", false) == true \
		and typeof(data.get("state")) == TYPE_DICTIONARY


static func clear_all() -> void:
	for path in [PATH, PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


static func _read() -> Dictionary:
	if not FileAccess.file_exists(PATH):
		return {}
	var file := FileAccess.open(PATH, FileAccess.READ)
	if file == null:
		return {}
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return {}
	return parser.data
