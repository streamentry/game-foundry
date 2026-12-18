extends SceneTree
## Milestone seals: the marks are reached and earned at every boundary; a win that passes a
## mark shows its seal and line on the deal-cleared sheet once; a new deal clears it; the menu
## lists the earned seals; reduced motion leaves the seal at exact scale 1.0; the seal number
## has at least 4.5:1 contrast on the disc.
const R = preload("res://scripts/rules.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Seal = preload("res://scripts/seal.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("milestones watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://pyramid_v1.json", "user://pyramid_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _luminance(c: Color) -> float:
	var v := [c.r, c.g, c.b]
	for i in 3:
		v[i] = v[i] / 12.92 if v[i] <= 0.03928 else pow((v[i] + 0.055) / 1.055, 2.4)
	return 0.2126 * v[0] + 0.7152 * v[1] + 0.0722 * v[2]


func _contrast(a: Color, b: Color) -> float:
	var la := _luminance(a)
	var lb := _luminance(b)
	return (maxf(la, lb) + 0.05) / (minf(la, lb) + 0.05)


func _seals_in(layer: Node) -> Array:
	var out: Array = []
	for n in get_nodes_in_group("seal"):
		if layer.is_ancestor_of(n):
			out.append(n)
	return out


## Plays deal 9 to its win with the counts set so this win is the given won count.
func _win_at(scene: Node, won_before: int) -> void:
	scene.games_won = won_before
	scene.games_played = won_before
	scene.new_deal(9)
	scene._qa_play(1000)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	# Boundaries.
	expect(Milestones.reached(0, 1) == 1, "the first win earns seal 1")
	expect(Milestones.reached(9, 10) == 10, "the tenth win earns seal 10")
	expect(Milestones.reached(10, 11) == 0, "the eleventh win earns nothing")
	expect(Milestones.reached(249, 250) == 250, "the 250th win earns seal 250")
	expect(Milestones.reached(499, 500) == 500, "the 500th win earns seal 500")
	expect(Milestones.reached(500, 501) == 0, "the 501st win earns nothing")
	expect(Milestones.earned(0).is_empty(), "no seals before a win")
	expect(Milestones.earned(10) == [1, 10], "ten wins earn seals 1 and 10")
	expect(Milestones.earned(500).size() == Milestones.MARKS.size(), "500 wins earn every seal")
	expect(Milestones.line(10) == "Tenth deal won." and Milestones.line(1) == "Your first deal won.", "the seal lines read plainly")
	# The seal number reads on the disc.
	expect(_contrast(Seal.NUMBER, Seal.DISC) >= 4.5, "the seal number has at least 4.5:1 contrast on the disc")
	# The win sheet shows the seal once.
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)
	_win_at(scene, 9)
	expect(scene.last_seal == 10, "the tenth win sets last_seal to 10")
	await _settle(3)
	var line := scene.sheet_layer.find_child("SealLine", true, false) as Label
	expect(line != null and line.text == "Tenth deal won.", "the deal-cleared sheet shows the tenth-deal line")
	expect(_seals_in(scene.sheet_layer).size() == 1, "the deal-cleared sheet shows one seal")
	# A new deal clears it, so it never shows twice.
	scene.new_deal(10)
	expect(scene.last_seal == 0, "a new deal clears last_seal")
	# Animated seal ends at exactly 1.0.
	_win_at(scene, 9)
	await create_timer(0.8).timeout
	var seals := _seals_in(scene.sheet_layer)
	expect(seals.size() == 1 and (seals[0] as Control).scale == Vector2.ONE, "the animated seal settles at exact scale 1.0")
	# Reduced motion: the seal is at exact scale 1.0 after a few frames.
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.new_deal(11)
	scene.sheets.close_sheets()
	_win_at(scene, 9)
	await _settle(4)
	seals = _seals_in(scene.sheet_layer)
	expect(seals.size() == 1 and (seals[0] as Control).scale == Vector2.ONE, "with reduced motion the seal is at exact scale 1.0")
	scene.reduced_motion = false
	scene.motion.reduced_motion = false
	scene.queue_free()
	await _settle(2)
	# The menu lists the earned seals.
	_clean()
	var menu_scene: Node = load("res://scenes/main.tscn").instantiate()
	menu_scene.instant = true
	root.add_child(menu_scene)
	await _settle(5)
	menu_scene.games_won = 10
	menu_scene.games_played = 10
	menu_scene.sheets.open_menu()
	await _settle(3)
	var row := menu_scene.sheet_layer.find_child("SealRow", true, false) as HFlowContainer
	expect(row != null and row.get_child_count() == 2, "the menu shows two seals for ten wins")
	if row != null and row.get_child_count() == 2:
		expect((row.get_child(0) as Control).accessibility_name == "Seal: 1 deal won", "the first menu seal is named")
		expect((row.get_child(1) as Control).accessibility_name == "Seal: 10 deals won", "the second menu seal is named")
	menu_scene.queue_free()
	await _settle(2)
	_clean()
	print("test_milestones: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
