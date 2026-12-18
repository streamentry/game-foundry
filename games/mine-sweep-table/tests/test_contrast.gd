extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Contrast (QA checklist U4, X4): every visible text control in the real scene reaches 4.5:1
## against the surface behind it (3:1 for text 24 px and larger), and 7:1 with the High contrast
## setting on, on the play screen and on every sheet. The palette's drawn marks are checked
## against the surfaces they sit on: digits 4.5:1 on the opened square, icons 3:1.
const Display = preload("res://scripts/kit/display.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Pal = preload("res://scripts/palette.gd")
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
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(40.0)
	watchdog.timeout.connect(func() -> void:
		push_error("contrast test watchdog")
		quit(1))
	call_deferred("_run")


func _check_screen(scene: Node, label: String) -> void:
	var low := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(low.is_empty(), "%s: text contrast >= %.1f:1 (large %.1f:1); low: %s" % [label, NORMAL, LARGE, "; ".join(low)])
	Display.set_high_contrast(true)
	Display.apply(scene)
	var high := Display.contrast_failures(scene, HIGH, HIGH)
	expect(high.is_empty(), "%s: High contrast reaches %.1f:1; low: %s" % [label, HIGH, "; ".join(high)])
	Display.set_high_contrast(false)
	Display.apply(scene)
	var restored := Display.contrast_failures(scene, NORMAL, LARGE)
	expect(restored.size() == low.size(), "%s: turning High contrast off restores the design colours" % label)


func _palette() -> void:
	for n in range(1, 9):
		var r := Look.contrast(Pal.NUMBER_INK[n], Pal.DUG)
		expect(r >= NORMAL, "digit %d on the opened square %.2f:1" % [n, r])
	expect(Look.contrast(Pal.INK, Pal.PAPER) >= 7.0, "ink on a hidden tile")
	expect(Look.contrast(Pal.INK, Pal.PAGE) >= 7.0, "ink on the page")
	expect(Look.contrast(Pal.SOFT_INK, Pal.PAGE) >= NORMAL, "soft ink on the page")
	expect(Look.contrast(Pal.SOFT_INK, Pal.PAPER_LIGHT) >= NORMAL, "soft ink on a sheet")
	expect(Look.contrast(Pal.PAPER_LIGHT, Pal.PERSIMMON_DEEP) >= NORMAL, "paper on the persimmon button")
	expect(Look.contrast(Pal.PERSIMMON, Pal.PAPER) >= LARGE, "persimmon icons on a toolbar key")
	expect(Look.contrast(Pal.PERSIMMON, Pal.PAPER) >= LARGE, "persimmon flag on a tile")
	expect(Look.contrast(Pal.PERSIMMON, Pal.DUG) >= 2.2, "persimmon mine core on the opened square (%.2f)" % Look.contrast(Pal.PERSIMMON, Pal.DUG))
	expect(Look.contrast(Pal.INK, Pal.DUG) >= 7.0, "mine body on the opened square")
	expect(Look.contrast(Pal.TILE_EDGE, Pal.DUG) >= 1.5 and Look.contrast(Pal.PAPER, Pal.DUG) >= 1.3, "a tile reads apart from the board")


func _run() -> void:
	Display.clear_saved()
	for p in ["user://mine_sweep_v1.json", "user://mine_sweep_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	_palette()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in range(6):
		await process_frame
	_check_screen(scene, "play screen")
	scene.qa_mode("flagmode")
	await process_frame
	_check_screen(scene, "Flag mode")
	scene.sheets.open_help()
	await process_frame
	_check_screen(scene, "help sheet")
	scene.sheets.open_menu()
	await process_frame
	_check_screen(scene, "menu")
	scene.qa_mode("lose")
	await process_frame
	await process_frame
	scene.sheets.show_end()
	await process_frame
	_check_screen(scene, "lost sheet")
	scene.qa_mode("win")
	await process_frame
	scene.sheets.show_end()
	await process_frame
	_check_screen(scene, "won sheet")
	scene.queue_free()
	await process_frame
	Display.clear_saved()
	print("contrast checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
