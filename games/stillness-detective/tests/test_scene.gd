extends SceneTree
## Scene checks: the main scene builds its controls at touch size and the
## controls change state when pressed.

const Progress = preload("res://scripts/progress.gd")
const MIN_TOUCH: float = 48.0
const MIN_FONT: int = 22

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame

	expect(app.state.get("solved") == false, "a fresh scene starts unsolved")
	expect(app.room != null and app.room.custom_minimum_size.y >= 400.0, "room has a large drawing area")
	expect(app.option_buttons.size() == 3, "three deduction options are built")
	var controls: Array = [app.eyes_button, app.pace_button, app.restart_button, app.close_note_button]
	controls.append_array(app.option_buttons)
	for control in controls:
		expect(control.custom_minimum_size.y >= MIN_TOUCH, "control is at least 48 px tall")
		expect(control.get_theme_font_size("font_size") >= MIN_FONT, "control text is at least 22 px")
	expect(app.status_label.text != "", "progress status is always shown")
	expect(app.notebook_label.text != "", "the notebook is always shown")
	expect(app.answer_box.visible == false, "the answer question stays hidden until five clues")

	expect(app.state["progress"]["floor_ring"] > 0.0, "stillness accumulates in the running scene")

	app.pace_button.pressed.emit()
	expect(app.state["pace"] == "gentle", "setting button switches to gentle")
	expect(app.pace_button.text == "Setting: Gentle", "setting button label follows the setting")
	expect(app.pace_label.text.begins_with("Gentle:"), "the settings text names the Gentle tolerances")
	app.pace_button.pressed.emit()
	expect(app.state["pace"] == "standard" and app.pace_label.text.begins_with("Standard:"),
		"the setting button switches back to standard")
	app.pace_button.pressed.emit()

	app.eyes_button.button_pressed = true
	expect(app.eyes_closed == true, "close eyes button sets the eyes state")

	app.option_buttons[0].pressed.emit()
	expect(app.feedback_label.text.begins_with("Find all five"),
		"an early answer is refused with a message")

	app.restart_button.pressed.emit()
	expect(Progress.fresh()["revealed"] == [] and app.state["revealed"].is_empty(),
		"restart clears the found clues")
	expect(app.state["pace"] == "gentle", "restart keeps the chosen pace")
	expect(app.eyes_closed == false, "restart opens the eyes again")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Stillness Detective scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
