extends SceneTree
## Scene checks: the first screen shows the board and controls, drops respect stillness,
## buttons change state, text scale rescales fonts, progress unlocks and hints work, and
## touch or mouse drags on the board steer the boat without scrolling the page.

const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/river_rules.gd")
const Stretches = preload("res://scripts/stretches.gd")
const Copy = preload("res://scripts/copy.gd")
const FRAME: float = 1.0 / 60.0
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
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.OLD_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Ticks the scene without input until the boat may let go, or gives up after a bound.
func _wait_until_calm(app) -> bool:
	for i in range(1500):
		if Rules.can_let_go(app.state):
			return true
		app._tick(FRAME)
	return Rules.can_let_go(app.state)


## Run values the rules step would change: progress, Fluster, time and every boat's lane.
func _snapshot(app) -> Dictionary:
	var lanes: Array = []
	for boat in Rules.boats(app.state):
		lanes.append(Rules.ai_x(app.state, boat))
	return {"dist": app.state["dist"], "fluster": app.state["fluster"], "elapsed": app.state["elapsed"], "lanes": lanes}


## Plays one fixed input pattern on stretch 1 with the given motion setting and returns the outcome.
func _seeded_outcome(app, motion_on: bool) -> Dictionary:
	app.river.set_reduce_motion(not motion_on)
	app.profile["reduce_motion"] = not motion_on
	app.state = {}
	app.profile["run"] = null
	app.open_stretch(0)
	for i in range(1800):
		app.button_steer = 1 if (i / 45) % 2 == 0 else -1
		app._tick(FRAME)
		if Rules.is_over(app.state):
			break
	app.button_steer = 0
	return {"dist": app.state["dist"], "fluster": app.state["fluster"], "hits": app.state["hits"], "status": app.state["status"]}


func _scrolls(node: Node, out: Array) -> void:
	if node is ScrollContainer:
		out.append(node)
	for child in node.get_children():
		_scrolls(child, out)


