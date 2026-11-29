extends SceneTree
## Scene checks at a 320 x 568 phone size: a press and drag on the board never
## scrolls the page but does hold the kite and raise the lift; the hold button
## and Space work; hints, course select, settings and resume behave.

const Rules = preload("res://scripts/breath_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Hints = preload("res://scripts/hints.gd")
const Courses = preload("res://scripts/courses.gd")
const Policies = preload("res://tests/flight_policies.gd")
const Copy = preload("res://scripts/copy.gd")
const VIEW_SIZE: Vector2i = Vector2i(320, 568)
const DT: float = 1.0 / 60.0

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


func _find_scroll(node: Node) -> ScrollContainer:
	if node is ScrollContainer:
		return node
	for child in node.get_children():
		var found: ScrollContainer = _find_scroll(child)
		if found != null:
			return found
	return null


func _touch(vp: SubViewport, pressed: bool, at: Vector2) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = pressed
	event.position = at
	vp.push_input(event)


func _drag(vp: SubViewport, at: Vector2, relative: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = at
	event.relative = relative
	vp.push_input(event)


func _click(vp: SubViewport, at: Vector2, pressed: bool) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = pressed
	event.position = at
	event.global_position = at
	vp.push_input(event)


func _frames(count: int) -> void:
	for i in range(count):
		await process_frame


## Runs a seeded steady flight with the given motion setting and returns its end state.
func _outcome(app: Node, still: bool) -> Array:
	app._on_motion_chosen(still)
	app.flight = Rules.new_flight(Rules.new_course(0), "normal", 7)
	app.running = true
	for i in range(400):
		app.pointer_holding = Policies.steady(float(i) * DT, 1.0, 3.0)
		app._process(DT)
	app.pointer_holding = false
	return [app.flight["status"], app.flight["gates_passed"], snappedf(float(app.flight["y"]), 0.000001)]


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	var vp := SubViewport.new()
	vp.size = VIEW_SIZE
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app: Node = packed.instantiate()
	vp.add_child(app)
	await _frames(4)
	expect(app.intro_overlay.visible, "a first run shows How to play as an overlay")
	var dismiss: Array = app.intro_overlay.find_children("*", "Button", true, false)
	expect(dismiss.size() == 1 and dismiss[0].is_in_group("primary"), "the overlay has one primary dismiss button")
	var card: Rect2 = app.intro_inset.get_child(0).get_global_rect()
	expect(card.size.x <= VIEW_SIZE.x * 0.9 + 1.0 and card.size.y <= VIEW_SIZE.y * 0.9 + 1.0, "the overlay card is at most 90 percent of the screen")
	expect(absf(card.get_center().x - VIEW_SIZE.x * 0.5) < 2.0 and absf(card.get_center().y - VIEW_SIZE.y * 0.5) < 2.0, "the overlay card is centred")
	expect(dismiss[0].get_global_rect().end.y <= VIEW_SIZE.y and dismiss[0].get_global_rect().size.y >= 48.0, "the dismiss button is on screen and at least 48 px tall")
	app._on_intro_done()
	await _frames(2)
	expect(not app.intro_overlay.visible and not app.menu_open, "the overlay closes and the play screen is shown")
	expect(bool(Progress.load_saved()["intro_seen"]), "the first-run flag is saved")
	expect(app.hold_button.visible and app.menu_button.visible, "play controls return when the overlay closes")
	expect(app.hold_button.get_global_rect().end.y <= VIEW_SIZE.y, "after the overlay the hold button sits on the first screen")

	app.apply_text_scale(1.5)
	await _frames(3)
	var scroll: ScrollContainer = app.page
	expect(scroll != null and scroll.horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED, "the page scrolls vertically only")
	expect(app.board.is_in_group("board") and app.board.accessibility_name != "", "the board is in group board with an accessible name")
	expect(app.hold_button.is_in_group("primary") and app.get_tree().get_nodes_in_group("primary").size() == 2, "the play controls are in group primary (hold, and the dismiss button)")
	expect(app.hold_button.custom_minimum_size.y >= 120.0, "the hold button is the large dominant control (at least 120 px)")
	expect(app.get_tree().get_nodes_in_group("primary").size() == 2, "no Restart button sits next to the hold area")

	scroll.scroll_vertical = 60
	await _frames(3)
	var before: int = scroll.scroll_vertical
	expect(before > 0, "the page is tall enough to scroll at this size (offset %d)" % before)

	var center: Vector2 = app.board.get_global_rect().get_center()
	before = scroll.scroll_vertical
	_touch(vp, true, center)
	await _frames(2)
	expect(app.pointer_holding and app.running, "a press on the board starts the flight and holds the kite")
	var lift_before: float = Rules.lift_share(app.flight)
	for i in range(12):
		_drag(vp, center + Vector2(0.0, -float(i) * 9.0), Vector2(0.0, -9.0))
		await process_frame
	for i in range(30):
		app._process(DT)
	expect(scroll.scroll_vertical == before, "a hold and drag on the board does not scroll the page (%d -> %d)" % [before, scroll.scroll_vertical])
	expect(Rules.lift_share(app.flight) > lift_before, "holding raises the kite (lift %.3f -> %.3f)" % [lift_before, Rules.lift_share(app.flight)])
	expect(app.board.accessibility_name.find("holding") >= 0, "the board announces that it is holding")
	_touch(vp, false, center)
	await _frames(4)
	expect(not app.pointer_holding, "lifting the finger ends the hold")
	expect(scroll.scroll_vertical == before, "the page is still where it was after the gesture")

	scroll.scroll_vertical = 0
	await _frames(3)
	var page_point: Vector2 = app.info_label.get_global_rect().get_center()
	var page_before: int = scroll.scroll_vertical
	for i in range(4):
		var wheel := InputEventMouseButton.new()
		wheel.button_index = MOUSE_BUTTON_WHEEL_DOWN
		wheel.pressed = true
		wheel.position = page_point
		wheel.global_position = page_point
		vp.push_input(wheel)
		await process_frame
		wheel.pressed = false
		vp.push_input(wheel)
		await process_frame
	await _frames(3)
	expect(scroll.scroll_vertical > page_before, "control: the page scrolls on the wheel off the board, so the scroll is live (%d -> %d)" % [page_before, scroll.scroll_vertical])
	scroll.scroll_vertical = 0
	await _frames(2)
	scroll.ensure_control_visible(app.hold_button)
	await _frames(30)
	var hold_at: Vector2 = app.hold_button.get_global_rect().get_center()
	var motion := InputEventMouseMotion.new()
	motion.position = hold_at
	motion.global_position = hold_at
	vp.push_input(motion)
	await _frames(2)
	_click(vp, hold_at, true)
	await _frames(2)
	expect(app.pointer_holding, "the hold button registers a press")
	_click(vp, hold_at, false)
	await _frames(2)
	expect(not app.pointer_holding, "the hold button releases")

	var space := InputEventKey.new()
	space.keycode = KEY_SPACE
	space.physical_keycode = KEY_SPACE
	space.pressed = true
	vp.push_input(space)
	await _frames(2)
	expect(app.key_holding, "Space holds")
	space.pressed = false
	vp.push_input(space)
	await _frames(2)
	expect(not app.key_holding, "Space releases")

	app._show_view("courses")
	await _frames(2)
	expect(app.menu_open, "Menu opens the course list")
	var grid: GridContainer = app.course_select.grid
	expect(grid.get_child_count() == Courses.COUNT, "course select lists all %d courses" % Courses.COUNT)
	var open: int = 0
	var locked: int = 0
	for child in grid.get_children():
		if child.disabled:
			locked += 1
		else:
			open += 1
	expect(open == 1 and locked == Courses.COUNT - 1, "only course one is open at the start (%d open)" % open)
	app._show_view("play")
	expect(not app.menu_open, "Back to flying closes the menu")
	await _frames(2)

	app._on_pace_chosen("slow")
	expect(app.progress["pace"] == "slow" and app.flight["pace"] == "slow", "pace changes apply to the next flight")
	app._on_pace_chosen("normal")
	app._on_text_scale_chosen(150)
	expect(Progress.load_saved()["text_scale"] == 150, "text size is saved")
	var label_size: int = app.get_theme().get_font_size("font_size", "Label")
	expect(label_size == 33, "150 percent text makes body text 33 px (have %d)" % label_size)
	app._on_text_scale_chosen(100)
	app._on_motion_chosen(true)
	expect(Progress.load_saved()["reduce_motion"] == true, "reduce motion is saved")
	app._on_motion_chosen(false)

	app._new_flight(true)
	app.flight["status"] = "crashed"
	app.flight["reason"] = "Touched the ground."
	app._on_flight_ended()
	expect(int(app.progress["fails"][0]) == 1, "a lost run is counted against its course")
	app.progress["fails"][0] = 1
	app._refresh()
	expect(app.status_label.text.find("Hint") < 0, "no hint after one loss")
	app.progress["fails"][0] = Hints.FIRST_HINT_FAILS
	app._refresh()
	expect(app.status_label.text.find(Copy.HINT_QUESTION) >= 0, "the first hint is the question after two losses")
	app.progress["fails"][0] = Hints.PLAIN_HINT_FAILS
	app._refresh()
	expect(app.status_label.text.find(Copy.HINT_PLAIN) >= 0, "the plainer hint follows four losses")
	app.progress["fails"][0] = 0

	app._new_flight(true)
	for i in range(30):
		app._process(DT)
	expect(float(app.flight["t"]) > 0.0, "flying advances the flight")
	app._save_run()
	var saved_t: float = float(app.flight["t"])
	app.queue_free()
	await _frames(2)
	var again: Node = packed.instantiate()
	vp.add_child(again)
	await _frames(3)
	expect(not again.menu_open and not again.intro_overlay.visible, "a returning player goes straight to play")
	expect(not again.running and absf(float(again.flight["t"]) - saved_t) < 0.0001, "a run in progress resumes paused, where it was")
	again.queue_free()
	await _frames(2)

	var check: Node = packed.instantiate()
	vp.add_child(check)
	await _frames(3)
	check.apply_text_scale(1.0)
	check._on_motion_chosen(false)
	await _frames(2)
	var normal: Array = _outcome(check, false)
	var still: Array = _outcome(check, true)
	expect(check.board.motion == false, "with Reduce motion on the board draws no decorative motion")
	expect(normal == still, "a seeded flight ends the same with Reduce motion on and off (%s vs %s)" % [normal, still])
	check._on_motion_chosen(false)
	await _frames(2)
	expect(check.board.motion == true, "with Reduce motion off the board draws its decorative motion")

	check.capture_play_state()
	await _frames(2)
	expect(not check.intro_overlay.visible and not check.menu_open and not check.running, "the play-state capture closes overlays and pauses the flight")
	expect(absf(float(check.flight["t"]) - 3.0) < 0.05 and Rules.passed_gates(check.flight) >= 0, "the play-state capture flies about three seconds")
	expect(check.board.accessibility_name.find("Kite board") == 0, "the captured board carries its state")

	check.queue_free()
	await _frames(2)
	vp.queue_free()
	await _frames(2)
	_cleanup()
	print("Pneuma scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
