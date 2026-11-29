extends SceneTree
## Scene smoke checks for The Second Arrow: controls exist and pressing them changes state.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/second_arrow_rules.gd")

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
		print("The Second Arrow scene: %d checks, %d failures" % [checks, failures])
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	expect(app.absorb_button != null and app.dodge_button != null, "absorb and dodge buttons exist")
	expect(app.dissolve_button != null and app.start_button != null, "dissolve and start buttons exist")
	expect(app.restart_button != null and app.pace_button != null, "restart and pace buttons exist")
	expect(app.board != null and app.board.custom_minimum_size.y >= 300.0, "ridge board has a large tap area")
	expect(app.absorb_button.custom_minimum_size.y >= 48.0, "buttons are at least 48 px tall")
	expect(app.absorb_button.accessibility_name != "", "buttons carry accessible names")
	expect(app.state["status"] == Rules.STATUS_PLAYING, "a run is ready at launch")
	expect(not app.running, "the run waits for Start")

	app._tick(1.0)
	expect(app.state["time"] == 0.0, "nothing advances before Start")
	app.start_button.pressed.emit()
	expect(app.running, "Start begins the run")
	app._tick(2.1)
	expect(app.state["incoming"], "first arrow telegraphs")
	app.absorb_button.pressed.emit()
	expect(app.state["stance"] == Rules.STANCE_ABSORB, "absorb button changes the incoming stance")
	app.dodge_button.pressed.emit()
	expect(app.state["stance"] == Rules.STANCE_ABSORB, "a second stance is refused")
	app._tick(2.0)
	expect(int(app.state["landed"]) == 1, "first arrow lands even after absorb")
	var bounds: Vector2i = Rules.landing_bounds(Rules.STANCE_ABSORB)
	var spawned: int = (app.state["arrows"] as Array).size()
	expect(spawned >= bounds.x and spawned <= bounds.y, "absorb spawns one or two second arrows")
	for i in range(spawned):
		app.dissolve_button.pressed.emit()
	expect((app.state["arrows"] as Array).is_empty(), "dissolve nearest clears each arrow in turn")
	app.dissolve_button.pressed.emit()
	expect(app.message_label.text.begins_with("No Second Arrows"), "dissolve with none says so")

	app.pace_button.pressed.emit()
	expect(app.state["pace"] == Progress.PACE_SLOW, "pace button switches to slow and starts a new run")
	expect(not app.running and app.state["time"] == 0.0, "pace change waits for Start")
	app.restart_button.pressed.emit()
	expect(app.state["landed"] == 0, "restart clears the run")

	app.queue_free()
	await process_frame
	_cleanup()
	print("The Second Arrow scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
