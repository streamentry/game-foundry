extends SceneTree
## "What the computer did" marks on the real scene. After a computer turn that lays or
## grows a group, exactly those groups carry a brass dot and ", new" in their accessible
## name, and the card it threw reads ", just thrown". The marks clear on your next draw,
## never reach the save, and a restored game starts without them.
const R = preload("res://scripts/rules.gd")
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
		push_error("ai recap watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://canasta_v1.json", "user://canasta_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## Group count per rank on one side, before the computer's turn.
func _counts(side: Array) -> Dictionary:
	var out := {}
	for m in side:
		out[int(m["rank"])] = (m["cards"] as Array).size()
	return out


## Ranks whose group is new or grew, compared with the counts from before the turn.
func _grown(before: Dictionary, side: Array) -> Array:
	var out: Array = []
	for m in side:
		if (m["cards"] as Array).size() > int(before.get(int(m["rank"]), 0)):
			out.append(int(m["rank"]))
	out.sort()
	return out


## The computer's group tiles on the board (they are mouse-transparent; yours take taps).
func _computer_tiles(scene: Node) -> Array:
	var out: Array = []
	for t in scene.board.tiles:
		if is_instance_valid(t) and (t as Control).mouse_filter == Control.MOUSE_FILTER_IGNORE:
			out.append(t)
	return out


## One of your turns: draw if you have not, then discard a legal card. Returns the ranks the
## computer laid or grew in answer, worked out from its melds before its turn, or [] when no
## turn was played.
func _turn(scene: Node) -> Array:
	if scene.st["phase"] == "draw":
		scene.tap_stock()
	if scene.st["turn"] != 0 or scene.st["phase"] != "play":
		return []
	var pick := -1
	for c in scene.st["hands"][0]:
		if R.can_discard(scene.st, 0, c):
			pick = c
			break
	if pick < 0:
		return []
	var before := _counts(scene.st["melds"][1])
	scene.sel = [pick]
	scene._discard(pick)
	return _grown(before, scene.st["melds"][1])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene := _fresh()
	await _settle(4)
	expect(scene.ai_changed.is_empty() and scene.ai_threw == -1, "a new game starts with no computer marks")

	# A built table where the computer holds a queen to add to its queens group.
	scene.qa_mode("table")
	await _settle(2)
	var expected := _turn(scene)
	if expected.is_empty():
		# Otherwise play seeded hands until the computer lays something.
		for seed in range(1, 60):
			scene.qa_reset(seed)
			for _t in 6:
				if scene.st["phase"] == "over":
					break
				expected = _turn(scene)
				if not expected.is_empty():
					break
			if not expected.is_empty():
				break
	expect(not expected.is_empty(), "the computer laid or grew a group on one of its turns")
	if expected.is_empty():
		_finish(scene)
		return
	await _settle(3)

	var recap: Array = scene.ai_changed.duplicate()
	recap.sort()
	expect(recap == expected, "ai_changed holds the ranks the computer laid or grew: %s, expected %s" % [recap, expected])

	var comp := _computer_tiles(scene)
	expect(comp.size() >= 1, "the computer's groups are on the board (%d)" % comp.size())
	var fresh_n := 0
	var names_ok := true
	for t in comp:
		var want: bool = scene.ai_changed.has(int(t.rank_i))
		if want:
			fresh_n += 1
		if bool(t.fresh) != want or str(t.accessibility_name).ends_with(", new") != want:
			names_ok = false
			push_error("tile rank %d: fresh=%s name=%s" % [int(t.rank_i), str(t.fresh), str(t.accessibility_name)])
	expect(names_ok, "only the groups the computer laid or grew carry the brass dot and ', new'")
	expect(fresh_n == scene.ai_changed.size(), "every laid or grown group shows its mark (%d of %d)" % [fresh_n, scene.ai_changed.size()])
	for t in _computer_tiles(scene):
		if scene.ai_changed.has(int(t.rank_i)):
			expect(str(t.accessibility_name).ends_with(", new"), "a new group is named as new: %s" % t.accessibility_name)
	for t in scene.board.tiles:
		if is_instance_valid(t) and (t as Control).mouse_filter != Control.MOUSE_FILTER_IGNORE:
			expect(not bool(t.fresh) and not str(t.accessibility_name).ends_with(", new"), "your own groups never carry the computer's mark")

	# The card it threw.
	var phase_ok: bool = scene.st["phase"] == "draw" and scene.st["turn"] == 0
	if phase_ok:
		var top: int = int(scene.st["discard"].back())
		expect(scene.ai_threw == top, "ai_threw is the card the computer discarded (%d vs top %d)" % [scene.ai_threw, top])
		var thrown := 0
		for c in scene.faces.keys():
			if str(scene.face(c).accessibility_name).ends_with(", just thrown"):
				thrown += 1
		expect(thrown == 1 and str(scene.face(top).accessibility_name).ends_with(", just thrown"),
			"the thrown card reads ', just thrown' and no other card does (%d)" % thrown)

		# The save never holds the marks, even while they show.
		scene.persist()
		var saved := FileAccess.get_file_as_string("user://canasta_v1.json")
		expect(saved != "" and not saved.contains("ai_changed") and not saved.contains("ai_threw"), "the save holds no computer marks (len %d, has %s)" % [saved.length(), str(saved.contains("ai_changed"))])

		# Your next draw clears them.
		scene.tap_stock()
		await _settle(2)
		expect(scene.ai_changed.is_empty() and scene.ai_threw == -1, "your draw clears the computer marks")
		for t in _computer_tiles(scene):
			expect(not bool(t.fresh) and not str(t.accessibility_name).ends_with(", new"), "after your draw no group says ', new'")
		expect(not str(scene.face(top).accessibility_name).ends_with(", just thrown"), "after your draw the thrown card is not marked")

		# A restored game never brings the marks back, even if they were set in memory.
		scene.ai_changed = [0]
		scene.ai_threw = top
		scene.persist()
		saved = FileAccess.get_file_as_string("user://canasta_v1.json")
		expect(not saved.contains("ai_changed") and not saved.contains("ai_threw"), "a save written with marks in memory still omits them")
		scene.queue_free()
		await _settle(2)
		var again := _fresh()
		await _settle(4)
		expect(again.ai_changed.is_empty() and again.ai_threw == -1, "a restored game starts without the computer marks")
		# Odd hands are dealt to you (even hands start with the computer, whose own turn sets fresh marks).
		again.ai_changed = [1]
		again.ai_threw = 3
		var odd: int = again.hand_no + 1 if (again.hand_no + 1) % 2 == 1 else again.hand_no + 2
		again.start_hand(odd)
		expect(again.st["turn"] == 0, "an odd hand is dealt to you")
		expect(again.ai_changed.is_empty() and again.ai_threw == -1, "a new hand clears the computer marks (%s, %d)" % [str(again.ai_changed), again.ai_threw])
		again.queue_free()
		await _settle(2)
	else:
		expect(scene.st["phase"] == "over" or scene.st["turn"] == 1, "the turn ended in a game over or back on the computer")
		scene.queue_free()
		await _settle(2)
	_finish(null)


func _finish(scene: Node) -> void:
	if scene != null:
		scene.queue_free()
	_clean()
	print("ai recap checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
