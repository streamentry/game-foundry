extends SceneTree
## Pair marks on the real scene: after a card is picked, every other free card that makes 13
## with it gets a dashed mark (a shape, with the notch) and says so to screen readers. Marks
## never block taps, follow the Show pairs switch (saved, old saves load on), and show at once
## with reduced motion. The help sheet has a key row for the mark.
const R = preload("res://scripts/rules.gd")
const MARK_SUFFIX := ", pairs with it"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(280.0)
	watchdog.timeout.connect(func() -> void:
		push_error("pair marks watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://pyramid_v1.json", "user://pyramid_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _mk(pyr: Dictionary, stock: Array = [], waste: Array = [], passes: int = 3) -> Dictionary:
	var slots: Array = []
	for i in R.PYR:
		slots.append(pyr.get(i, -1))
	return {"pyr": slots, "stock": stock, "waste": waste, "passes": passes}


func _put(scene: Node, state: Dictionary) -> void:
	scene.st = state
	scene.done = false
	scene.undo_stack.clear()
	scene.sel = -1
	scene.note = ""
	scene.hint_move = {}
	scene.render()


## Every pair-mark node that is a child of the board (queued-free marks are not in the group).
func _marks(scene: Node) -> Array:
	var out: Array = []
	for node in scene.board.root.get_children():
		if node.is_in_group("pair_mark"):
			out.append(node)
	return out


func _load_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


func _open_menu_switch(scene: Node, node_name: String) -> CheckButton:
	scene.sheets.open_menu()
	for node in scene.sheet_layer.find_children(node_name, "CheckButton", true, false):
		return node as CheckButton
	return null


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _load_scene()
	await _settle(5)

	# 300 random reachable positions: pair_locs() matches a brute-force list, and the board shows
	# exactly that many marks.
	var rng := RandomNumberGenerator.new()
	rng.seed = 5
	var random_ok := true
	var random_detail := ""
	var with_sel := 0
	for _i in 300:
		scene.new_deal(2 + rng.randi() % 30)
		for _k in rng.randi() % 26:
			var legal: Array = R.legal_moves(scene.st)
			if legal.is_empty():
				break
			scene._try(legal[rng.randi() % legal.size()], -1)
		var candidates: Array = []
		for loc in R.exposed_locs(scene.st):
			if not R.can_king(scene.st, loc):
				candidates.append(loc)
		scene.sel = candidates[rng.randi() % candidates.size()] if not candidates.is_empty() else -1
		scene.render()
		await _settle(2)
		var got: Array = scene.pair_locs()
		got.sort()
		var want: Array = []
		if scene.sel >= 0 and not scene.done:
			with_sel += 1
			for loc in R.exposed_locs(scene.st):
				if loc != scene.sel and R.can_pair(scene.st, scene.sel, loc):
					want.append(loc)
		want.sort()
		var marks := _marks(scene).size()
		if got != want or marks != want.size() or got.has(scene.sel):
			random_ok = false
			random_detail = "sel=%d got=%s want=%s marks=%d" % [scene.sel, str(got), str(want), marks]
			break
		for loc in got:
			if not scene.face(R.card_at(scene.st, loc)).accessibility_name.ends_with(MARK_SUFFIX):
				random_ok = false
				random_detail = "marked card lacks the suffix at loc %d" % loc
	expect(random_ok, "300 random positions: marks match the brute-force list (%s)" % random_detail)
	expect(with_sel >= 150, "most random positions have a selected card (%d)" % with_sel)

	# Crafted table: 6 of clubs (21) picked, 7 of diamonds (22) makes 13, the ace (27) does not.
	scene.new_deal(9)
	_put(scene, _mk({21: 5, 22: 6, 27: 1}, [30], []))
	scene.tap_card(5)
	await _settle(2)
	expect(scene.sel == 21 and scene.pair_locs() == [22], "picking a card marks the one card that makes 13")
	expect(_marks(scene).size() == 1, "one mark is on the board")
	expect(scene.face(6).accessibility_name.ends_with(MARK_SUFFIX), "the 7 says it pairs with the selected card")
	expect(not scene.face(5).accessibility_name.ends_with(MARK_SUFFIX), "the selected card itself is never marked")
	expect(not scene.face(1).accessibility_name.ends_with(MARK_SUFFIX), "a card that does not make 13 is not marked")
	expect(_marks(scene)[0].mouse_filter == Control.MOUSE_FILTER_IGNORE, "a mark never blocks taps")
	# Deselect clears the marks and the suffix.
	scene.tap_card(5)
	await _settle(2)
	expect(scene.sel < 0 and scene.pair_locs().is_empty() and _marks(scene).is_empty(), "deselecting clears the marks")
	expect(not scene.face(6).accessibility_name.ends_with(MARK_SUFFIX), "deselecting clears the card names")

	# Reduced motion: the mark ends at exactly alpha 1.0.
	scene.reduced_motion = true
	scene.motion.reduced_motion = true
	scene.tap_card(5)
	await _settle(2)
	var mk_list := _marks(scene)
	expect(mk_list.size() == 1 and mk_list[0].modulate.a == 1.0, "with reduced motion the mark is fully shown at once")
	scene.reduced_motion = false
	scene.motion.reduced_motion = false

	# Show pairs off: no marks and no names.
	scene.show_pairs = false
	scene.render()
	await _settle(2)
	expect(scene.pair_locs().is_empty() and _marks(scene).is_empty(), "Show pairs off gives no marks")
	expect(not scene.face(6).accessibility_name.ends_with(MARK_SUFFIX), "Show pairs off gives no card names")
	scene.show_pairs = true
	scene.render()
	await _settle(2)
	expect(_marks(scene).size() == 1, "Show pairs on brings the mark back")

	# The menu switch saves, and the choice survives a reload.
	var sw := _open_menu_switch(scene, "PairsToggle")
	expect(sw != null and sw.button_pressed, "the menu has a Show pairs switch that starts on")
	if sw != null:
		sw.button_pressed = false
		sw.toggled.emit(false)
	await _settle(2)
	expect(scene.show_pairs == false and scene.pair_locs().is_empty(), "the switch turns pair marks off")
	var saved: Dictionary = scene.read_data()
	expect(saved.get("show_pairs") == false, "the Show pairs choice is saved")
	scene.sheets.close_sheets()
	scene.queue_free()
	await _settle(2)
	var again := _load_scene()
	await _settle(4)
	expect(again.show_pairs == false, "Show pairs off survives a reload")
	again.queue_free()
	await _settle(2)

	# An old save without show_pairs loads with marks on.
	var f := FileAccess.open("user://pyramid_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"deal_no":4,"coach":3,"winnable_only":false}}')
	f.close()
	var old := _load_scene()
	await _settle(4)
	expect(old.show_pairs == true, "an old save without show_pairs loads with marks on")

	# The help sheet has a key row for the mark.
	old.sheets.open_help()
	await _settle(2)
	var has_key := false
	for node in old.get_tree().get_nodes_in_group("help_key"):
		if str((node as Control).accessibility_name).contains("Dashed outline"):
			has_key = true
	expect(has_key, "the help sheet explains the dashed outline")
	old.sheets.close_sheets()
	old.queue_free()
	await _settle(2)
	_clean()
	print("test_pair_marks: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
