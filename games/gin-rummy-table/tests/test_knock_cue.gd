extends SceneTree
## Knock-ready cue on the real scene: when a discard lets you knock (or go gin),
## the status line says so, the deadwood chip names it and its icon gets a brass
## frame. Draw phase shows no cue. The help key explains the frame.
const R = preload("res://scripts/rules.gd")
const Board = preload("res://scripts/board.gd")
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(60.0)
	watchdog.timeout.connect(func() -> void:
		push_error("knock cue watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://gin_rummy_v1.json", "user://gin_rummy_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _hand(codes: String) -> Array:
	var out: Array = []
	for code in codes.split(" ", false):
		out.append(R.SUITS.find(code.right(1)) * 13 + R.RANKS.find(code.left(code.length() - 1)))
	return out


## A state like state_with() in test_rules.gd: `mine` and `theirs` dealt, top card on the pile.
func _state(mine: Array, theirs: Array, phase: String) -> Dictionary:
	var used := {}
	for c in mine + theirs:
		used[c] = true
	var rest: Array = []
	for c in 52:
		if not used.has(c):
			rest.append(c)
	var top: int = rest.pop_back()
	return {"hands": [mine.duplicate(), theirs.duplicate()], "stock": rest, "discard": [top], "turn": 0,
		"phase": phase, "taken": -1, "result": {}, "number": 1}


## Puts the scene at a discard decision with no hint, note or selection in the way.
func _show(scene: Node, state: Dictionary) -> void:
	scene.coach_step = 99
	scene.hint_card = -1
	scene.hint_pile = ""
	scene.note = ""
	scene.busy = false
	scene.sel = -1
	scene.st = state
	scene.render()


func _chip(scene: Node) -> Control:
	return scene.board.dw_chip


func _icon(scene: Node) -> Board._DeadwoodIcon:
	return scene.board.dw_icon


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	await _settle(5)

	# (a) Best discard leaves 6 deadwood: knock cue.
	var knock_mine := _hand("AH 2H 3H 5C 5D 5S 9S 10S JS 6D KC")
	var knock_theirs := _hand("4H 5H 8S 8D 8C QC KD 2D 3C 9D")
	_show(scene, _state(knock_mine, knock_theirs, "discard"))
	expect(scene.knock_ready() == 6, "knock_ready is the best discard's deadwood (6): %d" % scene.knock_ready())
	expect(scene.status.text == "You can knock: pick a card.", "knock cue status line: %s" % scene.status.text)
	expect(_chip(scene).accessibility_name.contains("you can knock"), "chip names the knock: %s" % _chip(scene).accessibility_name)
	expect(_icon(scene).knock_cue, "the deadwood icon shows the frame")

	# (b) Best discard leaves 0 deadwood: gin cue.
	var gin_mine := _hand("AH 2H 3H 4H 5C 5D 5S 9S 10S JS KC")
	var gin_theirs := _hand("4D 5H 8S 8D 2C QC KD 2D 3C 9D")
	_show(scene, _state(gin_mine, gin_theirs, "discard"))
	expect(scene.knock_ready() == 0, "knock_ready is 0 for a gin discard: %d" % scene.knock_ready())
	expect(scene.status.text == "You can go gin: pick a card.", "gin cue status line: %s" % scene.status.text)
	expect(_chip(scene).accessibility_name.contains("you can go gin"), "chip names the gin: %s" % _chip(scene).accessibility_name)
	expect(_icon(scene).knock_cue, "the gin icon shows the frame")

	# (c) Best discard leaves more than 10: no cue.
	var far_mine := _hand("AH 3D 5C 7S 9H JD KC 2S 4D 6H 8C")
	var far_theirs := _hand("4H 5H 8S 8D 8C QC KD 2D 3C 9D")
	_show(scene, _state(far_mine, far_theirs, "discard"))
	var best: int = scene.shown_deadwood()
	expect(scene.knock_ready() == -1, "knock_ready is -1 above 10 deadwood")
	expect(scene.status.text == "Choose a card to discard.", "no cue status line: %s" % scene.status.text)
	expect(not _icon(scene).knock_cue, "no frame above 10 deadwood")
	expect(_chip(scene).accessibility_name == "Deadwood %d" % best and best > 10,
		"chip name is plain: %s" % _chip(scene).accessibility_name)

	# (d) Draw phase: no cue at all.
	var draw_mine := _hand("AH 2H 3H 5C 5D 5S 9S 10S JS 6D")
	_show(scene, _state(draw_mine, knock_theirs, "draw"))
	expect(scene.knock_ready() == -1, "knock_ready is -1 in the draw phase")
	expect(not _icon(scene).knock_cue, "no frame in the draw phase")

	# (e) Help key explains the frame.
	_show(scene, _state(knock_mine, knock_theirs, "discard"))
	scene.sheets.open_help()
	await _settle(2)
	var sheet: Control = scene.sheets.help_sheet()
	var frame_key := false
	for node in scene.get_tree().get_nodes_in_group("help_key"):
		if sheet != null and sheet.is_ancestor_of(node) and str((node as Control).accessibility_name).contains("Brass frame"):
			frame_key = true
	expect(frame_key, "the help key has a Brass frame row")
	scene.sheets.close_sheets()
	await _settle(2)

	scene.queue_free()
	await _settle(1)
	_clean()
	print("test_knock_cue: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
