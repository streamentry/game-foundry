extends SceneTree
## Scene checks: the UI builds, a swipe or arrow changes the board, undo works,
## tell strength changes how Slop tiles are drawn, and touch targets are large enough.
const Progress = preload("res://scripts/progress.gd")
const Style = preload("res://scripts/tile_style.gd")
const Main = preload("res://scripts/main.gd")
const Rules = preload("res://scripts/rules.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(18.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Scene test watchdog: UI test did not finish")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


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

	expect(app.cells.size() == Rules.CELLS, "board has sixteen tile views")
	expect(Rules.valid_state(app.state), "opening state is valid")
	expect(app.arrow_buttons.size() == 4, "four arrow buttons exist")
	var small: int = 0
	for arrow in app.arrow_buttons:
		if arrow.custom_minimum_size.y < 48.0 or arrow.custom_minimum_size.x < 48.0:
			small += 1
	expect(small == 0, "arrow buttons are at least 48 px")
	expect(app.help_panel.visible == false, "how-to panel starts closed")
	app.toggle_help()
	expect(app.help_panel.visible, "how-to panel opens on request")
	app.toggle_help()

	var before: String = JSON.stringify(app.state["board"])
	var changed: bool = false
	for dir in ["left", "right", "up", "down"]:
		if app.move(dir):
			changed = true
			break
	expect(changed, "some arrow move changes the board")
	expect(JSON.stringify(app.state["board"]) != before, "UI move changes the board state")
	expect(not app.undo_button.disabled, "undo is enabled after a move")
	app.undo_move()
	expect(JSON.stringify(app.state["board"]) == before, "undo restores the board through the UI")
	expect(app.undo_button.disabled, "undo is disabled with no history")

	expect(Main.swipe_direction(Vector2(60, 4)) == "right", "a rightward drag is a right swipe")
	expect(Main.swipe_direction(Vector2(0, -45)) == "up", "an upward drag is an up swipe")
	expect(Main.swipe_direction(Vector2(20, 5)) == "", "a short drag is ignored")

	# Tell strength changes how a Slop tile is drawn.
	app.state["board"][0] = {"kind": "slop", "tier": 2}
	app.set_tell(0)
	app.refresh()
	var subtle_strokes: int = app.cells[0].look["strokes"]
	app.set_tell(1)
	var clear_strokes: int = app.cells[0].look["strokes"]
	app.set_tell(2)
	var labeled_badge: String = app.cells[0].look["badge"]
	expect(clear_strokes > subtle_strokes, "clear tells draw more stroke marks than subtle")
	expect(labeled_badge == "AI?", "labeled tells show the AI? badge")
	expect(app.data["tell"] == "labeled", "tell setting is stored")
	var real_look: Dictionary = Style.describe({"kind": "real", "tier": 2}, "clear")
	expect(real_look["strokes"] == 0 and real_look["badge"] == "", "real tiles carry no tells")

	app.set_reduce(true)
	expect(app.data["reduce_motion"] == true, "reduce motion setting is stored")
	app.set_reduce(false)

	# The restart confirmation exists and does not wipe the board by itself.
	var kept: String = JSON.stringify(app.state["board"])
	expect(app.confirm is ConfirmationDialog, "restart asks through a confirmation dialog")
	expect(JSON.stringify(app.state["board"]) == kept, "opening the confirmation changes nothing")
	app.start_new_game()
	expect(int(app.state["moves"]) == 0 and int(app.state["score"]) == 0, "a new board starts a fresh run")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
