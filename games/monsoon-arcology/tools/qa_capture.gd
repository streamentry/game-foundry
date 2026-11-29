extends SceneTree
## Layout QA capture (shared by the merge-grid games; vendor unchanged).
##
## Renders the main scene at every phone/tablet size in portrait and landscape
## and at 100% and 150% text, audits the layout, and saves one PNG per shot.
## Run WINDOWED (not --headless), from the repo root:
##   Godot --path games/<slug> --script res://tools/qa_capture.gd -- --out=<abs dir>
## Optional hooks on the main scene root (used when present):
##   qa_reset(seed: int)            fresh deterministic run, never loads the save
##   qa_set_text_scale(s: float)    apply a text size (1.0 / 1.25 / 1.5)
##   qa_play_moves(n: int)          make n changing moves so the board is populated
## Prints one "QA_SHOT" line per shot, "QA_ISSUE" lines, and a final
## "QA_LAYOUT_DONE shots=N issues=M". Exit code 1 when any issue is found.

const SIZES: Array = [Vector2i(320, 568), Vector2i(375, 812), Vector2i(414, 896),
	Vector2i(768, 1024), Vector2i(1024, 1366)]
const TEXT_SCALES: Array = [1.0, 1.5]
const MIN_FONT: int = 16
const MIN_TARGET: float = 48.0
const MAX_SAVED_SIDE: int = 900
const QA_SEED: int = 20261129
const QA_MOVES: int = 12
## Typical safe-area insets in points (top, bottom) by portrait device height.
## Phones with a notch/Dynamic Island: 59 / 34. Home-button phones: 20 / 0.
## Tablets: 24 / 20. Used to check that content fits without scrolling.
const INSETS_NOTCH: Vector2 = Vector2(59, 34)
const INSETS_HOME_BUTTON: Vector2 = Vector2(20, 0)
const INSETS_TABLET: Vector2 = Vector2(24, 20)

var out_dir: String = ""
var issues: int = 0
var shots: int = 0


func _initialize() -> void:
	for arg in OS.get_cmdline_user_args():
		if arg.begins_with("--out="):
			out_dir = arg.substr(6)
	if out_dir == "":
		push_error("qa_capture: pass -- --out=<absolute dir>")
		quit(2)
		return
	DirAccess.make_dir_recursive_absolute(out_dir)
	_run.call_deferred()


func _run() -> void:
	var packed: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	var base := Vector2i(int(ProjectSettings.get_setting("display/window/size/viewport_width")),
		int(ProjectSettings.get_setting("display/window/size/viewport_height")))
	for scale in TEXT_SCALES:
		for size in SIZES:
			for landscape in [false, true]:
				var px: Vector2i = Vector2i(size.y, size.x) if landscape else size
				await _shot(packed, base, px, float(scale), landscape)
	print("QA_LAYOUT_DONE shots=%d issues=%d" % [shots, issues])
	quit(1 if issues > 0 else 0)


func _shot(packed: PackedScene, base: Vector2i, px: Vector2i, scale: float, landscape: bool) -> void:
	# Offscreen SubViewport reproducing the project's canvas_items + expand
	# stretch: the logical canvas keeps the base size on the tighter axis and
	# grows on the other, then is stretched to the device pixel size.
	var sv := SubViewport.new()
	sv.size = px
	sv.size_2d_override = logical_size(base, px)
	sv.size_2d_override_stretch = true
	sv.transparent_bg = false
	sv.render_target_update_mode = SubViewport.UPDATE_ALWAYS
	sv.gui_embed_subwindows = true
	root.add_child(sv)
	var game: Node = packed.instantiate()
	sv.add_child(game)
	await process_frame
	if game.has_method("qa_reset"):
		game.call("qa_reset", QA_SEED)
	if game.has_method("qa_set_text_scale"):
		game.call("qa_set_text_scale", scale)
	if game.has_method("qa_play_moves"):
		game.call("qa_play_moves", QA_MOVES)
	for i in 8:
		await process_frame
	await RenderingServer.frame_post_draw
	var short_side: int = mini(px.x, px.y)
	var tag := "w%d_%s_t%d" % [short_side, "land" if landscape else "port", int(round(scale * 100.0))]
	var found: Array = _audit(sv)
	var fit: String = _fit_check(sv, px, scale, landscape)
	if fit.begins_with("ISSUE"):
		found.append(fit.substr(6))
	elif fit != "":
		print("QA_INFO %s %s" % [tag, fit])
	for line in found:
		print("QA_ISSUE %s %s" % [tag, line])
	issues += found.size()
	var img: Image = sv.get_texture().get_image()
	var longest: int = maxi(img.get_width(), img.get_height())
	if longest > MAX_SAVED_SIDE:
		var f: float = float(MAX_SAVED_SIDE) / float(longest)
		img.resize(int(img.get_width() * f), int(img.get_height() * f), Image.INTERPOLATE_LANCZOS)
	img.save_png(out_dir.path_join(tag + ".png"))
	shots += 1
	print("QA_SHOT %s px=%dx%d canvas=%dx%d issues=%d" % [tag, px.x, px.y,
		sv.size_2d_override.x, sv.size_2d_override.y, found.size()])
	sv.queue_free()
	await process_frame


