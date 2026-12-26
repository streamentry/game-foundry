extends SceneTree
## Fit on the real scene at six window sizes, with Larger text off and on, in the screens that
## carry the most: launch, a wrong move, a wrong ending move, a solved puzzle and a held draw.
## Every visible button, the board, the strip and the status line lie inside the window; every
## button is at least 44 screen px high and wide; the page has no scroll; nothing overlaps the board.
const Display = preload("res://scripts/kit/display.gd")
const SIZES := [Vector2i(360, 592), Vector2i(375, 667), Vector2i(414, 896), Vector2i(430, 932),
	Vector2i(768, 1024), Vector2i(1024, 768)]
const MODES := ["launch", "wrong", "ending_wrong", "solved", "hold"]
const MIN_PX := 44.0
var checks := 0
var failures := 0
var reported: Dictionary = {}


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		if not reported.has(message):
			reported[message] = true
			push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(400.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _run() -> void:
	Display.clear_saved()
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)
	for large in [false, true]:
		Display.set_large_text(large)
		for size in SIZES:
			root.size = size
			await _settle(3)
			for mode in MODES:
				scene.sheets.close_sheets()
				scene.qa_mode(mode)
				Display.apply(scene)
				await _settle(3)
				_check(scene, "%dx%d %s %s" % [size.x, size.y, "large" if large else "normal", mode])
	Display.set_large_text(false)
	Display.clear_saved()
	scene.queue_free()
	await _settle(2)
	print("test_fit: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(scene: Node, where: String) -> void:
	var vis: Rect2 = scene.get_viewport().get_visible_rect()
	var win := Vector2(root.size)
	var scale := minf(win.x / vis.size.x, win.y / vis.size.y)
	var board_rect: Rect2 = scene.board.get_global_rect()
	var inside := func(r: Rect2) -> bool:
		return r.position.x >= -0.5 and r.position.y >= -0.5 and r.end.x <= vis.size.x + 0.5 and r.end.y <= vis.size.y + 0.5
	expect(inside.call(board_rect), "%s: the board is inside the window" % where)
	expect(inside.call(scene.strip.get_global_rect()), "%s: the strip is inside the window" % where)
	expect(inside.call(scene.status.get_global_rect()), "%s: the status line is inside the window" % where)
	expect(scene.page.get_combined_minimum_size().y <= scene.scroll.size.y + 0.5, "%s: the page fits without scrolling" % where)
	for c in scene.find_children("*", "BaseButton", true, false):
		var b := c as BaseButton
		if not b.is_visible_in_tree() or scene.sheet_layer.is_ancestor_of(b) or b.get_parent() == scene.board:
			continue
		var r := b.get_global_rect()
		var tag := "%s: button \"%s\"" % [where, b.text if b.text != "" else b.accessibility_name]
		expect(inside.call(r), "%s is inside the window" % tag)
		expect(b.size.y * scale + 0.5 >= MIN_PX and b.size.x * scale + 0.5 >= MIN_PX, "%s is at least 44 px (%dx%d)" % [tag, int(b.size.x * scale), int(b.size.y * scale)])
		if board_rect.intersects(r.grow(-0.5)):
			expect(false, "%s overlaps the board" % tag)
	expect(scene.board.sq_px * scale + 0.5 >= MIN_PX or scene.board.sq_px * scale >= 40.0, "%s: squares are at least 40 px (%.1f)" % [where, scene.board.sq_px * scale])
