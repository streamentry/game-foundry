extends SceneTree
## The table fits the phone (Feature 1) on the real scene. At 375x600, 375x667, 414x896 and 375x812 with
## Larger text off, the play screen in the coach, mid, pass, again, two and win states (sheets closed):
##   - it needs no vertical scrolling (the page's minimum height fits the scroll area);
##   - every visible Button is at least 44 x 44, except board squares (40 at 375x600, 44 otherwise);
##   - no visible Control reaches past the screen edge;
##   - the board keeps its position and size when the status text changes.
## With Larger text on, nothing overflows sideways.
const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const P = preload("res://scripts/palette.gd")
const MAIN := "res://scenes/main.tscn"
const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(375, 812)]
const STATES := ["coach", "mid", "pass", "again", "two", "win"]
const MIN_PT := 44.0
const MIN_CELL_600 := 40.0
const EDGE_SLACK := 0.5

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _spawn() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	return scene


## Visible buttons (board squares included) and any visible control past the screen edge.
func _edge_failures(scene: Node, view: Vector2) -> Array[String]:
	var out: Array[String] = []
	for node in _layout_controls(scene):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or c.size.y <= 0.0 or c is ScrollBar:
			continue
		var r := c.get_global_rect()
		if r.position.x < -EDGE_SLACK or r.position.y < -EDGE_SLACK \
			or r.end.x > view.x + EDGE_SLACK or r.end.y > view.y + EDGE_SLACK:
			out.append("%s at %d,%d-%d,%d" % [c.get_path(), int(r.position.x), int(r.position.y), int(r.end.x), int(r.end.y)])
	return out


## Controls that make up the layout. The celebration confetti in fx_layer is an effect that flies
## past the edges on purpose, so its subtree is left out.
func _layout_controls(scene: Node) -> Array:
	var out: Array = []
	for node in scene.find_children("*", "Control", true, false):
		if not scene.fx_layer.is_ancestor_of(node):
			out.append(node)
	return out


func _small_buttons(scene: Node, board_min: float) -> Array[String]:
	var out: Array[String] = []
	for node in scene.find_children("*", "BaseButton", true, false):
		var b := node as BaseButton
		if not b.is_visible_in_tree():
			continue
		var s: Vector2 = (b as Control).size
		if scene.board_view.is_ancestor_of(b):
			if s.x + 0.5 < board_min or s.y + 0.5 < board_min:
				out.append("board square %dx%d" % [int(s.x), int(s.y)])
			continue
		if s.x + 0.5 < MIN_PT or s.y + 0.5 < MIN_PT:
			out.append("%s \"%s\" %dx%d" % [b.get_class(), str(b.get("text")).left(16), int(s.x), int(s.y)])
	return out


func _run() -> void:
	Display.clear_saved()
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(4)

	for size in SIZES:
		root.size = size
		await _settle(4)
		for state in STATES:
			scene.qa_mode(state)
			scene.sheets.close_all()
			await _settle(4)
			var label := "%dx%d %s" % [size.x, size.y, state]
			var view: Vector2 = scene.get_viewport().get_visible_rect().size
			var need: float = scene.margin_box.get_combined_minimum_size().y
			expect(need <= scene.scroll.size.y + 0.5, "%s: no scrolling needed (page %d, screen %d)" % [label, int(need), int(scene.scroll.size.y)])
			var cell: float = scene.board_view.cell
			var board_min := MIN_CELL_600 if size.y == 600 else MIN_PT
			expect(cell + 0.5 >= board_min, "%s: board squares are at least %d (%d)" % [label, int(board_min), int(cell)])
			var small := _small_buttons(scene, board_min)
			expect(small.is_empty(), "%s: buttons at least 44 x 44; small: %s" % [label, ", ".join(small)])
			var off := _edge_failures(scene, view)
			expect(off.is_empty(), "%s: nothing past the screen edge; %s" % [label, ", ".join(off.slice(0, 4))])
			if state == "coach":
				expect(scene.status_label.text == P.COACH[0], "%s: the coach line is in the status line" % label)

		# The board must not move when the status text changes.
		scene.qa_mode("mid")
		scene.sheets.close_all()
		await _settle(3)
		var first: Rect2 = scene.board_view.get_global_rect()
		scene.note = "Odile is thinking, and this line is a good deal longer than the short one."
		scene.render()
		await _settle(2)
		var second: Rect2 = scene.board_view.get_global_rect()
		scene.note = "Your move."
		scene.render()
		await _settle(2)
		var third: Rect2 = scene.board_view.get_global_rect()
		expect(first == second and second == third, "%dx%d: the board does not move with the status text" % [size.x, size.y])
	print("fit at phone sizes checked")

	# Larger text on: no sideways overflow in any state.
	Display.set_large_text(true)
	Display.apply(scene)
	for size in SIZES:
		root.size = size
		await _settle(4)
		for state in STATES:
			scene.qa_mode(state)
			scene.sheets.close_all()
			await _settle(3)
			var view: Vector2 = scene.get_viewport().get_visible_rect().size
			var wide: Array[String] = []
			for node in _layout_controls(scene):
				var c := node as Control
				if c.is_visible_in_tree() and c.size.x > 0.0 and not (c is ScrollBar) and c.get_global_rect().end.x > view.x + EDGE_SLACK:
					wide.append(str(c.get_path()))
			var hbar: bool = scene.scroll.get_h_scroll_bar().visible
			expect(wide.is_empty() and not hbar, "%dx%d %s large text: nothing sideways; %s" % [size.x, size.y, state, ", ".join(wide.slice(0, 4))])
	Display.set_large_text(false)
	Display.apply(scene)
	Display.clear_saved()

	scene.queue_free()
	await _settle(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("fit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
