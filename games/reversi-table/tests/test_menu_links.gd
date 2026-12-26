extends SceneTree
## The menu's store links on the real scene: a Privacy policy and a Support button sit under the
## "How to play" part, each at least 48 px high with a name; pressing one opens its https address
## through the menu's replaceable opener (captured here, so no browser opens) and the menu stays open.
const Save = preload("res://scripts/save.gd")
const MAIN := "res://scenes/main.tscn"
const PRIVACY := "https://runlumi.app/games/privacy/"
const SUPPORT := "https://runlumi.app/games/reversi-table/"
const MIN_PT := 48.0

var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("menu links watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _sheet_open(scene: Node) -> bool:
	return scene.sheet_layer.get_child_count() > 0


func _link_button(scene: Node, node_name: String) -> Button:
	return scene.sheet_layer.find_child(node_name, true, false) as Button


func _check_link(scene: Node, node_name: String, address: String, captured: Array) -> void:
	var b := _link_button(scene, node_name)
	expect(b != null, "the menu has a %s button" % node_name)
	if b == null:
		return
	expect(b.is_visible_in_tree(), "%s is visible" % node_name)
	expect(b.size.y >= MIN_PT, "%s is at least 48 pt high (%d)" % [node_name, int(b.size.y)])
	expect(b.text.strip_edges() != "", "%s has text" % node_name)
	captured.clear()
	b.pressed.emit()
	await _settle(2)
	expect(captured == [address], "%s opens %s (got %s)" % [node_name, address, str(captured)])
	expect(_sheet_open(scene) and _link_button(scene, node_name) != null, "the menu stays open after %s" % node_name)


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.qa_reset(1)
	await _settle(2)

	scene.sheets.open_menu(false)
	await _settle(3)
	expect(_sheet_open(scene), "the menu opens")

	var captured: Array = []
	scene.sheets.open_url = func(address: String) -> void:
		captured.append(address)

	await _check_link(scene, "PrivacyButton", PRIVACY, captured)
	await _check_link(scene, "SupportButton", SUPPORT, captured)

	scene.sheets.close_all()
	await _settle(2)
	scene.queue_free()
	await _settle(2)
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("menu links checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
