extends SceneTree
## Undo and resume under stress (checklist G4, P1). Random legal actions over seeded
## deals: at each of your decision points the table is hashed, the action is taken,
## undone, compared with the hash, and redone. Separately a hand is saved, the scene
## is freed, and a fresh scene instance must come back with the same snapshot.
const R = preload("res://scripts/rules.gd")
const MAIN := "res://scenes/main.tscn"
const UNDO_TARGET := 1000
const RESUME_TARGET := 50
const RESUME_CHANCE := 0.05
const MIN_SEEDS := 40
const MAX_SEEDS := 400
const STEPS_PER_SEED := 120
const DECISION_PHASES := ["call1", "call2", "discard", "play"]
var checks := 0
var failures := 0
var undo_checks := 0
var undo_mismatches := 0
var resume_checks := 0
var resume_mismatches := 0
var decisions := 0
var rng := RandomNumberGenerator.new()
var scene


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(150.0)
	watchdog.timeout.connect(func() -> void:
		push_error("undo stress watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://euchre_v1.json", "user://euchre_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _new_scene():
	var s = load(MAIN).instantiate()
	s.instant = true
	root.add_child(s)
	return s


func _other_suits() -> Array:
	var out: Array = []
	for s in 4:
		if s != R.suit(scene.up):
			out.append(s)
	return out


## One random legal action for you at the current decision point.
func _pick() -> Dictionary:
	match scene.phase:
		"call1":
			if rng.randf() < 0.55:
				return {"kind": "order"}
			return {"kind": "pass"}
		"call2":
			var suits := _other_suits()
			if scene.stuck() or rng.randf() < 0.6:
				return {"kind": "suit", "s": suits[rng.randi_range(0, suits.size() - 1)]}
			return {"kind": "pass"}
		"discard":
			var held: Array = scene.hands[0]
			return {"kind": "discard", "c": held[rng.randi_range(0, held.size() - 1)]}
		_:
			var legal: Array = R.legal(scene.hands[0], scene.trick, scene.trump)
			return {"kind": "play", "c": legal[rng.randi_range(0, legal.size() - 1)]}


func _do(a: Dictionary) -> void:
	match a["kind"]:
		"order":
			scene.order_up()
		"pass":
			scene.pass_call()
		"suit":
			scene.name_suit(a["s"])
		"discard":
			scene.discard(a["c"])
		"play":
			scene.play_human(a["c"])


## Saves the hand at this decision point, frees the scene, and checks a fresh instance.
func _maybe_resume() -> void:
	if resume_checks >= RESUME_TARGET or rng.randf() >= RESUME_CHANCE:
		return
	var before: Dictionary = scene.hand_snapshot()
	var saved := JSON.stringify(before)
	scene.persist()
	scene.queue_free()
	await process_frame
	scene = _new_scene()
	for i in 3:
		await process_frame
	var after: Dictionary = scene.hand_snapshot()
	var ok: bool = JSON.stringify(after) == saved and after.keys() == before.keys()
	resume_checks += 1
	if not ok:
		resume_mismatches += 1
	expect(ok, "a saved hand resumes unchanged (phase %s)" % str(before.get("phase", "?")))


func _decide() -> void:
	decisions += 1
	if scene.phase == "call1" or scene.phase == "call2":
		if rng.randf() < 0.3:
			scene.toggle_alone()
	await _maybe_resume()
	var a := _pick()
	var pre := JSON.stringify(scene.hand_snapshot())
	var pre_scores := JSON.stringify(scene.scores)
	_do(a)
	var changed: bool = JSON.stringify(scene.hand_snapshot()) != pre
	expect(changed, "a legal %s is accepted" % a["kind"])
	if changed and scene.can_undo():
		scene.undo()
		undo_checks += 1
		var same: bool = JSON.stringify(scene.hand_snapshot()) == pre and JSON.stringify(scene.scores) == pre_scores
		if not same:
			undo_mismatches += 1
		expect(same, "undo restores the table before a %s" % a["kind"])
		_do(a)


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	rng.seed = 20261216
	scene = _new_scene()
	for i in 4:
		await process_frame
	var seed_no := 0
	while seed_no < MAX_SEEDS and (undo_checks < UNDO_TARGET or resume_checks < RESUME_TARGET or seed_no < MIN_SEEDS):
		scene.qa_reset(1000 + seed_no)
		seed_no += 1
		var steps := 0
		while steps < STEPS_PER_SEED:
			steps += 1
			var ph: String = scene.phase
			if ph == "hand_end":
				scene.next_hand()
			elif ph == "finished":
				scene.new_game()
			elif ph == "trick":
				scene.collect()
			elif scene.turn == 0 and ph in DECISION_PHASES:
				await _decide()
			else:
				scene._pump()
	expect(undo_checks >= UNDO_TARGET, "at least %d undo comparisons (%d)" % [UNDO_TARGET, undo_checks])
	expect(resume_checks >= RESUME_TARGET, "at least %d resume comparisons (%d)" % [RESUME_TARGET, resume_checks])
	expect(undo_mismatches == 0, "no undo mismatches (%d)" % undo_mismatches)
	expect(resume_mismatches == 0, "no resume mismatches (%d)" % resume_mismatches)
	print("undo stress seeds=%d decisions=%d undo_comparisons=%d undo_mismatches=%d resume_comparisons=%d resume_mismatches=%d" % [seed_no, decisions, undo_checks, undo_mismatches, resume_checks, resume_mismatches])
	scene.queue_free()
	await process_frame
	_clean()
	print("undo stress checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
