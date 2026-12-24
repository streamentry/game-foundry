extends SceneTree
## The system rating request: only on a solved board at rest, only when it is due, once per release.
const Factory = preload("res://scripts/board_factory.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const GATE := "user://foundry_review_gate.json"

var checks := 0
var failures := 0
var asked := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _clean() -> void:
	asked = 0
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


## Two days with solves on record, the last one yesterday.
func _two_days() -> void:
	var file := FileAccess.open(GATE, FileAccess.WRITE)
	file.store_string(JSON.stringify({"count": 2, "days": 2, "day": ReviewBridge.local_day_ordinal() - 1, "attempt_day": 0, "release": 0}))
	file.close()


func _open() -> Node:
	var app = load("res://scenes/main.tscn").instantiate()
	app.review = ReviewBridge.new(GATE, func() -> bool:
		asked += 1
		return true)
	root.add_child(app)
	app.motion.reduced_motion = true
	await process_frame
	return app


func _solve(app: Node) -> void:
	app._set_angle(Factory.authored_angle(int(app.state["level"])))
	app._fire()


func _pause(app: Node) -> void:
	await create_timer(app.REST_SECONDS + 0.2).timeout


func _close(app: Node) -> void:
	app.queue_free()
	await process_frame


func _run() -> void:
	_clean()
	var app = await _open()
	_solve(app)
	await _pause(app)
	expect(app.review.completions() == 1 and asked == 0, "the first solve counts and asks nothing")
	await _close(app)

	_clean()
	_two_days()
	app = await _open()
	await _pause(app)
	expect(asked == 0, "never at launch")
	app._set_angle(-84.0)
	app._fire()
	await _pause(app)
	expect(not app.result["won"] and asked == 0, "never after a miss")
	app._retry()
	_solve(app)
	app._next()
	await _pause(app)
	expect(asked == 0, "never on the way into the next board")
	_solve(app)
	var touch := InputEventMouseButton.new()
	touch.button_index = MOUSE_BUTTON_LEFT
	touch.pressed = true
	app._input(touch)
	await _pause(app)
	expect(asked == 0, "never while the player is active")
	app._next()
	_solve(app)
	app.notification(Node.NOTIFICATION_APPLICATION_PAUSED)
	await _pause(app)
	expect(asked == 0, "never after leaving the app during the pause")
	app._onward()
	app.fire_button.pressed.emit()
	expect(app.result.is_empty(), "a double tap on Next board does not shoot the new board")
	_solve(app)
	await _pause(app)
	expect(asked == 1, "asked once a solved board lies at rest (%d)" % asked)
	app._next()
	_solve(app)
	await _pause(app)
	expect(asked == 1, "asked once per release")
	await _close(app)
	app = await _open()
	_solve(app)
	await _pause(app)
	expect(asked == 1, "and not again after a restart")
	await _close(app)
	_clean()
	print("review request checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
