extends SceneTree
## Destination marks on the real scene: while a card or run is selected, every legal
## destination gets one mark (the first empty cell only). The marks match a brute-force
## count over 300 random positions, never take taps, and follow the menu switch. The
## switch round-trips through the save, and an old save without the key turns marks on.
## Destinations that take the selection also say so in their accessibility names.
const R = preload("res://scripts/rules.gd")
const SUFFIX := ", can take it"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("targets watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://freecell_v1.json", "user://freecell_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _visible_marks(scene: Node) -> int:
	var n := 0
	for mk in scene.board.marks:
		if (mk as Control).visible:
			n += 1
	return n


## Targets from the scene as sorted "to:j" keys.
func _keys(list: Array) -> Array:
	var out: Array = []
	for t in list:
		out.append("%s:%d" % [t["to"], int(t["j"])])
	out.sort()
	return out


## Independent count of the destinations for the current selection, by brute force.
## A cell or foundation move is the single top card; a column move is the whole run.
func _brute(st: Dictionary, sel: Dictionary) -> Array:
	var out: Array = []
	var one := {"from": sel["from"], "i": sel["i"], "n": 1}
	var card := -1
	if sel["from"] == "cell":
		card = st["cells"][sel["i"]]
	else:
		var col: Array = st["cols"][sel["i"]]
		card = col[col.size() - 1]
	for s in 4:
		var mf := one.duplicate()
		mf["to"] = "found"
		mf["j"] = s
		if R.can_move(st, mf):
			out.append("found:%d" % R.suit(card))
			break
	var legal_cells: Array = []
	for k in R.CELLS:
		var mc := one.duplicate()
		mc["to"] = "cell"
		mc["j"] = k
		if st["cells"][k] == -1 and R.can_move(st, mc):
			legal_cells.append(k)
	if not legal_cells.is_empty():
		out.append("cell:%d" % legal_cells[0])
	for j in R.COLS:
		var mm := {"from": sel["from"], "i": sel["i"], "n": sel["n"], "to": "col", "j": j}
		if R.can_move(st, mm):
			out.append("col:%d" % j)
	out.sort()
	return out


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(4)

	# With no selection there are no targets and no visible marks.
	scene.sel = {}
	scene.render()
	expect(scene.targets().is_empty(), "no selection: no targets")
	expect(_visible_marks(scene) == 0, "no selection: no marks are visible")

	# 300 random positions: random legal play on deals 1..30, then a random selectable card.
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261217
	var compared := 0
	var mismatches := 0
	var mark_mismatch := 0
	var filter_bad := 0
	var name_bad := 0
	var max_pool := 0
	var with_targets := 0
	for trial in 300:
		scene.new_deal(1 + trial % 30)
		for s in rng.randi_range(0, 40):
			var legal: Array = R.legal_moves(scene.st)
			if legal.is_empty() or R.won(scene.st):
				break
			var m: Dictionary = legal[rng.randi_range(0, legal.size() - 1)]
			scene.st = scene._settled(R.apply(scene.st, m))
		scene.hint_move = {}
		scene.sel = {}
		var picked := false
		for tries in 40:
			var loc: Dictionary = scene.locate(rng.randi_range(0, 51))  # empty for cards already home
			if not loc.is_empty() and scene._select(loc):
				picked = true
				break
		if not picked:
			continue
		scene.render()
		var got := _keys(scene.targets())
		var want := _brute(scene.st, scene.sel)
		compared += 1
		if not got.is_empty():
			with_targets += 1
		if got != want:
			mismatches += 1
			if mismatches <= 5:
				push_error("targets differ: got %s want %s sel %s" % [str(got), str(want), str(scene.sel)])
		if _visible_marks(scene) != scene.targets().size():
			mark_mismatch += 1
		max_pool = maxi(max_pool, scene.board.marks.size())
		for mk in scene.board.marks:
			if (mk as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
				filter_bad += 1
		# Column tops that take the selection say so; the others do not.
		for j in R.COLS:
			var col: Array = scene.st["cols"][j]
			if col.is_empty():
				continue
			var face: Control = scene.face(col[col.size() - 1])
			var is_target := want.has("col:%d" % j)
			if face.accessibility_name.ends_with(SUFFIX) != is_target:
				name_bad += 1
	expect(compared >= 250, "random positions compared (%d)" % compared)
	expect(with_targets >= 50, "enough positions had targets to matter (%d)" % with_targets)
	expect(mismatches == 0, "targets equal the brute-force destinations in every position (%d differ)" % mismatches)
	expect(mark_mismatch == 0, "visible marks equal the targets in every position (%d differ)" % mark_mismatch)
	expect(filter_bad == 0, "every mark ignores the mouse so taps reach cards and slots")
	expect(name_bad == 0, "a column top card says \", can take it\" exactly when it is a target (%d wrong)" % name_bad)
	expect(max_pool <= 12, "the mark pool is reused, not grown per render (%d)" % max_pool)

	# Accessibility on the slots: the empty first cell takes the selection, the next one does not.
	scene.new_deal(1)
	var top: int = (scene.st["cols"][0] as Array)[-1]
	scene._select(scene.locate(top))
	scene.render()
	expect(scene.board.cell_slots[0].accessibility_name.ends_with(SUFFIX), "a target free cell says it can take the card: %s" % scene.board.cell_slots[0].accessibility_name)
	expect(not scene.board.cell_slots[1].accessibility_name.ends_with(SUFFIX), "an empty cell after the first is not marked as a target")
	expect(_visible_marks(scene) == scene.targets().size() and scene.targets().size() > 0, "a selected top card shows its marks")

	# The menu switch empties targets and hides marks, and the save round-trips it.
	scene.sheets.open_menu()
	await _settle(2)
	var sw := scene.sheet_layer.find_child("TargetsToggle", true, false) as CheckButton
	expect(sw != null and sw.button_pressed, "the menu has a Show where cards fit switch, on by default")
	if sw != null:
		sw.button_pressed = false
	await _settle(2)
	expect(not scene.show_targets, "switching it off turns show_targets off")
	expect(scene.targets().is_empty(), "targets are empty with the switch off")
	expect(_visible_marks(scene) == 0, "marks are hidden with the switch off")
	scene.sheets.close_sheets()
	scene.persist()
	expect((scene.read_data().get("show_targets") == false), "the save records show_targets false")
	scene.queue_free()
	await _settle(3)
	var again: Node = load("res://scenes/main.tscn").instantiate()
	again.instant = true
	root.add_child(again)
	await _settle(4)
	expect(again.show_targets == false, "the switch round-trips through the save")
	again.queue_free()
	await _settle(3)

	# An old save without the key loads with marks on.
	var f := FileAccess.open("user://freecell_v1.json", FileAccess.WRITE)
	f.store_string('{"version":1,"state":{"deal_no":4,"coach":3}}')
	f.close()
	var old: Node = load("res://scenes/main.tscn").instantiate()
	old.instant = true
	root.add_child(old)
	await _settle(4)
	expect(old.show_targets == true, "an old save without show_targets loads with marks on")
	old.queue_free()
	await _settle(2)
	_clean()
	print("test_targets: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
