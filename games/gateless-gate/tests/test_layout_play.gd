extends SceneTree
## Play-state variant of the kit layout audit (headless). Same checks as test_layout.gd,
## run again after capture_play_state() so the play controls are audited too.
## Added for this game: test_layout.gd (the kit copy) hides the controls behind the first-run overlay.
## The main scene's root script MUST implement:
##   func apply_text_scale(scale: float) -> void   # 1.0, 1.25, 1.5
## Board/canvas Controls the player touches MUST be in group "board" and set
## accessibility_name. Every visible BaseButton needs text or accessibility_name.

const SIZES: Array = [
	Vector2i(320, 568), Vector2i(375, 812), Vector2i(414, 896), Vector2i(768, 1024), Vector2i(1024, 1366),
	Vector2i(568, 320), Vector2i(812, 375), Vector2i(896, 414), Vector2i(1024, 768), Vector2i(1366, 1024),
]
const SCALES: Array = [1.0, 1.5]
const MIN_TARGET: float = 48.0
const MIN_FONT: int = 16
const SLACK: float = 0.5

var checks: int = 0
var failures: int = 0
var reported: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if reported < 60:
			reported += 1
			push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _collect(node: Node, out: Array) -> void:
	if node is Control and not (node as Control).is_visible_in_tree():
		return
	if node is Control:
		out.append(node)
	for child in node.get_children():
		_collect(child, out)


func _in_scroll(node: Node, root: Node) -> bool:
	var p: Node = node.get_parent()
	while p != null and p != root.get_parent():
		if p is ScrollContainer:
			return true
		p = p.get_parent()
	return false


func _clipped_by_ancestor(node: Node, root: Node) -> bool:
	## True when an ancestor (other than a ScrollContainer) clips this control
	## fully out of view, e.g. collapsed panels.
	var p: Node = node.get_parent()
	while p != null and p != root.get_parent():
		if p is Control and (p as Control).clip_contents and not (p is ScrollContainer):
			var pr: Rect2 = (p as Control).get_global_rect()
			if not pr.intersects((node as Control).get_global_rect()):
				return true
		p = p.get_parent()
	return false


func _font_size(c: Control) -> int:
	if c is RichTextLabel:
		return c.get_theme_font_size("normal_font_size")
	return c.get_theme_font_size("font_size")


func _text_width(c: Control, text: String) -> float:
	var font: Font = c.get_theme_font("font")
	if font == null:
		return 0.0
	var widest: float = 0.0
	for line in text.split("\n"):
		widest = maxf(widest, font.get_string_size(line, HORIZONTAL_ALIGNMENT_LEFT, -1, _font_size(c)).x)
	return widest


func _audit(app: Node, size: Vector2i, scale: float) -> void:
	var tag: String = "%dx%d @%d%%" % [size.x, size.y, int(scale * 100.0)]
	var nodes: Array = []
	_collect(app, nodes)
	var buttons: Array = []
	var board_count: int = 0
	for n in nodes:
		var c: Control = n
		if _clipped_by_ancestor(c, app):
			continue
		var r: Rect2 = c.get_global_rect()
		var is_text: bool = c is Label or c is BaseButton or c is RichTextLabel
		if is_text:
			expect(r.position.x >= -SLACK and r.end.x <= size.x + SLACK,
				"%s: %s '%s' fits horizontally (x %.0f..%.0f)" % [tag, c.get_class(), c.name, r.position.x, r.end.x])
			if not _in_scroll(c, app):
				expect(r.end.y <= size.y + SLACK and r.position.y >= -SLACK,
					"%s: %s '%s' fits vertically outside a scroll (y %.0f..%.0f)" % [tag, c.get_class(), c.name, r.position.y, r.end.y])
			if scale == 1.0:
				expect(_font_size(c) >= MIN_FONT, "%s: %s '%s' font %d >= %d" % [tag, c.get_class(), c.name, _font_size(c), MIN_FONT])
		if c is BaseButton:
			buttons.append(c)
			expect(r.size.x >= MIN_TARGET - SLACK and r.size.y >= MIN_TARGET - SLACK,
				"%s: button '%s' target %.0fx%.0f >= 48" % [tag, c.name, r.size.x, r.size.y])
			var label_text: String = c.text if c is Button else ""
			expect(label_text.strip_edges() != "" or str(c.accessibility_name).strip_edges() != "",
				"%s: button '%s' has text or accessibility_name" % [tag, c.name])
			if c is Button and label_text != "" and not (c as Button).autowrap_mode:
				expect(_text_width(c, label_text) <= r.size.x + SLACK,
					"%s: button '%s' text '%s' is not cut off" % [tag, c.name, label_text])
		if c is Label and not (c as Label).autowrap_mode and (c as Label).text != "":
			expect(_text_width(c, (c as Label).text) <= r.size.x + 1.0,
				"%s: label '%s' text is not cut off" % [tag, c.name])
		if c.is_in_group("board"):
			board_count += 1
			expect(str(c.accessibility_name).strip_edges() != "", "%s: board '%s' has accessibility_name" % [tag, c.name])
	expect(board_count >= 1, "%s: at least one Control in group 'board'" % tag)
	for i in buttons.size():
		for j in range(i + 1, buttons.size()):
			var a: Control = buttons[i]
			var b: Control = buttons[j]
			if a.is_ancestor_of(b) or b.is_ancestor_of(a):
				continue
			var overlap: Rect2 = a.get_global_rect().grow(-1.0).intersection(b.get_global_rect().grow(-1.0))
			expect(overlap.get_area() <= 0.0, "%s: buttons '%s' and '%s' do not overlap" % [tag, a.name, b.name])


func _run() -> void:
	var scene: PackedScene = load(ProjectSettings.get_setting("application/run/main_scene"))
	for size in SIZES:
		for scale in SCALES:
			var vp := SubViewport.new()
			vp.size = size
			vp.gui_embed_subwindows = true
			root.add_child(vp)
			var app: Node = scene.instantiate()
			vp.add_child(app)
			for i in 3:
				await process_frame
			expect(app.has_method("apply_text_scale"), "main scene implements apply_text_scale")
			if app.has_method("apply_text_scale"):
				app.call("apply_text_scale", scale)
			for i in 4:
				await process_frame
			_audit(app, size, scale)
			## Play state: overlays dismissed and two presses made, so every play control is on screen.
			app.call("capture_play_state")
			for i in 4:
				await process_frame
			_audit(app, size, scale)
			vp.queue_free()
			await process_frame
	await process_frame
	_wipe_saves()
	print("Layout audit: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _wipe_saves() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		dir.remove(f)
