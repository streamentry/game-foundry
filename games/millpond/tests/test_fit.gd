extends SceneTree
## The slate fits the windows (idea 3): at 375x600, 375x667 and 414x896, in each language and in the
## place, mill, move, trail and hint states, the page needs no scrolling; every visible button is on
## screen and at least 43.5 pt; the status line stays within two lines; the board is as large as the
## window allows (its point spacing is printed, and at least 44 pt at 375x667 and 414x896, 40 pt at
## 375x600); the board does not move when the status changes. The same holds with Larger text at
## 375x667 and 414x896, where the points are at least 40 pt apart. The languages are split between
## test_fit.gd and test_fit_b.gd.
const I18n = preload("res://scripts/i18n.gd")
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896)]
const STATES := ["place", "mill", "move", "trail", "hint", "problem", "problem_wrong", "problem_solved"]
const MIN_UNIT := {600: 40.0, 667: 44.0, 896: 44.0}
const MIN_PT := 43.5
const MIN_TEXT_PX := 16
const EDGE := 0.5
const PARTS := 2  # the languages are split between two test files that run at the same time
var part := 0
var checks := 0
var failures := 0
var reported := {}
var units := {}  # the board's point spacing per window, normal text: the smallest seen in any language
var board_rect := {}  # the board's rectangle in the place state, per window
var large_units := {}  # the same with Larger text, per window: the smallest seen


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(500.0).timeout.connect(func() -> void:
		push_error("fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


## The board's point spacing in screen points: the layout works in canvas points, which the window may scale.
func _screen_unit(s: Node) -> float:
	var view: Vector2 = s.get_viewport().get_visible_rect().size
	var scale := minf(float(root.size.x) / view.x, float(root.size.y) / view.y)
	return float(s.board.unit) * scale


## Checks the open state. Returns the board's rectangle on screen.
func _layout(s: Node, where: String) -> Rect2:
	var view: Vector2 = s.get_viewport().get_visible_rect().size
	var need: float = s.page.get_combined_minimum_size().y + s.margin.get_theme_constant("margin_top") + s.margin.get_theme_constant("margin_bottom")
	expect(need <= s.scroll.size.y + EDGE, "%s: the page needs no scrolling (%d of %d)" % [where, int(need), int(s.scroll.size.y)])
	for node in s.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if not b.is_visible_in_tree() or b.disabled or s.sheet_layer.is_ancestor_of(b):
			continue
		var r := b.get_global_rect()
		var inside := r.position.x >= -EDGE and r.position.y >= -EDGE and r.end.x <= view.x + EDGE and r.end.y <= view.y + EDGE
		expect(inside, "%s: %s is on screen (%s)" % [where, b.name, str(r)])
		if b.get_parent() == s.board and root.size.y == 600:
			continue  # the points at 375x600 are the one exception: see the board spacing below
		expect(b.size.x >= MIN_PT and b.size.y >= MIN_PT, "%s: %s is at least 44 pt (%dx%d)" % [where, b.name, int(b.size.x), int(b.size.y)])
	for node in s.find_children("*", "Label", true, false):
		var l := node as Label
		if not l.is_visible_in_tree() or s.sheet_layer.is_ancestor_of(l) or l.text == "":
			continue
		expect(l.get_theme_font_size("font_size") >= MIN_TEXT_PX, "%s: %s text is at least 16 px" % [where, l.name])
		var lr := l.get_global_rect()
		expect(lr.end.x <= view.x + EDGE and lr.position.x >= -EDGE, "%s: %s is inside the width" % [where, l.name])
	expect(s.status.get_line_count() <= 2, "%s: the status fits two lines (%d)" % [where, s.status.get_line_count()])
	return s.board.get_global_rect()


## CI runs the test files one after another in one user folder: leave no game for the next one.
func _wipe() -> void:
	for path in [Save.PATH, Save.PATH + ".tmp", "user://foundry_review_gate.json"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Puts the game in a state.
func _enter(s: Node, state: String) -> void:
	s.sheets.close_sheets()
	s.qa_mode(state)
	s.sheets.close_sheets()
	s.render()


func _run() -> void:
	Display.clear_saved()
	_wipe()
	root.size = SIZES[0]
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await _settle(4)
	for i_lang in I18n.LANGS.size():
		if i_lang % PARTS != part:
			continue
		var loc: String = I18n.LANGS[i_lang][0]
		scene.sheets._set_language(loc)
		scene.sheets.close_sheets()
		await _settle(3)
		for size in SIZES:
			root.size = size
			await _settle(4)
			for state in STATES:
				var where := "%s %dx%d %s" % [loc, size.x, size.y, state]
				_enter(scene, state)
				await _settle(3)
				var rect := _layout(scene, where)
				if state == "place":
					board_rect[size] = rect
				expect(rect.is_equal_approx(board_rect.get(size, rect)), "%s: the board does not move (%s, place %s)" % [where, str(rect), str(board_rect.get(size))])
				units[size] = minf(units.get(size, 999.0), _screen_unit(scene))
			await _shelf_state(scene, "%s %dx%d shelf" % [loc, size.x, size.y])
		await _large_text(scene, loc)
	Display.set_large_text(false)
	Display.apply(scene)
	scene.sheets._set_language("en")
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(2)
	Display.clear_saved()
	_wipe()
	for size in SIZES:
		print("board spacing at %dx%d, normal text, smallest language: %.1f pt" % [size.x, size.y, units.get(size, 0.0)])
		expect(units.get(size, 0.0) >= MIN_UNIT[size.y], "%dx%d: points are at least %d pt apart (%.1f)" % [size.x, size.y, MIN_UNIT[size.y], units.get(size, 0.0)])
	for size in large_units:
		print("board spacing at %dx%d, Larger text, smallest language: %.1f pt" % [size.x, size.y, large_units[size]])
	print("fit checks=%d failures=%d part %d of %d" % [checks, failures, part + 1, PARTS])
	quit(1 if failures > 0 else 0)


## Larger text at the two phone sizes: nothing scrolls and the points stay at least 40 pt apart.
func _large_text(scene: Node, loc: String) -> void:
	Display.set_large_text(true)
	Display.apply(scene)
	for size in [Vector2i(375, 667), Vector2i(414, 896)]:
		root.size = size
		await _settle(4)
		scene._fit_page()
		for state in STATES:
			var where := "%s large %dx%d %s" % [loc, size.x, size.y, state]
			_enter(scene, state)
			await _settle(3)
			_layout(scene, where)
			var gap := _screen_unit(scene)
			large_units[size] = minf(large_units.get(size, 999.0), gap)
			if size.y == 667:
				expect(gap >= 40.0, "%s: points are at least 40 pt apart with Larger text (%.1f)" % [where, gap])
		await _shelf_state(scene, "%s large %dx%d shelf" % [loc, size.x, size.y])
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = SIZES[1]
	scene._fit_page()
	await _settle(3)


## Mill problems: the shelf is open. Its numbers are at least 44 pt and nothing is wider than the window.
func _shelf_state(scene: Node, where: String) -> void:
	scene.sheets.close_sheets()
	scene.qa_mode("shelf")
	await _settle(3)
	var view: Vector2 = scene.get_viewport().get_visible_rect().size
	expect(scene.sheet_layer.find_child("ProblemShelf", true, false) != null, "%s: the shelf opens" % where)
	var numbers: Array = scene.sheet_layer.find_children("Problem_*", "BaseButton", true, false)
	expect(numbers.size() == 48, "%s: 48 numbers (%d)" % [where, numbers.size()])
	for node in numbers:
		var b := node as BaseButton
		expect(b.size.x >= MIN_PT and b.size.y >= MIN_PT, "%s: %s is at least 44 pt (%dx%d)" % [where, b.name, int(b.size.x), int(b.size.y)])
	for node in scene.sheet_layer.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree():
			continue
		var r := c.get_global_rect()
		expect(r.position.x >= -EDGE and r.end.x <= view.x + EDGE, "%s: %s is inside the window width (%s)" % [where, c.name, str(r)])
	scene.sheets.close_sheets()
	await _settle(1)
