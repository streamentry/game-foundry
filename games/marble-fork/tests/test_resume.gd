extends SceneTree

const R = preload("res://scripts/rules.gd")
const SAVE := "user://marble_fork_v1.cfg"

var checks := 0
var failures := 0
var backup := PackedByteArray()
var had_backup := false

func _initialize() -> void:
	call_deferred("run")

func check(ok: bool, name: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		print("FAIL: " + name)

func spawn():
	var scene = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	await process_frame
	scene.motion.reduced_motion = true
	return scene

func discard(scene) -> void:
	scene.queue_free()
	await process_frame

func clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))

func write_cfg(values: Dictionary) -> void:
	var cfg := ConfigFile.new()
	for k in values.keys():
		cfg.set_value("state", k, values[k])
	cfg.save(SAVE)

func restore_save() -> void:
	if had_backup:
		var f := FileAccess.open(SAVE, FileAccess.WRITE)
		f.store_buffer(backup)
		f.close()
	else:
		clear_save()

func run() -> void:
	if FileAccess.file_exists(SAVE):
		had_backup = true
		backup = FileAccess.get_file_as_bytes(SAVE)

	# (a) Two jumps on board 30 survive a scene restart; undo still works afterwards.
	clear_save()
	var first = await spawn()
	first.open_board(30)
	var m1: Vector2i = first.R.moves(first.board)[0]
	first.tap(m1.x)
	first.tap(m1.y)
	var board1: int = first.board
	var m2: Vector2i = first.R.moves(first.board)[0]
	first.tap(m2.x)
	first.tap(m2.y)
	var board2: int = first.board
	var saved_history: Array = first.history.duplicate()
	check(saved_history.size() == 2 and board1 != R.BOARDS[30] and board2 != board1, "(a) two legal jumps recorded")
	await discard(first)
	var second = await spawn()
	check(second.index == 30, "(a) resumed index is 30")
	check(second.board == board2, "(a) resumed board equals saved board")
	check(second.target == 0, "(a) resumed target is A")
	check(second.history == saved_history, "(a) resumed history equals saved history")
	second.undo()
	check(second.board == board1 and second.history.size() == 1, "(a) undo after resume restores previous board")
	await discard(second)

	# (b) A version-1 save without attempt keys loads exactly as before.
	write_cfg({"version": 1, "index": 5, "done": {"0:0": true}})
	var b = await spawn()
	check(b.index == 5 and b.board == R.BOARDS[5], "(b) legacy save opens practice board 5 fresh")
	check(b.done.has("0:0"), "(b) legacy save keeps done")
	check(b.history.is_empty(), "(b) legacy save has empty history")
	await discard(b)

	# (c) Unreachable attempts fall back to a fresh practice board.
	var extra := 0
	while R.has_peg(R.BOARDS[3], extra):
		extra += 1
	var cases := [
		{"board": R.BOARDS[3] | (1 << extra), "history": []},
		{"board": R.BOARDS[3], "history": [R.BOARDS[3], R.BOARDS[3]]},
	]
	for n in range(cases.size()):
		write_cfg({
			"version": 1, "index": 3, "done": {},
			"attempt_index": 3, "attempt_target": 0, "attempt_daily": false,
			"attempt_board": cases[n]["board"], "attempt_history": cases[n]["history"],
		})
		var c = await spawn()
		check(c.index == 3 and c.board == R.BOARDS[3] and c.history.is_empty(), "(c) unreachable attempt %d falls back to practice" % n)
		await discard(c)

	# (d) Out-of-range attempt index falls back without crashing.
	write_cfg({
		"version": 1, "index": 7, "done": {},
		"attempt_index": 999, "attempt_target": 0, "attempt_daily": false,
		"attempt_board": R.BOARDS[7], "attempt_history": [],
	})
	var d = await spawn()
	check(d.index == 7 and d.board == R.BOARDS[7], "(d) attempt_index 999 falls back to practice board 7")
	await discard(d)

	# (e) Target B survives a restart.
	clear_save()
	var e = await spawn()
	e.open_board(0)
	e.change_target(1)
	var me: Vector2i = e.R.moves(e.board)[0]
	e.tap(me.x)
	e.tap(me.y)
	var board_e: int = e.board
	check(e.target == 1, "(e) target B is active before reload")
	await discard(e)
	var e2 = await spawn()
	check(e2.target == 1 and e2.board == board_e and e2.index == 0, "(e) reload keeps target B and the board")
	await discard(e2)

	restore_save()
	print("test_resume: checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
