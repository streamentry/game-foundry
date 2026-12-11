extends SceneTree

const SAVE := "user://twin_target_v1.cfg"

var failures := 0


func check(ok: bool, reason: String) -> void:
	if not ok:
		failures += 1
		print("FAIL: ", reason)


func _initialize() -> void:
	call_deferred("run")


func collect(node: Node, out: Array) -> void:
	for c in node.get_children():
		out.append(c)
		collect(c, out)


func run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	for window_size in [Vector2i(375, 667), Vector2i(414, 896)]:
		for large in [false, true]:
			# Disable stretch so the canvas equals the real phone width.
			root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
			root.size = window_size
			var game = load("res://main.tscn").instantiate()
			root.add_child(game)
			game.large = large
			game.apply_size()
			await process_frame
			await process_frame
			var tag := "%dx%d large=%s" % [window_size.x, window_size.y, str(large)]
			var vw: float = game.get_viewport().get_visible_rect().size.x
			check(absf(vw - float(window_size.x)) < 1.0, "%s: visible width %s does not match window" % [tag, str(vw)])
			var nodes: Array = []
			collect(game, nodes)
			for n in nodes:
				if not (n is Control) or not n.is_visible_in_tree():
					continue
				var r: Rect2 = n.get_global_rect()
				if r.size.x > 0.0 and r.end.x > vw + 1.0:
					check(false, "%s: %s overflows horizontally (right %.1f > %.1f)" % [tag, n.name, r.end.x, vw])
				if n is Label or n is Button:
					var fs: int = n.get_theme_font_size("font_size")
					check(fs >= 16, "%s: %s font size %d below 16" % [tag, n.name, fs])
				if n is Button:
					check(n.size.y >= 48.0, "%s: button %s height %.1f below 48" % [tag, n.name, n.size.y])
			game.queue_free()
			await process_frame
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	print("Twin Target text size failures: ", failures)
	quit(1 if failures else 0)
