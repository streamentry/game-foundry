extends SceneTree
## The play screen fits every window without scrolling: small phones, an iPhone app in an iPad window,
## tall phones and tablets, the first and the longest ladder, Larger text on and off. Sizes are points.
const Display = preload("res://scripts/display.gd")
const Factory = preload("res://scripts/level_factory.gd")
const SIZES := [Vector2i(360, 592), Vector2i(375, 600), Vector2i(375, 667), Vector2i(390, 763), Vector2i(414, 896), Vector2i(768, 1024)]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(80.0).timeout.connect(func() -> void:
		push_error("FAIL: fit watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Display.clear_saved()


func _run() -> void:
	_clean()
	for size: Vector2i in SIZES:
		root.size = size
		for large in [false, true]:
			Display.large_text = large
			var app: Control = load("res://scenes/main.tscn").instantiate()
			root.add_child(app)
			app._set_reduced_motion(true, false)
			for mode in ["launch", "full", "hint", "solved"]:
				if mode != "launch":
					app.qa_mode(mode)
				for i in 4:
					await process_frame
				_check(app, "%dx%d%s %s" % [size.x, size.y, " large" if large else "", mode], root.get_visible_rect().size)
			app.queue_free()
			await process_frame
	_clean()
	print("fit checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check(app: Control, where: String, window: Vector2) -> void:
	var points := root.size.x / window.x
	var screen := Rect2(Vector2.ZERO, window).grow(0.5)
	var ladder: Control = app.ladder
	var rows: Array = [ladder.goal_board, ladder.current_row]
	var steps: Array = ladder.planks.duplicate()
	steps.reverse()
	rows.append_array(steps)
	for i in rows.size():
		var box: Rect2 = rows[i].get_global_rect()
		expect(ladder.get_global_rect().grow(1.0).encloses(box), "%s: row %d lies inside the ladder %s in %s" % [where, i, box, ladder.get_global_rect()])
		if i > 0:
			expect(rows[i - 1].get_global_rect().end.y <= box.position.y + 0.5, "%s: row %d does not cover the one above" % [where, i])
	for tile: Control in ladder.tiles:
		_target(tile, where, screen, points)
	_target(app.menu_button, where, screen, points)
	_target(app.help_button, where, screen, points)
	expect(app.menu_button.get_global_rect().end.y <= ladder.global_position.y + 0.5, "%s: the header clears the ladder" % where)
	if app.solved_box.visible:
		_target(app.onward_button, where, screen, points)
		_target(app.again_button, where, screen, points)
		expect(app.solved_box.global_position.y >= ladder.get_global_rect().end.y, "%s: the result stands under the ladder" % where)
		expect(app.route_label.get_line_count() <= 3, "%s: the route stays short" % where)
		return
	var tools: Array = [app.undo_button, app.climb_button, app.hint_button]
	for tool: Control in tools:
		_target(tool, where, screen, points)
	expect(tools[0].get_global_rect().end.x <= tools[1].position.x and tools[1].get_global_rect().end.x <= tools[2].position.x, "%s: tools stand side by side" % where)
	var status: Label = app.status_label
	expect(status.get_minimum_size().y <= status.size.y + 0.5, "%s: the line under the ladder is whole (%d of %d)" % [where, status.get_minimum_size().y, status.size.y])
	var hub: Rect2 = app.climb_button.get_global_rect()
	for item: Button in app.wheel._buttons:
		if not item.visible:
			continue
		var spot := item.get_global_rect()
		_target(item, where, screen, points)
		expect(spot.position.y >= status.get_global_rect().end.y - 6.0, "%s: letter %s stands under the line" % [where, item.text])
		expect(spot.get_center().distance_to(hub.get_center()) >= spot.size.x / 2.0 + hub.size.x / 2.0, "%s: letter %s clears Climb" % [where, item.text])
		for tool: Control in [tools[0], tools[2]]:
			expect(not tool.get_global_rect().grow(-3.0).intersects(spot.grow(-6.0)), "%s: letter %s clears %s" % [where, item.text, tool.text])


func _target(item: Control, where: String, screen: Rect2, points: float) -> void:
	var box := item.get_global_rect()
	var name_of: String = item.get("text")
	expect(screen.encloses(box), "%s: '%s' is on the screen %s" % [where, name_of, box])
	expect(minf(box.size.x, box.size.y) * points >= 43.0, "%s: '%s' is a full target (%.1f x %.1f pt)" % [where, name_of, box.size.x * points, box.size.y * points])
