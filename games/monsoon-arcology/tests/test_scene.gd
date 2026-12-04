extends SceneTree
## The scene builds offline, a swipe and a key both move the board, and the
## banner shows the season forecast.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const MainScript = preload("res://scripts/main.gd")
const B = preload("res://tests/board_text.gd")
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
	push_error("Scene test watchdog: UI did not finish; inspect preceding runtime error")
	quit(1)


func _cleanup() -> void:
	for suffix in ["", ".tmp", Progress.BAD_SUFFIX]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "project scene loads")
	if packed == null:
		quit(1)
		return
	var app: Node = packed.instantiate()
	root.add_child(app)
	await process_frame
	expect(app.game["moves"] == 0 and app.tiles.size() == 16, "fresh run shows sixteen cells")
	expect(app.season_name_label.text == "Temperate", "opens in Temperate")
	expect(app.forecast_label.text == "Next: Heatwave in 15 moves", "banner forecast at move 0 says Heatwave in 15 moves")
	expect(app.undo_button.disabled, "undo is disabled before any move")
	var before: String = JSON.stringify(app.game["grid"])
	var moved: bool = false
	for direction in ["left", "up", "right", "down"]:
		app._try_move(direction)
		if int(app.game["moves"]) == 1:
			moved = true
			break
	expect(moved, "a swipe direction changes the board through the UI")
	expect(JSON.stringify(app.game["grid"]) != before, "board differs after the UI move")
	expect(not app.undo_button.disabled, "undo enables after a move")
	expect(FileAccess.file_exists(Progress.FILE_PATH), "successful move is saved locally")
	app._undo()
	expect(JSON.stringify(app.game["grid"]) == before and int(app.game["moves"]) == 0, "undo restores the board")
	app._refresh([])
	app._on_reduce_toggled(true)
	expect(bool(app.progress["reduce_motion"]), "reduce-motion toggle is stored")
	app._on_reduce_toggled(false)
	app.game["moves"] = 12
	app._refresh([])
	expect(app.forecast_label.text == "Next: Heatwave in 3 moves", "banner forecast at move 12 says Heatwave in 3 moves")
	app.game["moves"] = 15
	app._refresh([])
	expect(app.season_name_label.text == "Heatwave" and app.background.color == app.TINTS["heatwave"], "Heatwave is named and tints the background")
	expect(app.rule_label.text.contains("Top row wilts"), "banner states the Heatwave rule in words")
	expect(MainScript.swipe_direction(Vector2(60, 10)) == "right", "a 60 px rightward drag is a right swipe")
	expect(MainScript.swipe_direction(Vector2(-10, 50)) == "down", "dominant vertical axis wins")
	expect(MainScript.swipe_direction(Vector2(30, 20)) == "", "a short drag does nothing")
	app.game["moves"] = 0
	app.game["grid"] = B.grid([". . . 1", ". . . .", ". . . .", ". . . ."])
	app.game["over"] = false
	app._refresh([])
	expect(app._key_direction(KEY_A) == "left" and app._key_direction(KEY_DOWN) == "down", "arrow keys and WASD map to directions")
	var key: InputEventKey = InputEventKey.new()
	key.keycode = KEY_LEFT
	key.physical_keycode = KEY_LEFT
	key.pressed = true
	app.get_viewport().push_input(key)
	await process_frame
	expect(int(app.game["moves"]) == 1, "a real left-arrow key event moves the board")
	app.qa_tip()
	expect(app.message_text.begins_with("Try ") and Rules.SWIPE_DIRECTIONS.has(app.tip_direction), "Tip names a direction and gives a reason")
	for direction in ["left", "up", "right", "down"]:
		if bool(Rules.apply_move(app.game, direction)["changed"]):
			app._try_move(direction)
			break
	expect(int(app.game["moves"]) == 2 and app.tip_direction == "", "a successful move clears the tip highlight")
	var probe_before: int = 0
	for tile in app.tiles:
		probe_before += int(tile.draw_count)
	for t in range(1, 12):
		app.tiles[t - 1].set_cell("plant", t)
	app.tiles[11].set_cell("water", 1)
	await process_frame
	await process_frame
	var probe_after: int = 0
	for tile in app.tiles:
		probe_after += int(tile.draw_count)
	expect(probe_after > probe_before, "tile drawing runs for every tier and water without error")
	var needed: Vector2 = app.column.get_combined_minimum_size()
	expect(needed.y <= 896.0 - 22.0, "all controls fit a 414 x 896 screen without scrolling (%d px)" % int(needed.y))
	expect(needed.x <= 414.0 - 24.0, "widest control fits the 390 px content width (%d px)" % int(needed.x))
	app._show("howto")
	expect(app._overlay_open(), "overlay blocks play while open")
	app._try_move("left")
	app._hide_overlays()
	app.queue_free()
	await process_frame
	_cleanup()
	var broken: FileAccess = FileAccess.open(Progress.FILE_PATH, FileAccess.WRITE)
	broken.store_string("{not json")
	broken.close()
	var recovered: Node = packed.instantiate()
	root.add_child(recovered)
	await process_frame
	expect(recovered.load_status == "unreadable", "a damaged save reports unreadable on start")
	expect(recovered.message_text.contains("could not be read"), "the start screen says the saved run could not be read")
	expect(FileAccess.file_exists(Progress.FILE_PATH + Progress.BAD_SUFFIX), "the damaged save is kept as a .bad copy")
	recovered.queue_free()
	await process_frame
	_cleanup()
	print("Scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
