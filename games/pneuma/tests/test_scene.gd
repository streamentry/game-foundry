extends SceneTree
## Instantiates the Pneuma scene, checks the controls, and confirms that
## pressing Start and holding the big button changes the flight.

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
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	await process_frame

	expect(app.hold_button != null and app.hold_button.custom_minimum_size.y >= 48.0, "hold button is at least 48 px tall")
	expect(app.start_button != null and app.restart_button != null, "start and restart buttons exist")
	expect(app.pace_button != null and app.pace_button.text.begins_with("Pace"), "pace setting is visible")
	expect(app.previous_button.disabled and app.next_button.disabled, "course one cannot go back and the next course is locked")
	expect(app.flight["status"] == "flying" and app.flight["t"] == 0.0, "scene starts with an idle flight")
	expect(not app.running, "flight waits until started")

	app.start_button.pressed.emit()
	await process_frame
	expect(app.running, "start button starts the flight")
	for i in range(12):
		await process_frame
	expect(float(app.flight["t"]) > 0.0 and float(app.flight["x"]) > 0.0, "frames advance the flight")

	app.hold_button.button_down.emit()
	await process_frame
	expect(app.pointer_holding, "holding the big button registers")
	await process_frame
	expect(app.flight["holding"] == true, "held input reaches the rules")
	app.hold_button.button_up.emit()
	await process_frame
	expect(not app.pointer_holding, "releasing the big button clears the hold")

	var before_pace: String = String(app.progress["pace"])
	app.pace_button.pressed.emit()
	await process_frame
	expect(String(app.progress["pace"]) != before_pace, "pace button switches Normal and Slow")
	expect(app.flight["pace"] == app.progress["pace"], "new flight uses the chosen pace")

	app.restart_button.pressed.emit()
	await process_frame
	expect(not app.running and float(app.flight["t"]) == 0.0, "restart gives a fresh idle flight")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Pneuma scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
