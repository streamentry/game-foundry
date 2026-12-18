extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Fit: on the first and the last (largest) board, at 375 x 667 and 414 x 896 in real canvas units
## (stretch off so the window is the canvas), no visible control passes any screen edge, the page
## needs no scrolling, and every square is at least 44 px (the touch target floor).
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(375, 667), Vector2i(414, 896), Vector2i(390, 844)]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("board fit watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Display.clear_saved()
	for p in ["user://mine_sweep_v1.json", "user://mine_sweep_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	root.content_scale_mode = Window.CONTENT_SCALE_MODE_DISABLED
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 5:
		await process_frame
	for size in SIZES:
		root.size = size
		for lv in [0, 1, 2]:
			for mode in ["fresh", "mid"]:
				scene.qa_reset(7, lv)
				if mode == "mid":
					scene.qa_play_moves(5)
					scene.qa_flag_proven(2)
				for i in 4:
					await process_frame
				var view: Rect2 = Rect2(Vector2.ZERO, scene.get_viewport().get_visible_rect().size)
				var label := "%dx%d level %d %s" % [size.x, size.y, lv, mode]
				var out: Array[String] = []
				for node in scene.find_children("*", "Control", true, false):
					var c := node as Control
					if not c.is_visible_in_tree() or c.size.x <= 0.0 or c is ScrollBar or scene.sheet_layer.is_ancestor_of(c):
						continue
					if c == scene.scroll or c.get_parent() == scene or c == scene.margin:
						continue
					var r := c.get_global_rect()
					if r.position.x < -0.5 or r.position.y < -0.5 or r.end.x > view.size.x + 0.5 or r.end.y > view.size.y + 0.5:
						out.append("%s %s %s" % [c.get_class(), c.name, r])
				expect(out.is_empty(), "%s: every control inside the screen; %s" % [label, ", ".join(out.slice(0, 4))])
				expect(not scene.scroll.get_v_scroll_bar().visible and not scene.scroll.get_h_scroll_bar().visible, "%s: no scrolling needed" % label)
				var small := 0
				for cell in scene.board.cells:
					if cell.size.x < 43.9 or cell.size.y < 43.9:
						small += 1
				expect(small == 0, "%s: all %d squares are at least 44 px (cell %d)" % [label, scene.board.cells.size(), int(scene.board.cs)])
	scene.queue_free()
	await process_frame
	print("board fit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
