extends SceneTree
## Suggest: the one-ply hint. Pure checks on rules.gd suggest() over seeded games, then the
## real scene: the Suggest button names a move in its status line and changes nothing else.
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const GAMES: int = 200
const STEPS: int = 30
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Progress.remove_files()
	for seed_value in range(1, GAMES + 1):
		var state: Dictionary = Rules.new_game(seed_value)
		for step in STEPS + 1:
			_check_state(state, "seed %d step %d" % [seed_value, step])
			# The same board with no fuel, so the rotation refusal is exercised too.
			var no_fuel: Dictionary = state.duplicate(true)
			no_fuel["fuel"] = 0
			_check_state(no_fuel, "seed %d step %d no fuel" % [seed_value, step])
			state = Rules.apply_move(state, Rules.DIRS[step % Rules.DIRS.size()])
	var locked: Dictionary = Rules.new_game(7)
	locked["over"] = true
	expect(Rules.suggest(locked).is_empty(), "a game-over state gets no suggestion")
	await _check_scene()
	Progress.remove_files()
	print("Suggest: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_state(state: Dictionary, label: String) -> void:
	var before: String = JSON.stringify(state)
	var first: Dictionary = Rules.suggest(state)
	var second: Dictionary = Rules.suggest(state)
	expect(JSON.stringify(first) == JSON.stringify(second), "%s: suggest is deterministic" % label)
	expect(JSON.stringify(state) == before, "%s: suggest does not mutate the state" % label)
	if bool(state["over"]):
		expect(first.is_empty(), "%s: no suggestion when over" % label)
		return
	var blocked: bool = Rules.rotation_blocked(state)
	var best_gain: int = -1
	var best_dir: String = ""
	for dir in Rules.DIRS:
		if blocked and (dir == "left" or dir == "right"):
			continue
		var result: Dictionary = Rules.preview(state["cells"], String(dir))
		if bool(result["changed"]) and int(result["gain"]) > best_gain:
			best_gain = int(result["gain"])
			best_dir = String(dir)
	if best_gain < 0:
		expect(first.is_empty(), "%s: no allowed move changes the board, so no suggestion" % label)
		return
	expect(not first.is_empty(), "%s: a changing move exists, so a suggestion is returned" % label)
	if first.is_empty():
		return
	var dir: String = String(first["dir"])
	expect(bool(Rules.preview(state["cells"], dir)["changed"]), "%s: suggested %s changes the board" % [label, dir])
	expect(int(first["gain"]) == best_gain, "%s: suggested gain %d is the best allowed gain %d" % [label, int(first["gain"]), best_gain])
	expect(dir == best_dir, "%s: ties keep DIRS order (suggested %s, expected %s)" % [label, dir, best_dir])
	expect(not (blocked and (dir == "left" or dir == "right")), "%s: a rotation is never suggested when blocked" % label)


func _check_scene() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "main scene loads for suggest")
	if packed == null:
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	var button: Button = _find_button(app, "Suggest a move")
	expect(button != null, "a Suggest a move button exists")
	if button == null:
		app.queue_free()
		await process_frame
		return
	expect(button.custom_minimum_size.y >= 52.0, "the Suggest button is at least 52 px tall")
	var state_before: String = JSON.stringify(app.state)
	var undo_before: int = app.undo_stack.size()
	button.pressed.emit()
	expect(JSON.stringify(app.state) == state_before, "Suggest leaves the game state unchanged")
	expect(app.undo_stack.size() == undo_before, "Suggest pushes nothing onto undo")
	expect(not FileAccess.file_exists(Progress.FILE_PATH), "Suggest writes no save")
	var text: String = app.status_label.text
	expect(text.begins_with("Suggestion") or text.begins_with("No move"), "Suggest names a move in the status line (got: %s)" % text)
	# Over: the press does nothing, so the status line keeps its marker.
	var locked: Array = []
	for ring in 3:
		for sector in 8:
			locked.append(1 if ring == 0 and sector % 2 == 0 else (2 if ring == 0 else (3 if ring == 1 else 4)))
	app.state = Rules.state_from_cells(locked, 9)
	expect(bool(app.state["over"]), "the locked test board is game over")
	app.status_label.text = "marker"
	button.pressed.emit()
	expect(app.status_label.text == "marker", "Suggest does nothing when the orbit is locked")
	app.queue_free()
	await process_frame


func _find_button(node: Node, access: String) -> Button:
	if node is Button and String(node.accessibility_name) == access:
		return node
	for child in node.get_children():
		var found: Button = _find_button(child, access)
		if found != null:
			return found
	return null
