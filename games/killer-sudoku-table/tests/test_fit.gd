extends SceneTree
## Fit: on the first and the last (largest-cage) journey board at 375x667 and 414x896, with
## Larger text off and on, no visible control passes the screen edge and every number-pad key
## and tool is at least 44 pt, with a board big enough to tap (cells of 38 pt or more at 375).
const Display = preload("res://scripts/kit/display.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.size = Vector2i(375, 667)
	root.add_child(scene)
	await _settle(6)
	for n in [1, 36]:
		scene.goto_board(n)
		for large in [false, true]:
			Display.set_large_text(large)
			Display.apply(scene)
			for size in [Vector2i(375, 667), Vector2i(414, 896)]:
				root.size = size
				await _settle(4)
				var vp: Vector2 = scene.get_viewport().get_visible_rect().size
				var label := "board %d at %dx%d%s" % [n, size.x, size.y, " large text" if large else ""]
				var out: Array[String] = []
				var small: Array[String] = []
				for node in scene.find_children("*", "Control", true, false):
					var c := node as Control
					if not c.is_visible_in_tree() or c.size.x <= 0.0 or scene.sheet_layer.is_ancestor_of(c) or c is ScrollBar:
						continue
					var r := c.get_global_rect()
					if r.end.x > vp.x + 1.0 or r.end.y > vp.y + 1.0 or r.position.x < -1.0 or r.position.y < -1.0:
						out.append("%s %s %s" % [c.get_class(), c.name, r])
					if c is BaseButton and not (c as BaseButton).disabled and (r.size.x + 0.5 < 44.0 or r.size.y + 0.5 < 44.0):
						small.append("%s %s %s" % [c.get_class(), c.name, r.size])
				expect(out.is_empty(), "%s: nothing past the screen edge: %s" % [label, ", ".join(out.slice(0, 4))])
				expect(small.is_empty(), "%s: every button is 44 pt or more: %s" % [label, ", ".join(small.slice(0, 4))])
				if size.x == 375:
					var cell: float = scene.board.size.x / 9.0
					expect(cell >= 38.0, "%s: board cells are %.1f pt" % [label, cell])
				expect(scene.board.get_global_rect().end.y <= vp.y, "%s: the board is fully on screen" % label)
	Display.set_large_text(false)
	Display.apply(scene)
	scene.queue_free()
	await _settle(2)
	Display.clear_saved()
	print("fit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
