extends SceneTree
## Scene checks for The Gateless Gate: controls exist and are large enough, the
## first-run overlay, presses through the scene, hints after failures, the stillness
## ring, text scale, reduced motion, onboarding copy, and touch gestures that must
## not scroll the page.

const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")
const Rules = preload("res://scripts/rules.gd")
const Palette = preload("res://scripts/palette.gd")

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _initialize() -> void:
	call_deferred("_run")


func _cell_point(app: Node, cell: Vector2i) -> Vector2:
	var board: Control = app.board
	var rect: Rect2 = board.get_global_rect()
	var side: float = minf(rect.size.x, rect.size.y)
	var origin: Vector2 = rect.position + Vector2((rect.size.x - side) * 0.5, (rect.size.y - side) * 0.5)
	var unit: float = side / 5.0
	return origin + (Vector2(cell) + Vector2(0.5, 0.5)) * unit


func _run() -> void:
	_cleanup()
	root.size = Vector2i(414, 896)
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "the main scene loads")
	if packed == null:
		quit(1)
		return
	var app: Node = packed.instantiate()
	root.add_child(app)
	for _frame in range(3):
		await process_frame

	expect(app.intro.visible, "a new player sees how to play first")
	expect(app.intro_text.get_global_rect().size.x > 200.0 and app.intro_text.get_global_rect().size.y > 100.0,
		"the how to play text has real width and height (not squeezed to nothing)")
	expect(app.state["room"] == 0, "the first room is the gate")
	expect(app.board.is_in_group("board"), "the board is in group 'board'")
	expect(not app.board.accessibility_name.is_empty(), "the board has an accessible name")
	var primary: int = 0
	for key in ["up", "down", "left", "right", "sit", "put_down", "wait"]:
		var button: Button = app.buttons[key]
		expect(button.is_in_group("primary"), "%s is a primary control" % key)
		expect(button.custom_minimum_size.y >= 48.0, "%s is at least 48 px tall" % key)
		expect(not button.accessibility_name.is_empty(), "%s has an accessible name" % key)
		primary += 1
	expect(primary == 7, "seven primary play controls")
	expect(app.buttons["start"].is_in_group("primary"), "the first-run dismiss button is primary")

	app.buttons["start"].pressed.emit()
	expect(not app.intro.visible and bool(app.progress["intro_seen"]), "dismissing how to play remembers it")
	expect(app.buttons["menu"].text == "Menu", "the menu button reads Menu in sentence case")
	expect(app.buttons["menu"].autowrap_mode == TextServer.AUTOWRAP_OFF, "the menu button never breaks a word")
	for _f in range(3):
		await process_frame
	var up_centre: float = app.buttons["up"].get_global_rect().get_center().x
	var down_centre: float = app.buttons["down"].get_global_rect().get_center().x
	var left: Rect2 = app.buttons["left"].get_global_rect()
	var right: Rect2 = app.buttons["right"].get_global_rect()
	expect(absf(up_centre - down_centre) < 1.0 and left.position.y > app.buttons["up"].get_global_rect().position.y,
		"the arrows form a cross: up and down share a centre line, left and right sit between them")
	expect(absf(left.get_center().y - right.get_center().y) < 1.0 and left.position.x < right.position.x,
		"left and right share a row")
	expect(app.buttons["up"].expand_icon and app.buttons["up"].text == "", "arrows are icon buttons with names")

	app.buttons["down"].pressed.emit()
	expect(app.state["pos"] == Vector2i(2, 4), "the down button walks the figure away")
	expect(bool(app.state["gate_open"]), "walking away opens the gate in the scene")
	app.buttons["up"].pressed.emit()
	app.buttons["up"].pressed.emit()
	expect(app.state["pos"] == Vector2i(2, 2) and bool(app.state["solved"]), "walk away, return, pass")
	expect(not app.buttons["next"].disabled, "next room opens once this room is passed")
	app.buttons["next"].pressed.emit()
	expect(app.state["room"] == 1, "next room loads the way in")
	app.buttons["menu"].pressed.emit()
	app.buttons["restart"].pressed.emit()
	expect(app.state["room"] == 1 and app.restart_armed, "restart in the menu asks once before clearing the room")
	app.buttons["restart"].pressed.emit()
	expect(app.state["room"] == 1 and not app.menu.visible and app.state["pos"] == Vector2i(2, 2) and int(app.state["failures"]) == 0,
		"a second press confirms and restarts the room")
	expect(app.buttons["next"].disabled, "a new room starts unsolved")

	app.buttons["up"].pressed.emit()
	app.buttons["up"].pressed.emit()
	app.buttons["up"].pressed.emit()
	app.buttons["up"].pressed.emit()
	app.buttons["up"].pressed.emit()
	expect(not app.buttons["hint"].disabled, "a hint is offered after repeated failed presses")
	expect(app.message != "" and app.status_label.text.find(app.message) != -1, "a refused press explains itself")
	app.buttons["hint"].pressed.emit()
	expect(int(app.state["hints"]) == 1 and app.hint_label.text != "", "pressing HINT shows the first nudge")

	app.progress["unlocked"] = 23
	app._go_room(2)
	expect(app.ring.visible and app.state["room"] == 2, "the stillness room shows the progress ring")
	var before: float = Rules.still_fraction(app.state)
	app._process(1.0)
	app._process(1.0)
	expect(Rules.still_fraction(app.state) > before, "the ring fills while the room is idle")
	expect(app.ring.fraction > 0.0, "the drawn ring shows the fill")
	app.buttons["right"].pressed.emit()
	expect(Rules.still_fraction(app.state) == 0.0 and app.ring.fraction == 0.0,
		"an accepted press empties the ring")

	app._go_room(0)
	app.buttons["pace"].pressed.emit()
	expect(bool(app.progress["settings"]["gentle"]) and bool(app.state["gentle"]), "pace toggles to gentle")
	app._on_pace()
	expect(not bool(app.progress["settings"]["gentle"]), "pace toggles back to standard")

	app.apply_text_scale(1.5)
	var theme: Theme = app.theme
	expect(theme.get_font_size("font_size", "Label") == 33, "150 percent text sets labels to 33 px")
	expect(theme.get_font_size("font_size", "Button") == 33, "150 percent text sets buttons to 33 px")
	app.apply_text_scale(1.0)
	expect(theme.get_font_size("font_size", "Label") == 22 and theme.get_font_size("font_size", "Button") == 22,
		"100 percent text sets body text to 22 px")
	expect(theme.get_font_size("font_size", "TitleLabel") == 24, "the title is 24 px at 100 percent")

	app._on_motion()
	expect(not app.board.motion and bool(app.progress["settings"]["reduce_motion"]),
		"reduce motion turns the board's motion off")
	app._on_motion()
	expect(app.board.motion, "reduce motion off restores the board's motion")

	_check_copy()
	await _check_touch(app)

	app.queue_free()
	await process_frame
	_cleanup()
	print("Gateless Gate scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _check_copy() -> void:
	var text: String = Copy.HOW_TO_PLAY.to_lower()
	var clean: bool = true
	for word in Copy.HIDDEN_RULE_WORDS:
		clean = clean and text.find(word.to_lower()) == -1
	expect(clean, "how to play never states the hidden rule")
	expect(text.find("arrow") != -1 and text.find("sit") != -1 and text.find("put down") != -1 and text.find("wait") != -1,
		"how to play explains the controls")


## A touch or drag over the board must reach the game and never scroll the page.
func _check_touch(app: Node) -> void:
	app._go_room(0)
	app.progress["intro_seen"] = true
	app.intro.visible = false
	app.menu.visible = false
	for _frame in range(2):
		await process_frame
	var pages: Array = []
	_find_scrolls(app, pages)
	var before: Array = []
	for page in pages:
		before.append((page as ScrollContainer).scroll_vertical)
	var drag := InputEventScreenDrag.new()
	drag.position = _cell_point(app, Vector2i(2, 3))
	drag.relative = Vector2(0.0, -120.0)
	root.push_input(drag)
	await process_frame
	var drag_scrolled: bool = false
	for i in range(pages.size()):
		drag_scrolled = drag_scrolled or (pages[i] as ScrollContainer).scroll_vertical != before[i]
	expect(not drag_scrolled, "a drag over the board does not scroll the page")
	var touch := InputEventScreenTouch.new()
	touch.position = _cell_point(app, Vector2i(2, 4))
	touch.pressed = true
	root.push_input(touch)
	await process_frame
	expect(app.state["pos"] == Vector2i(2, 4), "a touch on the board reaches the game and steps the figure")
	var scrolled: bool = false
	for i in range(pages.size()):
		scrolled = scrolled or (pages[i] as ScrollContainer).scroll_vertical != before[i]
	expect(not scrolled, "a touch over the board does not scroll the page")


func _find_scrolls(node: Node, out: Array) -> void:
	if node is ScrollContainer:
		out.append(node)
	for child in node.get_children():
		_find_scrolls(child, out)
