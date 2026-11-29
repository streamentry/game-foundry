extends SceneTree
## Accessibility checks: every visible button and every board cell has a
## screen-reader name, cell names follow the board, and special states are named.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for suffix in ["", ".tmp"]:
		var path: String = Progress.FILE_PATH + suffix
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(2026)
	_check_buttons(app, "play")

	for index in range(Rules.CELLS):
		expect(app.cell_panels[index].accessibility_name != "", "cell %d has a screen-reader name" % index)
	expect(app.cell_panels[0].accessibility_name.begins_with("Act I, Beat 1: "), "cell names give act and beat, got '%s'" % app.cell_panels[0].accessibility_name)

	var before: Array = []
	for panel in app.cell_panels:
		before.append(panel.accessibility_name)
	var direction: String = _legal(app.game)
	expect(direction != "", "a legal move exists")
	app._on_direction(direction)
	var changed: int = 0
	var named: bool = true
	for index in range(Rules.CELLS):
		var now: String = app.cell_panels[index].accessibility_name
		if now != before[index]:
			changed += 1
			var id: String = str(app.game["board"][index])
			named = named and (id == "" or now.contains(str(Rules.NAMES.get(id, id))))
	expect(changed >= 1, "a cell's name changes after a move that changes it")
	expect(named, "a changed cell names its new tile")

	app._paint_cell(5, Rules.MONTAGE)
	expect(app.cell_panels[5].accessibility_name.contains("montage"), "a Montage cell names the Montage state")
	app._paint_cell(5, "")
	expect(app.cell_panels[5].accessibility_name.ends_with("empty"), "an empty cell says it is empty")

	app.game = _stuck_state()
	app._refresh()
	_check_buttons(app, "wrap")
	expect(app.star_row.accessibility_name.begins_with("Rating: "), "the drawn stars have a spoken rating")

	app.queue_free()
	await process_frame
	_cleanup()
	print("Access: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_buttons(app, phase: String) -> void:
	var count: int = 0
	for node in app.find_children("*", "BaseButton", true, false):
		var button: BaseButton = node
		if not button.is_visible_in_tree():
			continue
		count += 1
		expect(button.accessibility_name != "", "%s: visible %s has a screen-reader name" % [phase, button.name])
	expect(count >= 9, "%s: the screen has its buttons (%d)" % [phase, count])


func _legal(state: Dictionary) -> String:
	for candidate in Rules.DIRECTIONS:
		if bool(Rules.apply_move(state, str(candidate))["changed"]):
			return str(candidate)
	return ""


func _stuck_state() -> Dictionary:
	var cycle: Array = ["setup", "hero", "chase", "romance"]
	var board: Array = []
	for r in range(Rules.SIZE):
		for c in range(Rules.SIZE):
			board.append(cycle[(c + r) % 4])
	return {"board": board, "score": 120, "moves": 9, "rng": 555, "over": true,
		"history": [], "changed": false}
