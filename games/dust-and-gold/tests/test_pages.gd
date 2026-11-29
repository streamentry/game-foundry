extends SceneTree
## Every page fits: the garden, gardens and settings pages at phone and tablet sizes
## in portrait and landscape, at 100% and 150% text. Nothing runs off the sides,
## buttons are at least 48 px tall, and text is at least 16 px at 100%.
## test_layout.gd audits only the visible page; this test covers the other two.

const Progress = preload("res://scripts/progress.gd")
const SIZES: Array = [
	Vector2i(320, 568), Vector2i(414, 896), Vector2i(568, 320), Vector2i(1024, 1366), Vector2i(1366, 1024),
]
const SCALES: Array = [1.0, 1.5]
const PAGES: Array = ["play", "gardens", "menu"]
const MIN_TARGET: float = 48.0
const MIN_FONT: int = 16
const SLACK: float = 0.5
var checks: int = 0
var failures: int = 0
var reported: int = 0
var vp: SubViewport
var app: Node


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if reported < 40:
			reported += 1
			push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _walk(node: Node, out: Array) -> void:
	if node is Control and not (node as Control).is_visible_in_tree():
		return
	if node is Label or node is Button:
		out.append(node)
	for child in node.get_children():
		_walk(child, out)


func _font_size(control: Control) -> int:
	return control.get_theme_font_size("font_size")


func _check(tag: String) -> void:
	var nodes: Array = []
	_walk(app, nodes)
	expect(nodes.size() > 0, "%s: the page has visible text" % tag)
	for node in nodes:
		var control: Control = node
		var rect: Rect2 = control.get_global_rect()
		expect(rect.position.x >= -SLACK and rect.end.x <= float(vp.size.x) + SLACK,
			"%s: %s '%s' fits across the width" % [tag, control.get_class(), control.name])
		if control is Button:
			expect(rect.size.y >= MIN_TARGET - SLACK, "%s: button '%s' is %.0f px tall" % [tag, (control as Button).text.left(20), rect.size.y])
		if _font_size(control) > 0 and absf(app.text_scale - 1.0) < 0.01:
			expect(_font_size(control) >= MIN_FONT, "%s: %s font %d is at least %d" % [tag, control.get_class(), _font_size(control), MIN_FONT])


func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	for size in SIZES:
		for scale in SCALES:
			for page in PAGES:
				vp = SubViewport.new()
				vp.size = size
				vp.gui_embed_subwindows = true
				root.add_child(vp)
				app = packed.instantiate()
				vp.add_child(app)
				await _frames(3)
				app.apply_text_scale(scale)
				app.show_page(page)
				await _frames(4)
				_check("%s %dx%d @%d%%" % [page, size.x, size.y, int(scale * 100.0)])
				vp.queue_free()
				await _frames(1)
	_cleanup()
	print("Dust & Gold pages: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
