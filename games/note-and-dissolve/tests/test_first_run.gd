extends SceneTree
## First-run panel: a centred overlay, at most 90% of the screen in each direction, its
## text readable without an inner scroll at 100% text, and its Got it button (group
## "primary") fully on screen. Checked at four viewports and two text sizes.

const Catalog = preload("res://scripts/note_catalog.gd")
const Progress = preload("res://scripts/progress.gd")

const SIZES: Array = [Vector2i(320, 568), Vector2i(568, 320), Vector2i(896, 414), Vector2i(1024, 768)]
const SCALES: Array = [1.0, 1.5]

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _find_scroll(node: Node) -> ScrollContainer:
	if node is ScrollContainer:
		return node
	for child in node.get_children():
		var found: ScrollContainer = _find_scroll(child)
		if found != null:
			return found
	return null


func _run() -> void:
	Progress.delete_all()
	var packed: PackedScene = load("res://scenes/main.tscn")
	for size in SIZES:
		for scale in SCALES:
			var vp := SubViewport.new()
			vp.size = size
			vp.gui_embed_subwindows = true
			root.add_child(vp)
			var app: Control = packed.instantiate()
			vp.add_child(app)
			for i in 3:
				await process_frame
			app.apply_text_scale(scale)
			for i in 4:
				await process_frame
			var tag: String = "%dx%d @%d%%" % [size.x, size.y, int(scale * 100.0)]
			expect(app.howto_layer.visible, "%s: the first-run panel is open" % tag)
			var panel: Rect2 = app.howto_panel.get_global_rect()
			expect(panel.size.x <= size.x * 0.9 + 0.5 and panel.size.y <= size.y * 0.9 + 0.5,
				"%s: the panel is at most 90%% of the screen (%.0fx%.0f)" % [tag, panel.size.x, panel.size.y])
			expect(absf(panel.get_center().x - size.x * 0.5) < 1.0 and absf(panel.get_center().y - size.y * 0.5) < 1.0,
				"%s: the panel is centred" % tag)
			var got_it: Button = null
			for b in app.howto_panel.find_children("*", "Button", true, false):
				got_it = b
			expect(got_it != null and got_it.is_in_group("primary"), "%s: Got it is in group primary" % tag)
			if got_it != null:
				var r: Rect2 = got_it.get_global_rect()
				expect(r.size.y >= 48.0 and r.size.x >= 48.0, "%s: Got it is at least 48 px" % tag)
				expect(r.position.x >= 0.0 and r.position.y >= 0.0 and r.end.x <= size.x and r.end.y <= size.y,
					"%s: Got it is fully on screen" % tag)
			var scroll: ScrollContainer = _find_scroll(app.howto_panel)
			if scale == 1.0 and scroll != null:
				var text: Label = scroll.get_child(0) as Label
				expect(text != null and text.size.y <= scroll.size.y + 1.0,
					"%s: the whole text is visible without an inner scroll (text %.0f px, box %.0f px)" % [tag,
					text.size.y if text != null else -1.0, scroll.size.y])
			vp.queue_free()
			await process_frame
			await process_frame
	Progress.delete_all()
	print("First-run panel: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
