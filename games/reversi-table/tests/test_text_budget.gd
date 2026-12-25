extends SceneTree
## Text budget (play-first gate): with the "?" help sheet closed and the first-board coach finished,
## the play screen at 414 x 896 shows no instruction words. While the coach runs, its one line is the
## status line (the coach card is gone), so that line is the only instruction text on screen. Not
## counted: the title, the two plaques (names and counts are state), the status line, the button
## texts and the help sheet. Also: the status line after a hint is at most 12 words in neighbour mode
## and in two-player mode.
const Save = preload("res://scripts/save.gd")
const P = preload("res://scripts/palette.gd")
const MAIN := "res://scenes/main.tscn"
const TITLE := "Reversi Table"
const BUDGET := 0
const STATUS_MAX_WORDS := 12

var checks: int = 0
var failures: int = 0
var _word_rx := RegEx.create_from_string("[A-Za-z0-9]")


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(120.0)
	watchdog.timeout.connect(func() -> void:
		push_error("text budget watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func _words(text: String) -> int:
	var count := 0
	for token in text.split(" ", false):
		if _word_rx.search(token) != null:
			count += 1
	return count


## Instruction words in visible labels on the play screen.
func _instruction_words(scene: Node) -> int:
	var skip: Array = [scene.opp_plaque["panel"], scene.you_plaque["panel"], scene.sheet_layer]
	var total := 0
	for node in scene.find_children("*", "Label", true, false):
		var label := node as Label
		if not label.is_visible_in_tree() or label.text.strip_edges() == "" or label.text == TITLE:
			continue
		if label == scene.status_label:
			continue
		var in_skipped := false
		for area in skip:
			in_skipped = in_skipped or area.is_ancestor_of(label) or area == label
		if in_skipped:
			continue
		total += _words(label.text)
	return total


func _run() -> void:
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	root.size = Vector2i(414, 896)
	var scene: Node = load(MAIN).instantiate()
	root.add_child(scene)
	await _settle(4)
	scene.qa_reset(1)
	await _settle(2)

	# Before: the first-board coach runs in the status line; no coach card exists any more.
	scene.coach_step = 0
	scene.render()
	await _settle(2)
	var before := _instruction_words(scene)
	expect(scene.status_label.text == P.COACH[0], "the coach shows its first line in the status line")
	expect(not scene.has_method("_got_it") and scene.find_children("CoachCard", "", true, false).is_empty(), "there is no coach card")

	# After: the coach has finished (its last step is done) and the help sheet is closed.
	scene.coach_step = P.COACH.size()
	scene.render()
	await _settle(2)
	expect(not scene.sheet_layer.get_child_count() > 0, "the help sheet is closed on the play screen")
	var after := _instruction_words(scene)
	expect(after <= BUDGET, "the play screen has at most %d instruction words with the sheet closed (%d)" % [BUDGET, after])
	print("text budget: %d instruction words (with the coach line in the status line: %d)" % [after, before])

	# The status line after a hint is short, in neighbour mode and in two-player mode.
	scene.hint()
	var neighbour_status: String = scene.status_label.text
	expect(_words(neighbour_status) <= STATUS_MAX_WORDS,
		"the neighbour hint status is at most %d words (\"%s\")" % [STATUS_MAX_WORDS, neighbour_status])
	expect(neighbour_status == P.HINT_NEIGHBOUR, "the neighbour hint status names the move (got \"%s\")" % neighbour_status)

	scene.next_two = true
	scene.new_game()
	scene.hint()
	var two_status: String = scene.status_label.text
	expect(_words(two_status) <= STATUS_MAX_WORDS,
		"the two-player hint status is at most %d words (\"%s\")" % [STATUS_MAX_WORDS, two_status])
	expect(two_status == P.HINT_TWO % "Ink", "the two-player hint status names the side (got \"%s\")" % two_status)
	expect(_instruction_words(scene) <= BUDGET, "two-player play screen stays within the text budget after a hint")

	scene.queue_free()
	await process_frame
	DirAccess.remove_absolute(ProjectSettings.globalize_path(Save.PATH))
	print("text budget checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
