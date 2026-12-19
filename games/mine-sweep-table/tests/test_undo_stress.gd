extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Undo and persistence stress (scene): random taps, holds, mode switches, hints and undos on boards
## of all three levels. A local mirror of the undo history checks that every undo restores exactly
## the state before the move that made it, that a lost board allows exactly one undo, that the
## history never exceeds MAX_UNDO, and that a save, a fresh scene and a resume keep the board and the
## most recent history.
const R = preload("res://scripts/rules.gd")
const Main = preload("res://scripts/main.gd")
const SAVE := "user://mine_sweep_v1.json"
const ACTIONS_PER_BOARD := 1000
const RELOAD_EVERY := 100
const SLOTS := [[0, 101], [0, 202], [1, 303], [1, 404], [2, 505], [2, 606]]
var checks := 0
var failures := 0
var scene: Node = null
var stack: Array = []   # mirror of the game's undo history: {"key": String, "state": Dictionary}
var rng := RandomNumberGenerator.new()
var cur_level := 0
var cur_seed := 0
var actions := 0
var undos := 0
var lost_undos := 0
var reloads := 0
var boards := 0
var won_boards := 0
var lost_boards := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(600.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo watchdog")
		quit(1))
	call_deferred("_run")


func _settle(n: int = 2) -> void:
	for i in n:
		await process_frame


func _wipe() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func _fresh_scene() -> void:
	scene = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)


func _drop_scene() -> void:
	root.remove_child(scene)
	scene.free()
	scene = null


func _run() -> void:
	_wipe()
	root.size = Vector2i(375, 667)
	for slot in SLOTS:
		await _stress(int(slot[0]), int(slot[1]))
	_wipe()
	print("undo_stress actions=%d boards=%d won=%d lost=%d undos=%d lost_undos=%d reloads=%d" % [actions, boards, won_boards, lost_boards, undos, lost_undos, reloads])
	print("undo_stress checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _stress(level: int, seed_no: int) -> void:
	_wipe()
	_fresh_scene()
	await _settle(3)
	rng.seed = level * 100000 + seed_no
	cur_level = level
	cur_seed = seed_no
	_new_board()
	await _settle(1)
	var n := 0
	while n < ACTIONS_PER_BOARD:
		_random_action()
		n += 1
		actions += 1
		if scene.st["phase"] == "lost" and scene.can_undo():
			_undo_checked()
			lost_undos += 1
		if R.over(scene.st):
			await _next_board()
		if n % RELOAD_EVERY == 0:
			await _reload()
	_drop_scene()
	_wipe()


func _new_board() -> void:
	scene.qa_reset(cur_seed, cur_level)
	stack.clear()
	boards += 1
	expect(scene.st["phase"] == "ready" and scene.undo_stack.is_empty(), "a new board starts unstarted with no history")


func _next_board() -> void:
	if scene.st["phase"] == "won":
		won_boards += 1
	else:
		lost_boards += 1
	await _settle(2)
	scene.sheets.close_sheets()
	cur_seed += 1000
	_new_board()
	await _settle(1)


func _random_action() -> void:
	var size: int = R.size(scene.st)
	var before_key := R.key(scene.st)
	var before_state := R.copy(scene.st)
	match rng.randi_range(0, 4):
		0:
			scene.tap_cell(rng.randi_range(0, size - 1))
		1:
			scene.hold_cell(rng.randi_range(0, size - 1))
		2:
			scene.set_flag_mode(not scene.flag_mode)
		3:
			scene.hint()
		4:
			if scene.can_undo():
				_undo_checked()
			else:
				var k := R.key(scene.st)
				scene.undo()
				expect(R.key(scene.st) == k, "undo does nothing when it is not allowed (%s)" % _where())
			_check_history()
			return
	if R.key(scene.st) != before_key:
		stack.append({"key": before_key, "state": before_state})
		if stack.size() > Main.MAX_UNDO:
			stack.pop_front()
	_check_history()


func _where() -> String:
	return "level %d seed %d action %d" % [cur_level, cur_seed, actions]


func _check_history() -> void:
	expect(scene.undo_stack.size() <= Main.MAX_UNDO, "history stays within MAX_UNDO (%s)" % _where())
	expect(scene.undo_stack.size() == stack.size(), "game history matches the mirror (%d vs %d, %s)" % [scene.undo_stack.size(), stack.size(), _where()])


func _undo_checked() -> void:
	var was_lost: bool = scene.st["phase"] == "lost"
	var used: bool = bool(scene.st["lost_undo"]) or was_lost
	var entry: Dictionary = stack.pop_back()
	var want: Dictionary = R.copy(entry["state"])
	want["lost_undo"] = used
	scene.undo()
	undos += 1
	expect(R.key(scene.st) == R.key(want), "undo restores the state before its move (%s)" % _where())
	expect(bool(scene.st["lost_undo"]) == used, "undo marks a lost board's undo as used (%s)" % _where())
	_check_history()


func _reload() -> void:
	var before := R.key(scene.st)
	scene.persist()
	_drop_scene()
	_fresh_scene()
	await _settle(3)
	reloads += 1
	expect(R.key(scene.st) == before, "a fresh scene resumes the same board (%s)" % _where())
	while stack.size() > Main.SAVED_UNDO:
		stack.pop_front()
	expect(scene.undo_stack.size() == stack.size(), "the resumed history keeps the last %d moves (%s)" % [Main.SAVED_UNDO, _where()])
	var same := true
	for i in stack.size():
		if i >= scene.undo_stack.size() or R.key(scene.undo_stack[i]) != stack[i]["key"]:
			same = false
			break
	expect(same, "each resumed undo step matches the one saved (%s)" % _where())
	if scene.st["phase"] == "lost" or R.over(scene.st):
		await _settle(2)
		scene.sheets.close_sheets()
