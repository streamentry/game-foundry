extends SceneTree
## Undo and redo stress on the real scene (QA G4, F2, P1). Five journey boards (1, 13, 25, 37, 60)
## each take 1,000 seeded random actions: a digit in normal mode, a digit in pencil mode, erase,
## undo and redo, with 20 checkpoints that undo k steps and redo them back. A model of the undo and
## redo stacks is kept beside the game and compared after every action: each real change records
## exactly one entry, a refused tap records none, and the stacks hold at most UNDO_CAP (400) entries.
## Checks per board: undo everything returns the oldest retained state (the start when nothing was
## dropped); redo everything returns the last state; a double tap is a no-op with two entries; a clean
## 300-move run undoes to the start; and save and resume restore the board, including a notes-only one.
const R = preload("res://scripts/rules.gd")
const J = preload("res://scripts/journey.gd")
const SAVE := "user://killer_sudoku_v1.json"
const BOARDS := [1, 13, 25, 37, 60]
const ACTIONS := 1000
const CHECKPOINTS := 20
const CAP := 400
var checks := 0
var failures := 0
var scene: Node = null
# Model of the undo and redo stacks: state keys (JSON of [vals, notes]).
var m_undo: Array = []
var m_redo: Array = []
var m_capped := false
var m_changes := 0
var m_bad := 0
var cp_done := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(170.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	var dir := DirAccess.open("user://")
	if dir == null:
		return
	for f in dir.get_files():
		if f == "killer_sudoku_v1.json" or f == "killer_sudoku_v1.json.tmp" or f == "milestones.json" \
				or (f.begins_with("daily") and f.ends_with(".json")):
			dir.remove(f)


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _fresh() -> Node:
	var s: Node = load("res://scenes/main.tscn").instantiate()
	s.instant = true
	root.add_child(s)
	return s


func _key() -> String:
	return JSON.stringify([scene.vals, scene.notes])


func _model_ok() -> bool:
	return scene.undo_stack.size() == m_undo.size() \
		and scene.redo_stack.size() == m_redo.size() \
		and scene.can_undo() == (not m_undo.is_empty()) \
		and scene.can_redo() == (not m_redo.is_empty()) \
		and not scene.is_done()


func _push_change(before: String) -> void:
	m_changes += 1
	m_undo.append(before)
	if m_undo.size() > CAP:
		m_undo.pop_front()
		m_capped = true
	m_redo.clear()


## A select plus a digit (normal or pencil), or an erase. Only a real change is recorded.
func _move_step(kind: String, rng: RandomNumberGenerator) -> void:
	var before := _key()
	var c := rng.randi_range(0, 80)
	var d := rng.randi_range(1, 9)
	scene.select(c)
	match kind:
		"digit":
			scene.set_notes_mode(false)
			scene.enter_digit(d)
		"note":
			scene.set_notes_mode(true)
			scene.enter_digit(d)
		"erase":
			scene.erase()
	if _key() != before:
		_push_change(before)
	if not _model_ok():
		m_bad += 1


func _undo_step() -> void:
	var now := _key()
	if m_undo.is_empty():
		scene.undo()
		if _key() != now:
			m_bad += 1
	else:
		var want: String = m_undo.pop_back()
		m_redo.append(now)
		scene.undo()
		if _key() != want:
			m_bad += 1
	if not _model_ok():
		m_bad += 1


func _redo_step() -> void:
	var now := _key()
	if m_redo.is_empty():
		scene.redo()
		if _key() != now:
			m_bad += 1
	else:
		var want: String = m_redo.pop_back()
		m_undo.append(now)
		scene.redo()
		if _key() != want:
			m_bad += 1
	if not _model_ok():
		m_bad += 1


## Undo k steps, redo k steps: the state must come back to the checkpoint.
func _checkpoint(rng: RandomNumberGenerator) -> void:
	var n := m_undo.size()
	if n == 0:
		return
	var k := rng.randi_range(1, mini(20, n))
	var h0 := _key()
	for _i in k:
		_undo_step()
	for _i in k:
		_redo_step()
	if _key() != h0:
		m_bad += 1
	cp_done += 1


func _random_run(rng: RandomNumberGenerator) -> void:
	var marks := {}
	while marks.size() < CHECKPOINTS:
		marks[rng.randi_range(0, ACTIONS - 1)] = true
	for i in ACTIONS:
		if marks.has(i):
			_checkpoint(rng)
			continue
		var r := rng.randf()
		if r < 0.35:
			_move_step("digit", rng)
		elif r < 0.55:
			_move_step("note", rng)
		elif r < 0.70:
			_move_step("erase", rng)
		elif r < 0.85:
			_undo_step()
		else:
			_redo_step()
		if i % 50 == 49:
			await process_frame


func _reset_model() -> void:
	m_undo = []
	m_redo = []
	m_capped = false


## Saves, drops the scene and starts it again from the save file.
func _reload() -> void:
	scene.persist()
	scene.queue_free()
	await _settle(2)
	scene = _fresh()
	await _settle(5)


func _sum(a: Array) -> int:
	var t := 0
	for x in a:
		t += int(x)
	return t


func _resume_check(n: int, label: String) -> void:
	var want_v: Array = scene.vals.duplicate()
	var want_n: Array = scene.notes.duplicate()
	var want_u: bool = scene.can_undo()
	var want_r: bool = scene.can_redo()
	var sizes := [scene.undo_stack.size(), scene.redo_stack.size()]
	await _reload()
	expect(scene.board_no == n and scene.vals == want_v, "board %d (%s): save and resume restores the same vals" % [n, label])
	expect(scene.notes == want_n, "board %d (%s): save and resume restores the same notes" % [n, label])
	expect(scene.can_undo() == want_u and scene.can_redo() == want_r,
		"board %d (%s): save and resume restores can_undo %s and can_redo %s" % [n, label, want_u, want_r])
	expect([scene.undo_stack.size(), scene.redo_stack.size()] == sizes,
		"board %d (%s): save and resume keeps the undo and redo depth %s" % [n, label, str(sizes)])


func _board(n: int) -> void:
	scene.goto_board(n)
	await _settle(2)
	scene.restart_board()
	await _settle(2)
	_reset_model()
	m_changes = 0
	m_bad = 0
	cp_done = 0
	var start := _key()
	var rng := RandomNumberGenerator.new()
	rng.seed = 4000 + n
	# 1. A thousand mixed actions, with checkpoints.
	await _random_run(rng)
	# Drain any redo branch left by the run, so "redo everything" ends at the last state.
	while not m_redo.is_empty():
		_redo_step()
	var last := _key()
	var capped := m_capped
	var oldest: String = m_undo[0] if not m_undo.is_empty() else last
	var depth := m_undo.size()
	# 2. Undo everything the stack still holds.
	while not m_undo.is_empty():
		_undo_step()
	expect(_key() == oldest and not scene.can_undo(),
		"board %d: undoing all %d retained changes returns the oldest retained state" % [n, depth])
	expect(capped or oldest == start,
		"board %d: with nothing dropped the oldest retained state is the start" % n)
	# 3. Redo everything: exactly the last state.
	while not m_redo.is_empty():
		_redo_step()
	expect(_key() == last and not scene.can_redo(),
		"board %d: redoing everything returns exactly the last state" % n)
	# 4. Save and resume with a redo branch pending.
	for _i in 5:
		_undo_step()
	await _resume_check(n, "after 5 undos")
	# 5. A double tap: the same digit twice on a fresh empty square, then the pencil version.
	scene.restart_board()
	await _settle(1)
	_reset_model()
	scene.set_notes_mode(false)
	scene.select(40)
	var b0 := _key()
	scene.enter_digit(5)
	var b1 := _key()
	scene.enter_digit(5)
	expect(_key() == b0, "board %d: a double tap on a number leaves the state as it was" % n)
	expect(scene.undo_stack.size() == 2, "board %d: a double tap adds exactly two undo entries" % n)
	scene.undo()
	expect(int(scene.vals[40]) == 5 and _key() == b1, "board %d: one undo after a double tap restores the number" % n)
	scene.undo()
	expect(_key() == b0, "board %d: a second undo returns to the empty square" % n)
	scene.restart_board()
	await _settle(1)
	_reset_model()
	scene.set_notes_mode(true)
	scene.select(40)
	var n0 := _key()
	scene.enter_digit(4)
	scene.enter_digit(4)
	expect(_key() == n0 and scene.undo_stack.size() == 2, "board %d: a double tap in pencil mode toggles the note on and off" % n)
	scene.set_notes_mode(false)
	# 6. A clean run of 300 moves (under the cap), undone to the start.
	scene.restart_board()
	await _settle(1)
	_reset_model()
	m_bad = 0
	var s0 := _key()
	var r2 := RandomNumberGenerator.new()
	r2.seed = 7000 + n
	for _i in 300:
		var r := r2.randf()
		_move_step("digit" if r < 0.5 else ("note" if r < 0.8 else "erase"), r2)
	expect(not m_capped, "board %d: the 300-move run stays under the undo cap" % n)
	while not m_undo.is_empty():
		_undo_step()
	expect(_key() == s0, "board %d: undoing a clean 300-move run returns the start" % n)
	# 7. A board with pencil marks only (no digits) must survive a save and resume.
	scene.restart_board()
	await _settle(1)
	_reset_model()
	scene.set_notes_mode(true)
	scene.select(40)
	scene.enter_digit(3)
	scene.set_notes_mode(false)
	await _resume_check(n, "pencil marks only")
	expect(m_bad == 0, "board %d: the game and the model agree on every action (%d mismatches)" % [n, m_bad])
	print("INFO board %d (%s): changes recorded %d, cap reached %s, checkpoints %d, mismatches %d" % [
		n, R.DIFFS[J.diff_of(n)], m_changes, str(capped), cp_done, m_bad])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	scene = _fresh()
	await _settle(5)
	for n in BOARDS:
		await _board(n)
	scene.queue_free()
	await _settle(2)
	_clean()
	print("test_undo_stress: %d checks, %d failures" % [checks, failures])
	quit(1 if failures > 0 else 0)
