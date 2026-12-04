extends SceneTree
## Line marks gate: a balanced line says so in its name and draws a check tick in its
## "=" cell (state is not colour-only), an open line keeps the plain name, and a wrong
## line shows the ≠ mark after a check. Overlay draws run without errors.
const R = preload("res://scripts/rules.gd")
const SCENE := "res://scenes/main.tscn"
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _spawn() -> Node:
	var scene: Node = load(SCENE).instantiate()
	root.add_child(scene)
	return scene


func _run() -> void:
	if FileAccess.file_exists("user://playtest_v1.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))

	# Fill every blank in row 0 with its solution, so that line balances.
	var scene := _spawn()
	await _settle(4)
	scene.qa_reset(3)
	await _settle(3)
	for b in scene.assign.size():
		var cell: Vector2i = scene._blank_cell(b)
		if cell.x != 0 or scene.assign[b] >= 0:
			continue
		scene.tap_cell(cell.x, cell.y)
		scene.tap_tile(scene._tile_for_value(scene._solution_at(cell)))
	await _settle(3)

	var states: Array = scene._states()
	var ok_e := states.find("ok")
	var open_e := states.find("open")
	expect(ok_e >= 0, "a filled row 0 gives at least one balanced line")
	expect(open_e >= 0, "at least one line is still open")
	if ok_e >= 0:
		var lab: Label = scene.grid.eq_labels[ok_e]
		expect(lab != null and lab.text == "=", "balanced line keeps the = glyph")
		expect(lab != null and lab.accessibility_name.contains("balances"),
			"balanced line is named as balancing")
	if open_e >= 0:
		var lab_open: Label = scene.grid.eq_labels[open_e]
		expect(lab_open != null and lab_open.accessibility_name == "equals",
			"open line keeps the plain equals name")
	# The check tick is drawn in the overlay: a redraw with a balanced line must not fail.
	scene.grid.overlay.queue_redraw()
	await _settle(3)
	scene.queue_free()
	await _settle(2)

	# A full page with wrong lines, checked, shows the ≠ mark on each wrong line.
	var wrong := _spawn()
	await _settle(3)
	wrong.qa_mode("wrong")
	await _settle(3)
	wrong.check_page()
	await _settle(3)
	var wrong_lines: Array = R.check(wrong.puzzle, wrong._placed())["wrong_equations"]
	expect(wrong_lines.size() >= 1, "wrong page has at least one unbalanced line")
	for e in wrong_lines:
		var lab: Label = wrong.grid.eq_labels[e]
		expect(lab != null and lab.text == "≠", "checked wrong line shows the ≠ mark")
	wrong.queue_free()
	await _settle(2)

	# Leave no save behind: test_scene expects a first launch.
	if FileAccess.file_exists("user://playtest_v1.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	print("line marks checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
