extends SceneTree
## Fit: at 375x667 and 414x896 every visible control (the whole board, the dice, the
## buttons, the status line) sits inside the screen on the first board, mid-game with four
## dice, a picked-up checker, and the final bear-off board. Every point is at least 44 wide
## and tall, every visible enabled button at least 44 x 44, and the page never needs to scroll.
const SIZES := [Vector2i(375, 667), Vector2i(414, 896)]
const MIN_PT := 44.0
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(90.0)
	watchdog.timeout.connect(func() -> void:
		push_error("fit watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://backgammon_v1.json", "user://backgammon_v1.json.tmp", "user://display.json"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


func _audit(scene: Node, label: String) -> void:
	var vis: Vector2 = scene.get_viewport().get_visible_rect().size
	var out: Array[String] = []
	var small: Array[String] = []
	for node in scene.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0.0 or c is ScrollBar or scene.fx_layer.is_ancestor_of(c) or scene.sheet_layer.is_ancestor_of(c):
			continue
		var r := c.get_global_rect()
		if c.name == "Playtest" or (c is ColorRect or c is TextureRect or c is ScrollContainer or c is MarginContainer):
			continue
		if r.position.x < -1.0 or r.position.y < -1.0 or r.end.x > vis.x + 1.0 or r.end.y > vis.y + 1.0:
			out.append("%s %s %s" % [c.get_class(), c.name, r])
		if c is BaseButton and not (c as BaseButton).disabled and c.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			if r.size.x + 0.5 < MIN_PT or r.size.y + 0.5 < MIN_PT:
				small.append("%s \"%s\" %dx%d" % [c.name, str(c.get("text")), int(r.size.x), int(r.size.y)])
	expect(out.is_empty(), "%s: every control is inside the screen: %s" % [label, ", ".join(out.slice(0, 6))])
	expect(small.is_empty(), "%s: touch targets are at least 44 x 44: %s" % [label, ", ".join(small)])
	for p in range(1, 25):
		var cs: Vector2 = scene.board.cells[p].size
		expect(cs.x >= MIN_PT and cs.y >= MIN_PT - 0.01, "%s: point %d is at least 44 wide and tall (%dx%d)" % [label, p, int(cs.x), int(cs.y)])
	var page_h: float = scene.margin.size.y
	var view_h: float = scene.scroll.size.y
	expect(page_h <= view_h + 1.0, "%s: the page needs no scrolling (page %d, view %d)" % [label, int(page_h), int(view_h)])
	expect(scene.status.get_line_count() == 1, "%s: the status is one line" % label)


func _run() -> void:
	for size in SIZES:
		_clean()
		root.size = size
		var scene: Node = load("res://scenes/main.tscn").instantiate()
		root.add_child(scene)
		await _settle(6)
		var tag := "%dx%d" % [size.x, size.y]
		scene.qa_mode("launch")
		await _settle(3)
		_audit(scene, tag + " first board")
		scene.auto_move = false
		var found := false
		for n in range(1, 500):
			scene.qa_reset(n)
			if scene.my_turn() and (scene.st["left"] as Array).size() == 4 and scene.legal_cache.size() >= 2:
				found = true
				break
		expect(found, tag + ": found a doubles roll")
		await _settle(3)
		_audit(scene, tag + " four dice")
		scene.tap_point(scene.legal_cache[0]["from"])
		await _settle(2)
		_audit(scene, tag + " a picked-up checker with lit points")
		scene.hint()
		await _settle(2)
		_audit(scene, tag + " hint")
		scene.qa_mode("mid")
		await _settle(3)
		_audit(scene, tag + " mid-game")
		scene.qa_mode("win")
		await _settle(3)
		scene.sheets.close_sheets()
		_audit(scene, tag + " final board")
		scene.queue_free()
		await _settle(2)
	_clean()
	print("fit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
