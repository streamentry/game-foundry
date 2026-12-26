extends SceneTree
## The menu holds every control the brief names, exactly one ReduceMotionToggle, the store links
## open the right addresses, and the look switches change the palette. Prints checks=N failures=M.

const Save = preload("res://scripts/save.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")

const REQUIRED := ["NewGame", "Level_gentle", "Level_steady", "Level_sharp", "TwoPlayers",
	"Head_0", "Head_2", "Head_3", "Head_4", "OneTapToggle", "BreathsToggle", "ReduceMotionToggle",
	"Look_auto", "Look_day", "Look_dusk", "LanguageButton", "BackupCopy", "BackupRestore",
	"PrivacyButton", "SupportButton", "MillPositions", "CloseButton"]

var checks := 0
var failures := 0
var opened: Array = []


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _run() -> void:
	Save.write(Save.defaults())
	Display.clear_saved()
	root.size = Vector2i(390, 844)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in 6:
		await process_frame
	scene.instant = true
	scene.sheets.open_url = func(address: String) -> void: opened.append(address)
	scene.sheets.open_menu()
	for i in 4:
		await process_frame
	var menu: Node = scene.sheet_layer.find_child("MenuSheet", true, false)
	expect(menu != null, "the menu opens")
	for n in REQUIRED:
		expect(menu.find_child(n, true, false) != null, "menu has %s" % n)
	expect(scene.sheet_layer.find_children("ReduceMotionToggle", "", true, false).size() == 1, "exactly one ReduceMotionToggle")
	(menu.find_child("PrivacyButton", true, false) as Button).pressed.emit()
	(menu.find_child("SupportButton", true, false) as Button).pressed.emit()
	expect(opened == [Palette.PRIVACY_URL, Palette.SUPPORT_URL], "the store links open the privacy policy and support")
	(menu.find_child("Look_dusk", true, false) as Button).pressed.emit()
	for i in 4:
		await process_frame
	expect(scene.data["look"] == "dusk" and scene.pal == Palette.DUSK, "Dusk switches the look")
	(scene.sheet_layer.find_child("MenuSheet", true, false).find_child("Look_day", true, false) as Button).pressed.emit()
	for i in 4:
		await process_frame
	expect(scene.data["look"] == "day" and scene.pal == Palette.DAY, "Day switches back")
	scene.queue_free()
	Save.write(Save.defaults())
	print("menu checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
