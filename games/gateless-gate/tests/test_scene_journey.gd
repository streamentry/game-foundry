extends SceneTree
## Scene checks for this run's additions: UNDO in the play screen, the pass
## reflection and gate light, milestone lines, passed marks in the Menu, and the
## board's screen-reader description.

const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")
const Rules = preload("res://scripts/rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	root.size = Vector2i(414, 896)
	var app: Node = (load("res://scenes/main.tscn") as PackedScene).instantiate()
	root.add_child(app)
	for _frame in range(3):
		await process_frame
	app.buttons["start"].pressed.emit()

	expect(app.buttons["undo"].disabled, "UNDO is unavailable before any accepted move")
	var start: Vector2i = app.state["pos"]
	var described: String = app.board.accessibility_name
	app.buttons["down"].pressed.emit()
	expect(app.state["pos"] != start, "the first move is accepted")
	expect(app.board.accessibility_name != described, "the board description follows the figure")
	expect(app.board.accessibility_name.length() <= Copy.BOARD_LIMIT, "the board description stays short")
	expect(not app.buttons["undo"].disabled, "UNDO is offered after an accepted move")
	app.buttons["undo"].pressed.emit()
	expect(app.state["pos"] == start and not bool(app.state["gate_open"]), "UNDO puts the figure back and shuts the gate again")
	expect(app.message == Copy.UNDONE, "UNDO says what it did")
	expect(app.buttons["undo"].disabled, "nothing left to undo")

	app.buttons["down"].pressed.emit()
	app.buttons["up"].pressed.emit()
	app.buttons["up"].pressed.emit()
	expect(Rules.is_solved(app.state), "room 1 passes after walking away and back")
	expect(app.message.find(Copy.REFLECTIONS["gate"]) != -1, "the pass names what the player did")
	expect(app.buttons["undo"].disabled, "a passed room cannot be undone")
	expect(app.board.light_t >= 0.0, "the gate light starts on the pass")
	expect(app.status_label.text.find("NEXT ROOM") != -1, "the next room is pointed out")

	## A save that sits one room before the first milestone.
	app.progress["unlocked"] = 7
	app._go_room(7)
	expect(app.board.light_t < 0.0, "a new room starts unlit")
	var line: String = app._pass_message(Progress.milestone(7, 8))
	expect(line.find(Copy.MILESTONE_LINES[8]) != -1, "the eighth pass adds its milestone line")
	expect(app._pass_message(Progress.milestone(8, 8)).find(Copy.MILESTONE_LINES[8]) == -1,
		"a replayed room adds no milestone line")

	app.buttons["menu"].pressed.emit()
	expect(app.menu_rooms_heading.text == Copy.rooms_heading(7, 24), "the Menu heading counts passed rooms")
	expect(app.buttons["room_0"].text.ends_with(Copy.LABEL_PASSED), "a passed room is marked passed")
	expect(not app.buttons["room_7"].text.ends_with(Copy.LABEL_PASSED), "the current room is not marked passed")
	app.buttons["close"].pressed.emit()

	print("Gateless Gate scene journey: %d checks, %d failures" % [checks, failures])
	app.queue_free()
	_cleanup()
	quit(0 if failures == 0 else 1)
