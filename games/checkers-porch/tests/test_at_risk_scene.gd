extends SceneTree
## Scene behaviour of the "Show pieces at risk" setting: default off, marks on a staged
## position, persists across a fresh scene, and an old save without the key loads it off.
const R = preload("res://scripts/rules.gd")
const Save = preload("res://scripts/save.gd")
const MAIN := "res://scenes/main.tscn"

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
		push_error("at-risk scene test watchdog")
		quit(1))
	call_deferred("_run")


func _spawn() -> Node:
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	return scene


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _free(scene: Node) -> void:
	scene.queue_free()
	await _settle(2)


func _any_at_risk(scene: Node) -> bool:
	for p in scene.board_view.pieces:
		if p.at_risk:
			return true
	return false


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	var scene := _spawn()
	await _settle(4)
	expect(scene.show_risk == false, "show_risk is off by default")
	expect(not _any_at_risk(scene), "no piece is marked at risk by default")
	scene.qa_reset(1)

	# Staged: dark men on 21 and 31, a light man on 17 that can jump 21 (landing 24).
	scene._stage({17: -1, 21: 1, 31: 1}, R.DARK)
	expect(not _any_at_risk(scene), "the staged position marks nothing while the switch is off")

	scene.set_show_risk(true)
	expect(scene.board_view.pieces[21].at_risk, "after the switch, the threatened dark man is marked")
	expect(not scene.board_view.pieces[31].at_risk, "a dark man that is not threatened is not marked")
	expect(scene.board_view.button(21).accessibility_name.contains("at risk"),
		"the threatened piece's accessibility name says at risk")
	expect(not scene.board_view.button(31).accessibility_name.contains("at risk"),
		"the safe piece's accessibility name does not say at risk")

	# Persisted: a fresh scene resumes with the switch on and the mark in place.
	await _free(scene)
	scene = _spawn()
	await _settle(4)
	expect(scene.show_risk == true, "show_risk reloads as true from the save")
	expect(scene.board_view.pieces[21].at_risk, "the reloaded game still marks the threatened piece")
	await _free(scene)

	# An old save without the key loads with the switch off.
	var old_state: Dictionary = Save.read()
	old_state.erase("show_risk")
	Save.write(old_state)
	scene = _spawn()
	await _settle(4)
	expect(scene.show_risk == false, "an old save without show_risk loads with it off")
	expect(not _any_at_risk(scene), "an old save shows no at-risk marks")
	await _free(scene)

	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("at_risk scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