## Portrait only (all projects lock portrait on handheld devices). At 100%
## text the whole UI must fit inside the screen minus typical safe-area insets,
## so nothing is cut off or needs scrolling. At larger text scrolling is
## allowed and only reported.
func _fit_check(sv: SubViewport, px: Vector2i, scale: float, landscape: bool) -> String:
	if landscape:
		return ""
	var insets: Vector2 = INSETS_TABLET if px.x >= 700 else (INSETS_HOME_BUTTON if px.y < 700 else INSETS_NOTCH)
	var per_point: float = float(sv.size_2d_override.y) / float(px.y)
	var available: float = float(sv.size_2d_override.y) - (insets.x + insets.y) * per_point
	var needed: float = _content_height(sv)
	if needed <= available + 1.0:
		return ""
	var msg := "content needs %.0f canvas px, safe height is %.0f (scrolls or is cut off)" % [needed, available]
	return ("ISSUE " + msg) if scale <= 1.0 else ("text %d%%: %s" % [int(scale * 100), msg])


func _content_height(sv: SubViewport) -> float:
	for node in _controls(sv):
		if node is ScrollContainer:
			var sc: ScrollContainer = node
			var tallest: float = 0.0
			for child in sc.get_children():
				if child is Control:
					tallest = maxf(tallest, (child as Control).get_combined_minimum_size().y)
			return tallest
	var best: float = 0.0
	for child in sv.get_children():
		if child is Control:
			best = maxf(best, (child as Control).get_combined_minimum_size().y)
	return best


## Logical canvas size Godot uses for canvas_items + expand at pixel size px.
static func logical_size(base: Vector2i, px: Vector2i) -> Vector2i:
	var base_aspect: float = float(base.x) / float(base.y)
	var aspect: float = float(px.x) / float(px.y)
	if aspect > base_aspect:
		return Vector2i(int(round(base.y * aspect)), base.y)
	return Vector2i(base.x, int(round(base.x / aspect)))


## Returns human-readable layout problems for one rendered window.
func _audit(win: Viewport) -> Array:
	var problems: Array = []
	var visible: Vector2 = Vector2(win.size_2d_override) if win is SubViewport and (win as SubViewport).size_2d_override != Vector2i.ZERO else win.get_visible_rect().size
	var buttons: Array = []
	for node in _controls(win):
		var c: Control = node
		var r: Rect2 = c.get_global_rect()
		var name := "%s(%s)" % [c.name, c.get_class()]
		if r.size.x > 1.0 and (r.position.x < -1.0 or r.end.x > visible.x + 1.0) and not _in_hscroll(c):
			problems.append("%s overflows horizontally: x %.0f..%.0f of %.0f" % [name, r.position.x, r.end.x, visible.x])
		if c is Label or c is BaseButton or c is LineEdit or c is RichTextLabel:
			var fs: int = c.get_theme_font_size("normal_font_size" if c is RichTextLabel else "font_size")
			if fs < MIN_FONT and _has_text(c):
				problems.append("%s font %d px < %d" % [name, fs, MIN_FONT])
		if c is BaseButton:
			if r.size.x < MIN_TARGET - 0.5 or r.size.y < MIN_TARGET - 0.5:
				problems.append("%s target %.0fx%.0f < 48" % [name, r.size.x, r.size.y])
			buttons.append(c)
		if c is Label:
			var l: Label = c
			if l.autowrap_mode == TextServer.AUTOWRAP_OFF and not l.clip_text and l.text != "":
				var need: float = l.get_theme_font("font").get_string_size(l.text, HORIZONTAL_ALIGNMENT_LEFT, -1, l.get_theme_font_size("font_size")).x
				if need > r.size.x + 2.0:
					problems.append("%s text clipped: needs %.0f, has %.0f (\"%s\")" % [name, need, r.size.x, l.text.left(30)])
	for i in buttons.size():
		for j in range(i + 1, buttons.size()):
			var a: Rect2 = (buttons[i] as Control).get_global_rect()
			var b: Rect2 = (buttons[j] as Control).get_global_rect()
			var hit: Rect2 = a.intersection(b)
			if hit.get_area() > 4.0:
				problems.append("buttons overlap: %s and %s" % [buttons[i].name, buttons[j].name])
	return problems


func _controls(node: Node) -> Array:
	var out: Array = []
	for child in node.get_children():
		if child is Window:
			continue
		if child is Control:
			if not (child as Control).is_visible_in_tree():
				continue
			out.append(child)
		elif child is CanvasItem and not (child as CanvasItem).visible:
			continue
		out.append_array(_controls(child))
	return out


func _in_hscroll(c: Control) -> bool:
	var p: Node = c.get_parent()
	while p != null:
		if p is ScrollContainer and (p as ScrollContainer).horizontal_scroll_mode != ScrollContainer.SCROLL_MODE_DISABLED:
			return true
		p = p.get_parent()
	return false


func _has_text(c: Control) -> bool:
	if c is Label:
		return (c as Label).text != ""
	if c is Button:
		return (c as Button).text != ""
	if c is RichTextLabel:
		return (c as RichTextLabel).text != ""
	return true
