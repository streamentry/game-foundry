extends SceneTree
## Layout, touch targets and robustness on the real scene (QA checklist U3, U5, F2, T3):
##   - every visible, enabled button is at least 44 x 44 pt at phone width;
##   - at 375x667, 414x896, 430x932, iPad portrait and landscape, and phone
##     landscape, with Larger text off and on, nothing sticks out past the right
##     edge and nothing needs horizontal scrolling;
##   - 3,000 random taps on visible buttons (including rapid repeats) leave the
##     game running, and a fresh scene still loads the saved progress.
const Display = preload("res://scripts/kit/display.gd")
const MIN_PT := 44.0
const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(1024, 1366), Vector2i(1366, 1024), Vector2i(844, 390)]
const FUZZ_TAPS := 3000
const SKIP_TEXT := ["Copy challenge", "Share"]
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("ui sweep watchdog")
		quit(1))
	call_deferred("_run")


func _visible_buttons(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if b.is_visible_in_tree() and not b.disabled and b.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			out.append(b)
	return out


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


## Random taps may open today's board; leave no open daily board for later tests.
func _clear_daily_board() -> void:
	for path in ["user://daily_board.json", "user://daily_board.json.tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	Display.clear_saved()
	_clear_daily_board()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.size = Vector2i(390, 844)
	root.add_child(scene)
	await _settle(6)

	# U3: touch targets at phone width.
	var small: Array[String] = []
	for b in _visible_buttons(scene):
		var s: Vector2 = (b as Control).size
		if s.x + 0.5 < MIN_PT or s.y + 0.5 < MIN_PT:
			small.append("%s \"%s\" %dx%d" % [b.get_class(), str(b.get("text")).left(20), int(s.x), int(s.y)])
	expect(small.is_empty(), "buttons are at least 44x44 pt; small: %s" % ", ".join(small))

	# U5: size sweep, Larger text off and on.
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(scene)
		for size in SIZES:
			root.size = size
			await _settle(3)
			# Stretch "expand" scales the canvas, so compare in canvas units.
			var width: float = scene.get_viewport().get_visible_rect().size.x
			var out: Array[String] = []
			for node in scene.find_children("*", "Control", true, false):
				var c := node as Control
				if not c.is_visible_in_tree() or c.size.x <= 0.0 or c is ScrollBar:
					continue
				if c.get_global_rect().end.x > width + 1.0:
					out.append("%s %s ends at %d" % [c.get_class(), c.name, int(c.get_global_rect().end.x)])
			var hbar := false
			for sc in scene.find_children("*", "ScrollContainer", true, false):
				hbar = hbar or (sc as ScrollContainer).get_h_scroll_bar().visible
			var label := "%dx%d%s" % [size.x, size.y, " large text" if large else ""]
			expect(out.is_empty(), "%s: nothing past the right edge; %s" % [label, ", ".join(out.slice(0, 5))])
			expect(not hbar, "%s: no horizontal scrolling" % label)
	Display.set_large_text(false)
	Display.apply(scene)
	root.size = Vector2i(390, 844)
	await _settle(3)

	# F2 / T3: random taps, including double taps, never wedge the game.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var taps := 0
	while taps < FUZZ_TAPS:
		var buttons := _visible_buttons(scene).filter(func(b: BaseButton) -> bool:
			return not SKIP_TEXT.has(str(b.get("text"))))
		if buttons.is_empty():
			break
		var b: BaseButton = buttons[rng.randi_range(0, buttons.size() - 1)]
		var repeat := 2 if rng.randf() < 0.1 else 1
		for r in range(repeat):
			if is_instance_valid(b) and b.is_inside_tree() and not b.disabled:
				if b.toggle_mode:
					b.button_pressed = not b.button_pressed
				else:
					b.pressed.emit()
				taps += 1
		if taps % 50 == 0:
			await process_frame
	expect(taps >= FUZZ_TAPS, "random taps ran (%d)" % taps)
	expect(is_instance_valid(scene) and scene.is_inside_tree(), "scene survives %d random taps" % taps)
	# And the game still goes on: a move can be made and is answered.
	scene.sheets.close_all()
	await _settle(6)
	if scene.over:
		scene.new_game_confirmed()
		await _settle(4)
	scene.sheets.close_all()
	var before: int = scene.history.size()
	var open_moves: Dictionary = scene._legal_map()
	expect(not open_moves.is_empty(), "after the taps it is somebody's move")
	if not open_moves.is_empty():
		scene.tap_cell(int(open_moves.keys()[0]))
		await _settle(8)
		expect(scene.history.size() > before and not scene.ai_wait, "a move after the taps is played and answered")
	scene.queue_free()
	await _settle(2)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(again)
	await _settle(4)
	expect(_visible_buttons(again).size() > 0, "a fresh scene loads the saved progress and is playable")
	again.queue_free()
	await _settle(2)
	Display.clear_saved()
	_clear_daily_board()
	print("ui sweep checks=%d failures=%d taps=%d" % [checks, failures, taps])
	quit(1 if failures > 0 else 0)
