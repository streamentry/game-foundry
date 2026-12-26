extends SceneTree
## The play screen at each size: no scrolling, every visible control inside the window, action
## buttons at least 44 pt, with normal text and with Larger text. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Display = preload("res://scripts/kit/display.gd")
const QaStage = preload("res://scripts/qa_stage.gd")

const SIZES := [Vector2i(375, 600), Vector2i(375, 667), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(900, 600)]
const MIN_PT := 44.0

var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	# Each size is a SubViewport with that size, as qa_shot.gd does: the window itself cannot be
	# resized wider in headless runs.
	var vp := SubViewport.new()
	vp.size = SIZES[0]
	vp.size_2d_override = SIZES[0]
	vp.size_2d_override_stretch = true
	vp.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	root.add_child(vp)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	vp.add_child(scene)
	for i in 4:
		await process_frame
	scene.instant = true
	QaStage.reset(scene, 4)
	QaStage.play(scene, 9)
	for large in [false, true]:
		Display.set_large_text(large)
		Display.apply(scene)
		for size in SIZES:
			vp.size = size
			vp.size_2d_override = size
			for i in 8:
				await process_frame
			_check(scene, size, large)
	Display.set_large_text(false)
	scene.queue_free()
	Save.write(Save.defaults())
	print("fit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(scene: Node, size: Vector2i, large: bool) -> void:
	var tag := "%dx%d%s" % [size.x, size.y, " larger" if large else ""]
	var view := Rect2(Vector2.ZERO, Vector2(size))
	var content: float = scene.page.get_combined_minimum_size().y + scene.margin.get_theme_constant("margin_top") + scene.margin.get_theme_constant("margin_bottom")
	expect(content <= scene.scroll.size.y + 0.5, "%s: the page fits without scrolling (needs %.0f, has %.0f)" % [tag, content, scene.scroll.size.y])
	for c in scene.page.find_children("*", "Control", true, false):
		var ctl := c as Control
		if not ctl.is_visible_in_tree() or ctl.mouse_filter == Control.MOUSE_FILTER_IGNORE or ctl is Label and ctl.text == "":
			continue
		var r := ctl.get_global_rect()
		if r.size.x <= 0.0 or r.size.y <= 0.0:
			continue
		expect(view.grow(0.5).encloses(r), "%s: %s is inside the window (%s)" % [tag, ctl.name, str(r)])
	for b in [scene.undo_btn, scene.mid_btn, scene.last_btn]:
		expect(b.get_global_rect().size.y >= MIN_PT - 0.1, "%s: %s is at least 44 pt high" % [tag, b.name])
	var board_w: float = scene.board.get_global_rect().size.x
	var full: bool = board_w >= 0.98 * float(size.x)
	if not large and (size == Vector2i(375, 667) or size == Vector2i(414, 896)):
		expect(full, "%s: the board is at least 98%% of the window width (%.0f of %d)" % [tag, board_w, size.x])
	var actions_bottom: float = scene.undo_btn.get_global_rect().end.y
	var below := float(size.y) - actions_bottom
	var top_gap: float = scene.undo_btn.get_global_rect().position.y - scene.title_label.get_global_rect().position.y
	expect(below < 24.0 or full, "%s: free band under the actions is under 24 px or the board is full width (%.0f)" % [tag, below])
	var header_top: float = scene.title_label.get_global_rect().position.y
	var page_top: float = scene.margin.get_global_rect().position.y
	var spare: float = (header_top - page_top) + below
	expect(below <= maxf(24.0, 0.12 * float(size.y)), "%s: the buttons stay near the bottom (%.0f under them)" % [tag, below])
	expect(header_top - page_top <= maxf(40.0, 0.12 * float(size.y)), "%s: the title stays near the top (%.0f above it, %.0f spare)" % [tag, header_top - page_top, spare])
	var title_w: float = scene.title_label.get_theme_font(&"font").get_string_size(scene.title_label.text, HORIZONTAL_ALIGNMENT_LEFT, -1, scene.title_label.get_theme_font_size(&"font_size")).x
	expect(title_w <= scene.title_label.get_global_rect().size.x + 0.5 or large, "%s: the title is not cut (%.0f needs %.0f)" % [tag, scene.title_label.get_global_rect().size.x, title_w])
