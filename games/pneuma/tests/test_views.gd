extends SceneTree
## Every screen, not only the first: play, courses, settings and How to play must
## fit horizontally on phone sizes at 100 and 150 percent text, with no control
## wider than the screen, and every course and setting button must be a real target.

const Progress = preload("res://scripts/progress.gd")
const SIZES: Array = [Vector2i(320, 568), Vector2i(414, 896), Vector2i(568, 320)]
const SCALES: Array = [1.0, 1.5]
const SLACK: float = 0.5

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _visible_controls(node: Node, out: Array) -> void:
	if node is Control and not (node as Control).is_visible_in_tree():
		return
	if node is Control:
		out.append(node)
	for child in node.get_children():
		_visible_controls(child, out)


func _run() -> void:
	_wipe()
	var packed: PackedScene = load("res://scenes/main.tscn")
	for size in SIZES:
		for scale in SCALES:
			for view in ["overlay", "play", "courses", "settings", "help"]:
				var vp := SubViewport.new()
				vp.size = size
				vp.gui_embed_subwindows = true
				root.add_child(vp)
				_wipe()
				var app: Node = packed.instantiate()
				vp.add_child(app)
				for i in 3:
					await process_frame
				app.apply_text_scale(scale)
				if view == "overlay":
					pass
				elif view == "play":
					app._on_intro_done()
					app._show_view("play")
				else:
					app._on_intro_done()
					app._show_view(view)
				for i in 30:
					await process_frame
				var tag: String = "%dx%d %s @%d%%" % [size.x, size.y, view, int(scale * 100.0)]
				var nodes: Array = []
				_visible_controls(app, nodes)
				var targets: int = 0
				for n in nodes:
					var c: Control = n
					if c is ColorRect:
						continue
					var r: Rect2 = c.get_global_rect()
					expect(r.position.x >= -SLACK and r.end.x <= size.x + SLACK,
						"%s: %s '%s' fits across the screen (x %.0f..%.0f)" % [tag, c.get_class(), c.name, r.position.x, r.end.x])
					if c is BaseButton:
						targets += 1
						expect(r.size.y >= 48.0 - SLACK, "%s: button '%s' is at least 48 px tall (%.0f)" % [tag, c.name, r.size.y])
				expect(targets >= 1, "%s: the screen has buttons" % tag)
				if view == "overlay" and scale == 1.0:
					var scrolls: Array = app.intro_overlay.find_children("*", "ScrollContainer", true, false)
					var body: Label = scrolls[0].get_child(0)
					expect(body.size.y <= scrolls[0].size.y + 0.5, "%s: How to play reads without an inner scroll (text %.0f, box %.0f)" % [tag, body.size.y, scrolls[0].size.y])
					var card: Rect2 = app.intro_inset.get_child(0).get_global_rect()
					expect(card.size.x <= size.x * 0.9 + 1.0 and card.size.y <= size.y * 0.9 + 1.0, "%s: overlay card is at most 90 percent of the screen" % tag)
				vp.queue_free()
				await process_frame
	_wipe()
	print("Pneuma views: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)


func _wipe() -> void:
	for suffix in ["", ".tmp"]:
		if FileAccess.file_exists(Progress.FILE_PATH + suffix):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH + suffix))
