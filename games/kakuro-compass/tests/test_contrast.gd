extends SceneTree
## Contrast (QA checklist U4, X4): every visible text control in the real scene
## reaches 4.5:1 against the surface behind it (3:1 for text 24 px and larger),
## and 7:1 with the High contrast setting on. The background is the nearest
## opaque StyleBoxFlat / ColorRect / gradient behind the text.
const Display = preload("res://scripts/display.gd")
const Main = preload("res://scripts/main.gd")
const NORMAL := 4.5
const LARGE := 3.0
const HIGH := 7.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(20.0)
	watchdog.timeout.connect(func() -> void:
		push_error("contrast test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(6):
		await process_frame
	var low := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(low.is_empty(), "text contrast >= %.1f:1 (large %.1f:1); low: %s" % [NORMAL, LARGE, "; ".join(low)])
	Display.set_high_contrast(true)
	Display.apply(scene)
	await process_frame
	var high := Display.contrast_failures(scene, HIGH, HIGH)
	expect(high.is_empty(), "High contrast reaches %.1f:1; low: %s" % [HIGH, "; ".join(high)])
	# The game's own high-contrast palette: every text pair it sets reaches 7:1.
	var pairs := [
		["muted ink on PAPER", Main.INK_MUTED_HC, Main.PAPER],
		["muted ink on SURFACE", Main.INK_MUTED_HC, Main.SURFACE],
		["muted ink on SURFACE_ALT", Main.INK_MUTED_HC, Main.SURFACE_ALT],
		["muted ink on PEER", Main.INK_MUTED_HC, Main.PEER],
		["ink on SURFACE", Main.INK, Main.SURFACE],
		["ink on SURFACE_ALT", Main.INK, Main.SURFACE_ALT],
		["ink on PEER", Main.INK, Main.PEER],
		["ink on SELECTED", Main.INK, Main.SELECTED],
		["clue sums on CLUE", Main.CLUE_INK_HC, Main.CLUE],
		["clue sums on BOARD_FRAME", Main.CLUE_INK_HC, Main.BOARD_FRAME],
		["error on PAPER", Main.ERROR_HC, Main.PAPER],
		["error on SURFACE", Main.ERROR_HC, Main.SURFACE],
		["success on PAPER", Main.SUCCESS_HC, Main.PAPER],
		["success on SURFACE", Main.SUCCESS_HC, Main.SURFACE],
	]
	for pair in pairs:
		var ratio := Display.ratio(pair[1], pair[2])
		print("high contrast %s: %.2f:1" % [pair[0], ratio])
		expect(ratio >= HIGH, "game high-contrast pair %s is %.2f:1, need %.1f:1" % [pair[0], ratio, HIGH])
	# Switching the setting on restyles the game's own ink and marks, and off restores them.
	scene._refresh()
	await process_frame
	expect(scene._muted() == Main.INK_MUTED_HC and scene._clue_ink() == Main.CLUE_INK_HC,
		"game palette switches to the high-contrast inks")
	var selected_cell: Button = scene.cells[scene.selected]
	expect(selected_cell.get_theme_stylebox("normal").border_width_left == 4,
		"the selected square has a 4 px border in High contrast")
	var high_game := Display.contrast_failures(scene, HIGH, HIGH)
	expect(high_game.is_empty(), "game text reaches %.1f:1 after restyle; low: %s" % [HIGH, "; ".join(high_game)])
	Display.set_high_contrast(false)
	Display.apply(scene)
	scene._refresh()
	await process_frame
	expect(scene._muted() == Main.INK_MUTED and scene._clue_ink() == Main.CLUE_INK,
		"game palette returns to the design inks when High contrast is off")
	expect(scene.cells[scene.selected].get_theme_stylebox("normal").border_width_left == 3,
		"the selected square returns to a 3 px border when High contrast is off")
	var restored := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(restored.size() == low.size(), "turning High contrast off restores the design colours")
	scene.queue_free()
	await process_frame
	Display.clear_saved()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
