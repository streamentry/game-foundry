extends SceneTree
## The pyramid, the number keys and the tools fit the first screen at phone, small-phone and tablet
## shapes; after a win one button takes the keys' place and always leads somewhere.
const Factory = preload("res://scripts/level_factory.gd")

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _solve(app: Node) -> void:
	var solution: Array = Factory.FIXTURES[int(app.state["level"])]["solution"]
	for i in range(4):
		app._set_entry(i, int(solution[i]))


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))


func _run() -> void:
	_clean()
	for size in [Vector2i(414, 896), Vector2i(504, 896), Vector2i(672, 896), Vector2i(414, 736)]:
		root.size = size
		root.content_scale_size = size
		var app = load("res://scenes/main.tscn").instantiate()
		root.add_child(app)
		app.set_reduced_motion(true)
		for i in 6:
			await process_frame
		expect(app.hint_button.get_global_rect().end.y <= size.y, "%s: keys and tools fit the first screen (%d)" % [str(size), int(app.hint_button.get_global_rect().end.y)])
		var foot: Rect2 = app.upper_cells[0].get_global_rect()
		var next_row: Rect2 = app.upper_cells[4].get_global_rect()
		expect(absf(next_row.end.y - foot.position.y) < 2.0, "%s: rows of stones rest on each other" % str(size))
		expect(foot.position.x >= 0.0 and app.upper_cells[3].get_global_rect().end.x <= size.x, "%s: the bottom row is inside the screen" % str(size))
		app._hint()
		await process_frame
		expect(app.cells[app.selected].has_focus(), "the hinted stone is the chosen stone")
		expect(app.hint_button.get_global_rect().end.y <= size.y, "%s: the tools stay on the first screen after a Hint" % str(size))
		_solve(app)
		for i in 4:
			await process_frame
		expect(app.onward_button.visible and not app.keypad.visible, "%s: a win swaps the keys for the way on" % str(size))
		expect(app.onward_button.get_global_rect().end.y <= size.y, "%s: the way on is on the first screen" % str(size))
		expect(app.upper_cells[9].get_node("face").texture == app.STONES["gold"], "a solved pyramid turns gold")
		app._undo()
		expect(app.keypad.visible and not app.onward_button.visible, "Undo brings the keys back")
		expect(app.upper_cells[9].get_node("face").texture != app.STONES["gold"], "Undo takes the gold away")
		app.Display.set_large_text(true)
		app._redraw_board()
		for i in 6:
			await process_frame
		expect(app.keypad.get_global_rect().end.y <= size.y, "%s: Larger text keeps the number keys on the first screen (%d)" % [str(size), int(app.keypad.get_global_rect().end.y)])
		app.Display.set_large_text(false)
		app._redraw_board()
		if size == Vector2i(414, 896):
			app.Progress.set_level(app.state, Factory.COUNT - 1)
			app._load_level()
			_solve(app)
			expect(app.onward_button.text == "Today's board", "the last puzzle leads to today's board (%s)" % app.onward_button.text)
			app._onward()
			expect(app._in_daily(), "today's board opens")
			_solve(app)
			expect(app.onward_button.text == "Back to my boards", "today's board leads back")
			app._onward()
			expect(not app._in_daily(), "back on the journey")
			app.Progress.set_level(app.state, 0)
			app._load_level()
			_solve(app)
			app.onward_button.grab_focus()
			app._onward()
			expect(int(app.state["level"]) == 1 and app.cells[app.selected].has_focus(), "after Next, focus is on the chosen stone")
		app.queue_free()
		await process_frame
		_clean()
	print("first screen checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
