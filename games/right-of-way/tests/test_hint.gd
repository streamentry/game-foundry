extends SceneTree
## Hint: the pure ranking in Rules.hint, and the Hint button in the scene. Pressing
## Hint names one legal swipe and changes nothing else. Games played by always
## following the hint should last longer than seeded random games (medians printed).
const Rules = preload("res://scripts/rules.gd")

const GAMES: int = 200
const MOVE_CAP: int = 2000
const SCENE_SEED: int = 12345

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog: SceneTreeTimer = create_timer(180.0)
	watchdog.timeout.connect(_watchdog)
	call_deferred("_run")


func _watchdog() -> void:
	push_error("Hint test watchdog: the run did not finish")
	quit(1)


func _tokens(spec: Dictionary) -> Array:
	var out: Array = []
	for _i in 16:
		out.append(".")
	for k in spec.keys():
		out[int(k)] = spec[k]
	return out


func _vehicles(cells: Array) -> int:
	var n: int = 0
	for c in cells:
		if c != null and c["kind"] == "vehicle":
			n += 1
	return n


func _pure_checks() -> void:
	# Two equal tiers side by side: left and right both merge them for 4 points.
	# Left comes first in DIRECTIONS, and the empty-cell count ties, so left wins.
	var pair: Dictionary = Rules.state_from(Rules.parse_board(_tokens({1: "H1", 2: "H1"})), 5, 99)
	var h: Dictionary = Rules.hint(pair)
	expect(h["dir"] == "left", "the hint picks left for a pair that merges either way: %s" % str(h))
	expect(int(h["score"]) == 4, "the hinted merge scores 4 points (tier 2 is worth 4)")
	expect(int(h["merges"]) == 1, "the hinted merge counts one merge")
	var before_json: String = JSON.stringify(pair)
	expect(JSON.stringify(Rules.hint(pair)) == JSON.stringify(h), "the same state gives the same hint")
	expect(JSON.stringify(pair) == before_json, "hint does not change its input state")

	# An override is consumed by the H1 that reaches it: the vehicle stays, so no merge.
	var override: Dictionary = Rules.state_from(Rules.parse_board(_tokens({0: "H1", 1: "X"})), 5, 99)
	var only_right: Dictionary = Rules.hint(override)
	expect(only_right["dir"] == "right", "the only legal swipe is right: %s" % str(only_right))
	expect(int(only_right["merges"]) == 0, "consuming an override is not a merge")
	expect(int(only_right["score"]) == 0, "consuming an override scores nothing")

	# Full board with no legal swipe (the game-over fixture from the scene test).
	var dead: Dictionary = Rules.state_from(Rules.parse_board([
		"H1", "H2", "H1", "H2", "H2", "H1", "H2", "H1",
		"H1", "H2", "H1", "H2", "H2", "H1", "H2", "H1",
	]), 5, 1)
	expect(bool(dead["over"]), "the fixture board is game over")
	var none: Dictionary = Rules.hint(dead)
	expect(none == {"dir": "", "score": 0, "merges": 0}, "a dead board gives no hint: %s" % str(none))


func play_hint(seed_value: int) -> Dictionary:
	var label: String = "hint game %d" % seed_value
	var state: Dictionary = Rules.new_game(seed_value)
	while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP:
		var h: Dictionary = Rules.hint(state)
		var dir: String = str(h["dir"])
		var legal: bool = dir != "" and Rules.legal_moves(state).has(dir)
		expect(legal, label + ": the hinted swipe is a legal move")
		if not legal:
			break
		var merged: int = _vehicles(state["cells"]) - _vehicles(Rules.preview(state, dir)["cells"])
		expect(merged == int(h["merges"]), label + ": merges matches the vehicle count drop")
		var nxt: Dictionary = Rules.apply_move(state, dir)
		expect(bool(nxt["changed"]) and Rules.valid_state(nxt), label + ": the hinted state stays valid")
		state = nxt
	return {"moves": int(state["moves"])}


func play_random(seed_value: int) -> Dictionary:
	var policy := RandomNumberGenerator.new()
	policy.seed = seed_value
	var state: Dictionary = Rules.new_game(seed_value)
	while not bool(state["over"]) and int(state["moves"]) < MOVE_CAP:
		var legal: Array = Rules.legal_moves(state)
		if legal.is_empty():
			break
		state = Rules.apply_move(state, str(legal[policy.randi_range(0, legal.size() - 1)]))
	return {"moves": int(state["moves"])}


func median(values: Array) -> float:
	var sorted: Array = values.duplicate()
	sorted.sort()
	return float(sorted[sorted.size() / 2])


func _scene_checks() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_reset(SCENE_SEED)
	await process_frame

	var button: Button = app.hint_button
	expect(button.custom_minimum_size.y >= 48.0, "the Hint button is at least 48 px tall")
	expect(button.get_theme_font_size("font_size") >= 16, "the Hint button text is at least 16 px")
	expect(button.accessibility_name == "Hint: suggest one swipe", "the Hint button has its spoken name")

	var before_game: String = JSON.stringify(app.game)
	var before_history: int = app.history.size()
	button.emit_signal("pressed")
	expect(JSON.stringify(app.game) == before_game, "pressing Hint leaves the game unchanged")
	expect(app.history.size() == before_history, "pressing Hint leaves the undo history unchanged")
	expect(app.status_label.text.begins_with("Hint:"), "the status names the hint: %s" % app.status_label.text)
	var suggested: String = app.hint_direction()
	expect(Rules.legal_moves(app.game).has(suggested), "the hinted direction is a legal move: '%s'" % suggested)
	var marked: Button = null
	for arrow in app.arrow_buttons:
		if str(arrow.get_meta("dir")) == suggested:
			marked = arrow
	expect(marked != null and marked.accessibility_name == "Swipe %s, suggested" % suggested,
		"the suggested arrow is named as suggested")

	app._move(suggested)
	expect(app.hint_direction() == "", "a successful move clears the hint")
	expect(app.hint_button != null and app.status_label.text.begins_with("Swiped"),
		"the move after a hint is a normal move: %s" % app.status_label.text)

	app.queue_free()
	await process_frame


func _run() -> void:
	_pure_checks()
	var hint_moves: Array = []
	var random_moves: Array = []
	for g in range(GAMES):
		var seed_value: int = 1000 + g * 7919
		hint_moves.append(int(play_hint(seed_value)["moves"]))
		random_moves.append(int(play_random(seed_value)["moves"]))
	var hint_median: float = median(hint_moves)
	var random_median: float = median(random_moves)
	print("Hint policy: median moves %.1f over %d games" % [hint_median, GAMES])
	print("Random policy: median moves %.1f over %d games" % [random_median, GAMES])
	expect(hint_median > random_median, "hint-led games last longer than random games (%.1f vs %.1f)" % [hint_median, random_median])
	await _scene_checks()
	print("Hint: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
