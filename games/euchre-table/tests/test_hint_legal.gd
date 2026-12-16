extends SceneTree
## Hint legality and brevity (checklist G8, D4). Over seeded hands, every hint is a
## legal move in its phase, a stuck dealer is never told to pass, and each "Why" reads
## in 16 words or fewer with no exclamation mark. Some of your turns take a random
## legal action instead of the hint, so the hints see varied positions.
const R = preload("res://scripts/rules.gd")
const MAIN := "res://scenes/main.tscn"
const MIN_POSITIONS := 2000
const MAX_SEEDS := 600
const WHY_WORDS := 16
const NOTE_WORDS := 10
const RANDOM_CHANCE := 0.3
const DECISION_PHASES := ["call1", "call2", "discard", "play"]
var checks := 0
var failures := 0
var positions := 0
var stuck_positions := 0
var per_phase := {"call1": 0, "call2": 0, "discard": 0, "play": 0}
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
		push_error("hint watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in ["user://euchre_v1.json", "user://euchre_v1.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))


func _words(text: String) -> int:
	return text.split(" ", false).size()


## Checks the hint for the current decision point, then acts on it or on a random legal move.
func _decide() -> void:
	var ph: String = scene.phase
	scene.hint()
	positions += 1
	per_phase[ph] += 1
	var was_stuck: bool = scene.stuck()
	if was_stuck:
		stuck_positions += 1
	match ph:
		"call1":
			expect(scene.hint_call == "order" or scene.hint_call == "pass", "round one hint is order or pass (%s)" % str(scene.hint_call))
		"call2":
			if was_stuck:
				expect(scene.hint_call is int, "a stuck dealer is told to name a suit (%s)" % str(scene.hint_call))
			else:
				expect(scene.hint_call == "pass" or scene.hint_call is int, "round two hint is pass or a suit (%s)" % str(scene.hint_call))
			if scene.hint_call is int:
				expect(scene.hint_call >= 0 and scene.hint_call <= 3 and scene.hint_call != R.suit(scene.up), "the hinted suit is not the turned suit (%s)" % str(scene.hint_call))
		"discard":
			expect(scene.hint_card in scene.hands[0], "the discard hint is a card you hold")
		"play":
			expect(scene.hint_card in R.legal(scene.hands[0], scene.trick, scene.trump), "the play hint is a legal card")
	expect(str(scene.why_text).length() > 0, "every hint has a reason (%s)" % ph)
	expect(_words(scene.why_text) <= WHY_WORDS, "the reason is at most %d words (%d): %s" % [WHY_WORDS, _words(scene.why_text), scene.why_text])
	expect(not "!" in scene.why_text, "no exclamation mark in the reason: %s" % scene.why_text)
	expect(_words(scene.note) <= NOTE_WORDS, "the status hint is at most %d words (%d): %s" % [NOTE_WORDS, _words(scene.note), scene.note])
	_act(ph)


func _act(ph: String) -> void:
	if rng.randf() < RANDOM_CHANCE:
		_act_random(ph)
		return
	match ph:
		"call1":
			if scene.hint_call == "order":
				scene.order_up()
			else:
				scene.pass_call()
		"call2":
			if scene.hint_call is int:
				scene.name_suit(scene.hint_call)
			else:
				scene.pass_call()
		"discard":
			scene.discard(scene.hint_card)
		"play":
			scene.play_human(scene.hint_card)


func _act_random(ph: String) -> void:
	match ph:
		"call1":
			if rng.randf() < 0.5:
				scene.order_up()
			else:
				scene.pass_call()
		"call2":
			var suits: Array = []
			for s in 4:
				if s != R.suit(scene.up):
					suits.append(s)
			if scene.stuck() or rng.randf() < 0.6:
				scene.name_suit(suits[rng.randi_range(0, suits.size() - 1)])
			else:
				scene.pass_call()
		"discard":
			var held: Array = scene.hands[0]
			scene.discard(held[rng.randi_range(0, held.size() - 1)])
		"play":
			var legal: Array = R.legal(scene.hands[0], scene.trick, scene.trump)
			scene.play_human(legal[rng.randi_range(0, legal.size() - 1)])


func _run() -> void:
	_clean()
	root.size = Vector2i(414, 896)
	rng.seed = 20261216
	scene = load(MAIN).instantiate()
	scene.instant = true
	root.add_child(scene)
	for i in 4:
		await process_frame
	var seed_no := 0
	while positions < MIN_POSITIONS and seed_no < MAX_SEEDS:
		scene.qa_reset(5000 + seed_no)
		seed_no += 1
		var guard := 0
		while not (scene.phase in ["hand_end", "finished"]) and guard < 200:
			guard += 1
			if scene.phase == "trick":
				scene.collect()
			elif scene.turn == 0 and scene.phase in DECISION_PHASES:
				_decide()
			else:
				scene._pump()
		expect(guard < 200, "a hand finishes (seed %d)" % (5000 + seed_no - 1))
	expect(positions >= MIN_POSITIONS, "at least %d hinted positions (%d)" % [MIN_POSITIONS, positions])
	expect(stuck_positions > 0, "stuck dealer positions are covered (%d)" % stuck_positions)
	print("hint positions=%d seeds=%d call1=%d call2=%d discard=%d play=%d stuck=%d" % [positions, seed_no, per_phase["call1"], per_phase["call2"], per_phase["discard"], per_phase["play"], stuck_positions])
	scene.queue_free()
	await process_frame
	_clean()
	print("hint legal checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
