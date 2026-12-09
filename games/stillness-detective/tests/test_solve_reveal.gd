extends SceneTree
## Solve reveal checks: the calm solved look plays once after a correct answer
## (animated, or at once with reduce motion), a solved case always opens with the
## finished look, restart clears it, the stamp text avoids the hidden-rule words,
## and the room draws at the middle and end of the reveal without errors.

const Rules = preload("res://scripts/case_rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")

const TEAHOUSE_CLUES: Array = ["floor_ring", "ticking", "draft", "latch_thread", "ledger"]
const CASE_ID: String = "teahouse"
const SEED: int = 7
const REVEAL_WAIT: float = 1.6

var checks: int = 0
var failures: int = 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.LEGACY_PATH]:
		for suffix in ["", ".tmp"]:
			if FileAccess.file_exists(path + suffix):
				DirAccess.remove_absolute(ProjectSettings.globalize_path(path + suffix))


## Puts the main scene in a phone-sized viewport and lets it lay out.
func _mount(size: Vector2i) -> Array:
	var vp := SubViewport.new()
	vp.size = size
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	var app: Node = load("res://scenes/main.tscn").instantiate()
	vp.add_child(app)
	for i in range(4):
		await process_frame
	return [vp, app]


## A fully found teahouse with the question open and not yet answered.
func _found_state(app: Node) -> void:
	app.state = Rules.restore_case(SEED, "standard", CASE_ID, TEAHOUSE_CLUES, false)
	app._refresh()


## The option index that holds the correct answer in this state's shuffled order.
func _correct_index(app: Node) -> int:
	var options: Array = app.state["options"]
	return options.find(String(app.spec["correct"]))


func _run() -> void:
	_cleanup()
	var parts: Array = await _mount(Vector2i(414, 896))
	var vp: SubViewport = parts[0]
	var app: Node = parts[1]

	# 1) An unsolved teahouse shows no solved look.
	expect(app.spec["id"] == CASE_ID and not bool(app.state["solved"]), "the scene opens an unsolved teahouse")
	expect(app.room.solve_t == 0.0, "an unsolved room has solve_t 0.0")

	# 2) A correct answer plays the reveal over time, with reduce motion off.
	app.data["reduce_motion"] = false
	_found_state(app)
	app._on_option_pressed(_correct_index(app))
	expect(bool(app.state["solved"]), "the correct answer solves the case")
	expect(app.room.solve_t < 1.0, "the reveal starts below full (%.2f)" % app.room.solve_t)
	await create_timer(REVEAL_WAIT).timeout
	expect(app.room.solve_t == 1.0, "the reveal finishes at exactly 1.0 (%.3f)" % app.room.solve_t)

	# 3) With reduce motion on, the finished look appears at once.
	app.data["reduce_motion"] = true
	app.room.show_solved(false)
	_found_state(app)
	app._on_option_pressed(_correct_index(app))
	expect(bool(app.state["solved"]), "the correct answer solves the case under reduce motion")
	expect(app.room.solve_t == 1.0, "reduce motion shows the solved look at once (%.2f)" % app.room.solve_t)
	app.data["reduce_motion"] = false

	# 4) Re-opening a solved case shows the finished look immediately.
	app._open_case(CASE_ID)
	expect(bool(app.state["solved"]), "the reopened case is solved")
	expect(app.room.solve_t == 1.0, "a solved case opens with the finished look")

	# 5) Restart clears the solved look.
	app._on_restart_pressed()
	expect(app.room.solve_t == 0.0, "restart clears the solved look")
	expect(not bool(app.state["solved"]), "restart leaves the case unsolved")

	# 6) The stamp text contains no hidden-rule phrasing.
	var stamp: String = Copy.CASE_CLOSED_STAMP.to_lower()
	expect(stamp == "case closed", "the stamp reads CASE CLOSED")
	for word in Copy.HIDDEN_RULE_WORDS:
		expect(not stamp.contains(String(word).to_lower()), "the stamp avoids the hidden-rule phrase '%s'" % word)

	# 7) Drawing at the middle and end of the reveal raises no errors.
	_found_state(app)
	for level in [0.5, 1.0]:
		app.room.solve_t = level
		app.room.queue_redraw()
		for i in range(3):
			await process_frame
		expect(is_instance_valid(app.room), "the room draws at solve_t %.1f" % level)

	vp.queue_free()
	await process_frame
	## Let the audio server drop the solve sound's playback before the test quits.
	await create_timer(0.8).timeout
	_cleanup()
	print("Stillness Detective solve reveal: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
