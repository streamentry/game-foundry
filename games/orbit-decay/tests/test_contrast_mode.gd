extends SceneTree
## High contrast switch: the control is named and large enough, turning it on recolours the
## stat labels and the board, and the setting is saved; turning it off restores the muted labels.
const Progress = preload("res://scripts/progress.gd")
const Main = preload("res://scripts/main.gd")
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _walk(node: Node, out: Array) -> void:
	out.append(node)
	for child in node.get_children():
		_walk(child, out)


func _run() -> void:
	Progress.remove_files()
	var app = load("res://scenes/main.tscn").instantiate()
	root.add_child(app)
	await process_frame
	await process_frame
	var nodes: Array = []
	_walk(app, nodes)
	var contrast: CheckButton = null
	for n in nodes:
		if n is CheckButton and String(n.text) == "High contrast":
			contrast = n
	expect(contrast != null, "the High contrast switch exists")
	expect(not app.high_contrast and not app.board.high_contrast, "high contrast starts off on a fresh save")
	expect(app.debris_label.get_theme_color("font_color") == Main.INK_MUTED, "stat labels are muted when high contrast is off")
	if contrast != null:
		expect(String(contrast.accessibility_name) == "High contrast", "the switch has the accessibility name High contrast")
		expect(contrast.custom_minimum_size.y >= 48.0, "the switch is at least 48 points tall")
		contrast.button_pressed = true
		await process_frame
		expect(app.high_contrast, "turning the switch on sets high_contrast")
		expect(app.board.high_contrast, "turning the switch on sets the board to high contrast")
		expect(app.debris_label.get_theme_color("font_color") == Main.INK, "debris label is full ink when high contrast is on")
		expect(app.fuel_label.get_theme_color("font_color") == Main.INK, "fuel label is full ink when high contrast is on")
		expect(bool(Progress.load_saved()["high_contrast"]), "high contrast on is saved")
		contrast.button_pressed = false
		await process_frame
		expect(not app.high_contrast and not app.board.high_contrast, "turning the switch off clears high contrast")
		expect(app.debris_label.get_theme_color("font_color") == Main.INK_MUTED, "stat labels return to muted when high contrast is off")
		expect(not bool(Progress.load_saved()["high_contrast"]), "high contrast off is saved")
	app.queue_free()
	await process_frame
	Progress.remove_files()
	print("Contrast mode: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