func _run() -> void:
	_cleanup()
	var vp := SubViewport.new()
	vp.size = Vector2i(414, 896)
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	for i in 4:
		await process_frame

	# First screen: the board, the controls and the first-run How to play overlay.
	expect(app.river.is_in_group("board"), "the river board is in group 'board'")
	expect(app.river.accessibility_name != "", "the river board has an accessibility name")
	var primary: int = 0
	for node in get_nodes_in_group("primary"):
		if app.is_ancestor_of(node):
			primary += 1
	expect(primary >= 8, "the primary controls (steer, pieces, pause, restart) are in group 'primary' (have %d)" % primary)
	expect(app.howto_overlay.visible, "a first run shows How to play over the game")
	expect(app.dismiss_button.text == "Start" and app.dismiss_button.is_in_group("primary"), "the dismiss button reads Start and is in group 'primary'")
	expect(app.dismiss_button.get_global_rect().end.y <= 896.0 and app.dismiss_button.size.y >= 48.0, "the dismiss button is fully on screen and at least 48 px tall")
	expect(app.shed_buttons.size() == Rules.ITEMS.size(), "one piece button per cargo item")
	expect(app.in_game, "the first screen is the game, with the board under the overlay")
	expect(app.state["status"] == "running" and (app.state["cargo"] as Array).size() == 5, "the run starts with all five pieces aboard")

	# No rules step before the first Start: with How to play open, time leaves the run unchanged.
	expect(float(app.state["dist"]) == 0.0 and float(app.state["fluster"]) == 0.0, "the run is at its start while How to play is open")
	var overlay_before: Dictionary = _snapshot(app)
	for i in range(120):
		app._tick(FRAME)
	expect(_snapshot(app) == overlay_before, "with How to play open, time leaves progress, fluster and boat positions unchanged")

	# The Menu and its restart confirm hold the run still too.
	app._show("menu")
	app._ask_restart()
	var menu_before: Dictionary = _snapshot(app)
	for i in range(120):
		app._tick(FRAME)
	expect(_snapshot(app) == menu_before, "with the Menu and its restart confirm open, time leaves the run unchanged")
	app._cancel_restart()
	app._show("game")

	# The overlay's Start button sits in the header, then the overlay closes and is saved.
	app.dismiss_button.pressed.emit()
	expect(not app.howto_overlay.visible, "Start closes How to play")
	expect(app.controls.visible and app.pause_button.visible, "the game controls come back when How to play closes")
	expect(Progress.load_saved()["onboarded"], "finishing How to play is saved")
	var dist_at_start: float = float(app.state["dist"])
	app._tick(0.5)
	expect(float(app.state["dist"]) > dist_at_start, "after Start, progress advances")

	# Stillness: pieces are refused at the start, and the stillness bar fills while left alone.
	expect(app.shed_buttons["title"].disabled, "a piece button is disabled at the start while the boat is still steering")
	expect(app.letting_go_label.text.begins_with("Steering."), "the start line explains the drift wait")
	app.shed_buttons["title"].pressed.emit()
	expect((app.state["cargo"] as Array).has("title"), "pressing a refused piece changes nothing")
	var still_before: float = app.stillness_bar.value
	for i in range(30):
		app._tick(FRAME)
	expect(app.stillness_bar.value > still_before, "the stillness bar fills while the controls are left alone")
	expect(_wait_until_calm(app), "the boat becomes calm when nothing is held")
	expect(not app.shed_buttons["title"].disabled, "a piece button is enabled when calm")
	app.shed_buttons["title"].pressed.emit()
	expect(not (app.state["cargo"] as Array).has("title"), "pressing a ready piece lets it go")
	expect(not app.shed_buttons["title"].visible and app.chips["title"].visible, "a dropped piece becomes a left-behind chip")
	expect(app.chip_labels["title"].text == "Title — left behind", "the chip says the piece was left behind")
	expect(app.shed_buttons["trophy"].visible and not app.chips["trophy"].visible, "remaining pieces stay normal buttons")
	expect(app.letting_go_label.text.begins_with("Wait"), "the cooldown line says wait after a drop")
	expect(app.cooldown_bar.value < 100.0, "the cooldown bar shows the wait")

	# Holding a steer button moves the boat.
	var x_before: float = float(app.state["x"])
	app.left_button.button_down.emit()
	app._tick(0.2)
	app.left_button.button_up.emit()
	expect(float(app.state["x"]) < x_before, "holding Left moves the boat left")

	# Pause stops the run.
	app.pause_button.pressed.emit()
	var frozen: float = float(app.state["elapsed"])
	app._tick(0.5)
	expect(float(app.state["elapsed"]) == frozen, "pause stops the run")
	app.pause_button.pressed.emit()

	# Text scale rescales labels and buttons; 1.0 restores the base size.
	app.apply_text_scale(1.5)
	expect(app.shed_buttons["title"].get_theme_font_size("font_size") == 33, "1.5 text scale makes piece labels 33 px")
	expect(app.status_label.get_theme_font_size("font_size") == 27, "1.5 text scale makes small labels 27 px")
	app.apply_text_scale(1.0)
	expect(app.shed_buttons["title"].get_theme_font_size("font_size") == 22, "1.0 text scale restores piece labels to 22 px")

	# Touch and mouse drags on the board steer the boat, and never scroll the page.
	var scrolls: Array = []
	_scrolls(app, scrolls)
	var before_offsets: Array = []
	for s in scrolls:
		before_offsets.append(s.scroll_vertical)
	var centre: Vector2 = app.river.get_global_rect().get_center()
	var target_x: float = float(app.state["x"])
	var press := InputEventScreenTouch.new()
	press.index = 0
	press.pressed = true
	press.position = centre
	vp.push_input(press)
	for step in range(12):
		var drag := InputEventScreenDrag.new()
		drag.index = 0
		drag.position = centre + Vector2(float(step) * 14.0, float(step) * 6.0)
		drag.relative = Vector2(14.0, 6.0)
		vp.push_input(drag)
		await process_frame
	app._tick(0.3)
	var release := InputEventScreenTouch.new()
	release.index = 0
	release.pressed = false
	release.position = centre + Vector2(160.0, 60.0)
	vp.push_input(release)
	await process_frame
	await process_frame
	expect(app.river.dragging == false, "the drag ends on release")
	expect(float(app.state["x"]) != target_x, "a touch drag on the board steers the boat")
	var moved: bool = false
	for i in range(scrolls.size()):
		if scrolls[i].scroll_vertical != before_offsets[i]:
			moved = true
	expect(not moved, "a touch drag on the board never scrolls the page")

	var mouse_press := InputEventMouseButton.new()
	mouse_press.button_index = MOUSE_BUTTON_LEFT
	mouse_press.pressed = true
	mouse_press.position = centre
	vp.push_input(mouse_press)
	var mouse_drag := InputEventMouseMotion.new()
	mouse_drag.position = centre + Vector2(40.0, 0.0)
	mouse_drag.relative = Vector2(40.0, 0.0)
	mouse_drag.button_mask = MOUSE_BUTTON_MASK_LEFT
	vp.push_input(mouse_drag)
	await process_frame
	var mouse_release := InputEventMouseButton.new()
	mouse_release.button_index = MOUSE_BUTTON_LEFT
	mouse_release.pressed = false
	mouse_release.position = centre + Vector2(40.0, 0.0)
	vp.push_input(mouse_release)
	await process_frame
	var moved_again: bool = false
	for i in range(scrolls.size()):
		if scrolls[i].scroll_vertical != before_offsets[i]:
			moved_again = true
	expect(not moved_again, "a mouse drag on the board never scrolls the page")

	# Restart and pace: pace is saved and a fresh run starts on the same stretch.
	var runs_before: int = int(app.profile["runs"])
	app.confirm_restart()
	expect(int(app.profile["runs"]) == runs_before + 1, "restart begins a new run")
	app.open_stretch(0)
	app.pace_button.pressed.emit()
	expect(app.profile["pace"] == "slow" and app.pace_button.text == "Pace: Slow", "the pace button switches to Slow and shows it")
	expect(app.profile["run"] == null, "a pace change drops the saved run so the stretch restarts on the new pace")
	app.pace_button.pressed.emit()
	app.text_button.pressed.emit()
	expect(int(app.profile["text_percent"]) == 125, "the text size button cycles to 125%")
	app.text_button.pressed.emit()
	app.text_button.pressed.emit()
	expect(int(app.profile["text_percent"]) == 100, "the text size button cycles back to 100%")
	app.motion_button.pressed.emit()
	expect(bool(app.profile["reduce_motion"]) and app.river.reduce_motion, "reduce motion turns on and reaches the board")

	# Reduce motion only removes decoration: the same seeded inputs give the same outcome either way.
	var with_motion: Dictionary = _seeded_outcome(app, true)
	var without_motion: Dictionary = _seeded_outcome(app, false)
	expect(with_motion == without_motion, "a seeded run ends identically with reduce motion on and off")
	app.motion_button.pressed.emit()
	expect(not app.river.reduce_motion, "turning reduce motion off reaches the board")

	# Stretch choice: only stretch 1 is open; the rest are locked until cleared.
	app._refresh_select()
	expect(not app.stretch_buttons[0].disabled, "stretch 1 is open at the start")
	expect(app.stretch_buttons[1].disabled, "stretch 2 is locked until stretch 1 is cleared")

	# Winning a stretch clears it and opens the next.
	app.open_stretch(0)
	app.state["dist"] = Rules.length(app.state) - 0.05
	app._tick(FRAME)
	expect(Rules.is_won(app.state), "reaching the river mouth wins the stretch")
	expect((app.profile["cleared"] as Array).has(0), "a win clears the stretch")
	expect(int(app.profile["unlocked"]) == 2, "a win opens the next stretch")
	expect(app.pause_button.text == "Next stretch", "a won stretch offers Next stretch in the header")

	# Mouth scene: a won run marks one lantern per piece let go, inside the view; other runs mark none.
	var RiverView = preload("res://scripts/river_view.gd")
	var view = RiverView.new()
	view.size = Vector2(360, 480)
	root.add_child(view)
	var fresh: Dictionary = Rules.new_run(0, "normal")
	view.show_state(fresh)
	expect(view.win_marks().size() == 0, "a running run has no mouth lanterns")
	var won: Dictionary = Rules.new_run(0, "normal")
	won["cargo"] = (Rules.ITEMS as Array).slice(3)
	won["shed"] = (Rules.ITEMS as Array).slice(0, 3)
	won["status"] = "won"
	view.show_state(won)
	var marks: Array = view.win_marks()
	expect(marks.size() == 3, "a won run with three pieces let go has three lanterns (have %d)" % marks.size())
	var inside: bool = true
	for mark in marks:
		inside = inside and Rect2(Vector2.ZERO, view.size).has_point(mark)
	expect(inside, "every mouth lantern lies inside the river view")
	var won_none: Dictionary = Rules.new_run(0, "normal")
	won_none["status"] = "won"
	view.show_state(won_none)
	expect(view.win_marks().size() == 0, "a won run with nothing let go has no lanterns")
	var lost: Dictionary = won.duplicate(true)
	lost["status"] = "lost"
	view.show_state(lost)
	expect(view.win_marks().size() == 0, "a lost run has no mouth lanterns")
	view.show_state(won)
	view.queue_redraw()
	await process_frame
	expect(true, "drawing the mouth scene does not crash")
	view.queue_free()
	await process_frame

	# Losing the same stretch twice shows the first hint; none before that.
	app.open_stretch(3)
	app.state["status"] = "lost"
	app._record_end()
	app.open_stretch(3)
	app._refresh()
	expect(not app.hint_label.visible, "no hint after one loss")
	app.open_stretch(3)
	app.state["status"] = "lost"
	app._record_end()
	app.open_stretch(3)
	app._refresh()
	expect(Copy.hint_for(2) == Copy.HINT_QUESTION, "the first hint after two losses is a question")
	expect(app.hint_label.visible and app.hint_label.text == Copy.HINT_QUESTION, "the hint shows after the second loss of the same stretch")

	# Calmest peak: a win stores the rounded peak, a higher later win keeps the lower value.
	app.profile["best_peak"] = {}
	app.open_stretch(5)
	app.state["status"] = "won"
	app.state["peak"] = 17.6
	app.recorded = false
	app._record_end()
	expect(app.profile["best_peak"] == {"5": 18}, "a first win stores the rounded peak Fluster")
	app.open_stretch(5)
	app.state["status"] = "won"
	app.state["peak"] = 30.0
	app.recorded = false
	app._record_end()
	expect(app.profile["best_peak"] == {"5": 18}, "a higher later win keeps the lower calmest peak")
	expect(app.last_best_before == 18, "a higher later win remembers the calmest peak before it")
	app._refresh_select()
	expect(app.stretch_buttons[5].text.ends_with("cleared · calmest peak 18"), "the stretch list shows the calmest peak of a cleared stretch")
	app.open_stretch(5)
	app.state["status"] = "won"
	app.state["peak"] = 12.0
	app.recorded = false
	app._record_end()
	expect(app.profile["best_peak"] == {"5": 12}, "a calmer later win lowers the calmest peak")
	app._refresh()
	expect(app.status_label.text.ends_with("Peak Fluster 12. Calmest yet (was 18)."), "a calmer win says so on the status line")
	app.open_stretch(5)
	app.state["status"] = "won"
	app.state["peak"] = 40.0
	app.recorded = false
	app._record_end()
	app._refresh()
	expect(app.status_label.text.ends_with("Peak Fluster 40."), "a win that is not calmer does not claim the calmest yet")
	app.profile["best_peak"] = {}

	# Reach end: the first win of stretch 12 names its reach under the status line.
	app.open_stretch(11)
	app.state["status"] = "won"
	app.state["peak"] = 25.0
	app.recorded = false
	app._record_end()
	expect(app.milestone_line.contains("Reed Shallows"), "the first win of a reach end sets the reach line")
	app._refresh()
	expect(app.status_label.text.contains(app.milestone_line), "the reach line shows under the win on the status line")
	app.open_stretch(11)
	expect(app.milestone_line == "", "starting a stretch clears the milestone line")
	app.profile["best_peak"] = {}

	app.queue_free()
	await process_frame
	await process_frame
	_cleanup()
	print("Empty Boat scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
