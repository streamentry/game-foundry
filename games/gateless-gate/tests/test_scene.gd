extends SceneTree
## Scene checks for The Gateless Gate: the main scene loads, its controls exist,
## and pressing controls changes the state through the rules.

const Progress = preload("res://scripts/progress.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		_cleanup()
		print("Gateless Gate scene: %d checks, %d failures" % [checks, failures])
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame

	expect(app.state["room"] == 0, "the first room opens for a new player")
	expect(app.board != null, "the board is built")
	for key in ["up", "down", "left", "right", "sit", "put_down", "wait", "hint",
			"open_chest", "close_chest", "pace", "restart", "previous", "next"]:
		expect(app.buttons.has(key), "control %s exists" % key)
	for key in ["up", "down", "left", "right", "sit", "put_down", "wait", "hint", "restart"]:
		expect(app.buttons[key].custom_minimum_size.y >= 48.0, "%s is at least 48 px tall" % key)
		expect(app.buttons[key].get_theme_font_size("font_size") >= 22, "%s text is at least 22 px" % key)
	expect(app.buttons["next"].disabled, "next room waits until this room is passed")
	expect(app.buttons["put_down"].disabled, "put down is unavailable with empty hands")
	expect(not app.buttons["open_chest"].visible, "chest controls are hidden outside the chest room")

	app.buttons["down"].pressed.emit()
	expect(app.state["pos"] == Vector2i(2, 4), "the down control moves the figure")
	expect(bool(app.state["gate_open"]), "walking away from the gate opens it in the scene")
	app.buttons["up"].pressed.emit()
	expect(app.state["pos"] == Vector2i(2, 3), "the up control moves the figure back")
	app.board.cell_tapped.emit(Vector2i(2, 4))
	expect(app.state["pos"] == Vector2i(2, 4), "tapping a neighbouring square steps toward it")
	app.buttons["restart"].pressed.emit()
	expect(app.state["pos"] == Vector2i(2, 3) and int(app.state["attempts"]) == 0,
		"restart returns the room to its start")

	app.buttons["up"].pressed.emit()
	app.buttons["up"].pressed.emit()
	expect(app.state["pos"] == Vector2i(2, 3) and not bool(app.state["solved"]),
		"pushing at the shut gate does nothing")
	expect(app.message != "", "a refused push explains itself on screen")
	expect(app.status_label.text.find(app.message) != -1, "the explanation is shown in the status text")

	for verb in ["down", "up", "up"]:
		app.buttons[verb].pressed.emit()
	expect(bool(app.state["solved"]), "the walk-away route passes the first room in the scene")
	expect(not app.buttons["next"].disabled, "next room opens once this room is passed")
	app.buttons["next"].pressed.emit()
	expect(app.state["room"] == 1, "next room loads the guardian")
	expect(app.buttons["next"].disabled, "the new room starts unsolved")

	app.buttons["pace"].pressed.emit()
	expect(bool(app.slow_pace) and app.buttons["pace"].text.find("SLOW") != -1, "pace toggles to slow")
	app.buttons["pace"].pressed.emit()
	expect(not bool(app.slow_pace), "pace toggles back to normal")

	var saved: Dictionary = Progress.load_saved()
	expect(int(saved["unlocked"]) == 1 and int(saved["room"]) == 1, "unlocked and current room are saved")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Gateless Gate scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
