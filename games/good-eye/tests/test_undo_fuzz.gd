extends SceneTree
## Good Eye has no Undo. Its equivalent (QA checklist G4): on the real scene, a random
## Move or Turn press followed by its opposite press restores the exact line and state,
## and Retry restores the level start. Each pair is pressed through the real buttons.

const Factory = preload("res://scripts/shape_factory.gd")
const Model = preload("res://scripts/game_state.gd")
const Save = preload("res://scripts/local_store.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")

const PAIRS := 1000
const RETRY_CYCLES := 300
const LIMIT := 0.26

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
		push_error("undo fuzz watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	HintLog.clear_all()
	Daily.clear_all()
	Milestones.clear_all()
	for path in [Save.SAVE_PATH, Save.SAVE_PATH + ".tmp"]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


## Everything a Move or Turn can change, plus the saved state, which must not change at all.
func _snapshot(scene: Node) -> String:
	return JSON.stringify({
		"angle": scene.board.angle_degrees,
		"offset": scene.board.offset,
		"revealed": scene.board.revealed,
		"state": scene.state,
	})


## The level start as Retry should leave it. The best-error record is kept by design, so it is not compared.
func _line_snapshot(scene: Node) -> String:
	return JSON.stringify({
		"angle": scene.board.angle_degrees,
		"offset": scene.board.offset,
		"revealed": scene.board.revealed,
		"level": scene.state["level_index"],
		"attempt": scene.state["level_attempt"],
	})


## Pick a press that actually moves the line. A Move pressed against its limit does nothing,
## so it is reversed to the interior direction instead.
func _pick_forward(scene: Node, rng: RandomNumberGenerator, is_move: bool) -> bool:
	var forward: bool = rng.randf() < 0.5
	if is_move:
		if forward and scene.board.offset >= LIMIT - 0.000001:
			forward = false
		elif not forward and scene.board.offset <= -LIMIT + 0.000001:
			forward = true
	return forward


func _run() -> void:
	_clean()
	var rng := RandomNumberGenerator.new()
	rng.seed = 20261129
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	root.add_child(scene)
	for i in range(4):
		await process_frame

	# Part 1: Move and Turn pairs, 1,000 times, on fresh levels and practice shapes.
	var pairs := 0
	var moved := 0
	var mismatches := 0
	while pairs < PAIRS:
		if pairs % 25 == 0:
			if rng.randf() < 0.5:
				scene.state["mode"] = "levels"
				scene.state["level_index"] = rng.randi_range(0, Factory.COUNT - 1)
				scene.state["level_attempt"] = []
			else:
				scene.state["mode"] = "practice"
				scene.state["practice_seed"] = rng.randi_range(1, Model.MAX_SEED)
				scene.state["practice_percent"] = -1.0
				scene.state["practice_cut"] = [0.0, 0.0]
			scene._load_round()
			await process_frame

		var is_move: bool = rng.randf() < 0.5
		var forward: bool = _pick_forward(scene, rng, is_move)
		var buttons: Array = scene.move_buttons if is_move else scene.turn_buttons
		var first: Button = buttons[1] if forward else buttons[0]
		var opposite: Button = buttons[0] if forward else buttons[1]

		var before: String = _snapshot(scene)
		first.pressed.emit()
		if _snapshot(scene) != before:
			moved += 1
		opposite.pressed.emit()
		if _snapshot(scene) != before:
			mismatches += 1
			if mismatches <= 5:
				push_error("FAIL: %s then opposite did not restore the line (pair %d)" % [
					"move" if is_move else "turn", pairs])
		pairs += 1

	expect(pairs == PAIRS, "%d press pairs were made and reversed" % pairs)
	expect(moved == PAIRS, "every first press changed the line (%d of %d)" % [moved, PAIRS])
	expect(mismatches == 0, "each pair restored the exact line and state (%d mismatches)" % mismatches)

	# Part 2: Retry restores the level start, after random presses and a cut.
	var retries := 0
	var cuts_rejected := 0
	var retry_mismatches := 0
	while retries < RETRY_CYCLES:
		scene.state["mode"] = "levels"
		scene.state["level_index"] = rng.randi_range(0, Factory.COUNT - 1)
		scene.state["level_attempt"] = []
		scene._load_round()
		await process_frame
		var start: String = _line_snapshot(scene)
		if retries == 0:
			expect(scene.board.angle_degrees == 0.0 and scene.board.offset == 0.0,
				"a fresh level starts at angle 0 and offset 0")

		var presses: int = rng.randi_range(1, 8)
		for k in range(presses):
			var is_move: bool = rng.randf() < 0.5
			var buttons: Array = scene.move_buttons if is_move else scene.turn_buttons
			buttons[rng.randi_range(0, 1)].pressed.emit()
		scene.cut_button.pressed.emit()
		if not Model.revealed(scene.state):
			cuts_rejected += 1
			continue

		scene.retry_button.pressed.emit()
		if _line_snapshot(scene) != start or Model.revealed(scene.state):
			retry_mismatches += 1
			if retry_mismatches <= 5:
				push_error("FAIL: retry did not restore the level start (cycle %d)" % retries)
		retries += 1

	expect(retries == RETRY_CYCLES, "%d retries restored the level start (%d cuts rejected as off the shape)" % [
		retries, cuts_rejected])
	expect(retry_mismatches == 0, "retry restored the exact start every time (%d mismatches)" % retry_mismatches)

	scene.queue_free()
	await process_frame
	_clean()
	print("Good Eye undo fuzz: %d checks, %d failures, %d pairs, %d retries" % [checks, failures, pairs, retries])
	quit(1 if failures > 0 else 0)
