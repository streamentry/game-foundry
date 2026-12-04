extends SceneTree
## Side-by-side reveal: the panel stays hidden until a flower is found, shows the odd
## flower beside a usual one with the difference sentence, clears on Next / Previous /
## Retry, follows Practice, and appears at once with reduced motion.
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Coach = preload("res://scripts/coach.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Describe = preload("res://scripts/describe.gd")
const SETTINGS_PATH := "user://settings.json"
const MAX_PANEL_WIDTH := 339.0
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	call_deferred("_run")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _clean() -> void:
	DailyBoard.clear_all()
	Milestones.clear_all()
	_remove(Progress.FILE_PATH)
	_remove(Coach.PATH)
	_remove(SETTINGS_PATH)


func _check_shown(app, expected_index: int) -> void:
	var panel = app.compare_panel
	var board: Dictionary = app.board
	var answer: int = int(board["answer"])
	expect(panel.visible, "panel visible after solving")
	expect(panel.odd_card.motif == board["cards"][answer], "odd card shows the odd flower")
	expect(panel.odd_card.ordinal == answer, "odd card is indexed to the answer")
	expect(panel.odd_card.found, "odd card carries the check mark")
	expect(panel.other_card.ordinal != answer, "other card is a usual flower")
	expect(panel.other_card.motif == board["cards"][panel.other_card.ordinal],
		"other card shows the flower at its index")
	expect(not panel.other_card.found, "other card has no check mark")
	expect(panel.sentence.text == str(Describe.difference(board)["text"]),
		"sentence matches Describe.difference")
	expect(panel.sentence.text != "", "sentence is not empty")
	for card in [panel.odd_card, panel.other_card]:
		expect(card.focus_mode == Control.FOCUS_NONE, "compare cards are not focusable")
		expect(card.disabled, "compare cards are disabled")
	for caption in panel.captions:
		expect(caption.get_theme_font_size("font_size") >= 16, "compare captions are 16 px or larger")
	expect(panel.get_combined_minimum_size().x <= MAX_PANEL_WIDTH, "compare panel fits a 375 pt phone")


func _run() -> void:
	_clean()
	var scene: PackedScene = load("res://scenes/main.tscn")
	expect(scene != null, "main scene loads")
	if scene == null:
		quit(1)
		return
	var app = scene.instantiate()
	root.add_child(app)
	await process_frame

	expect(app.compare_panel != null, "main builds the compare panel")
	expect(not app.compare_panel.visible, "panel starts hidden")

	var answer: int = int(app.board["answer"])
	var wrong: int = (answer + 1) % int(app.board["count"])
	app._choose(wrong)
	expect(not app.compare_panel.visible, "panel stays hidden after a wrong pick")

	app._choose(answer)
	_check_shown(app, answer)

	app._next()
	expect(not app.compare_panel.visible, "Next hides the panel")

	app._previous()
	expect(not app.compare_panel.visible, "Previous hides the panel")

	app._choose(int(app.board["answer"]))
	expect(app.compare_panel.visible, "solving again shows the panel")
	app._restart()
	expect(not app.compare_panel.visible, "Retry hides the panel")

	app._toggle_practice()
	expect(not app.compare_panel.visible, "practice starts without a reveal")
	var practice_answer: int = int(app.board["answer"])
	app._choose(practice_answer)
	_check_shown(app, practice_answer)
	app._toggle_practice()
	expect(not app.compare_panel.visible, "leaving practice hides the panel")

	app._set_reduced_motion(true)
	app._choose(int(app.board["answer"]))
	expect(app.compare_panel.visible, "reduced motion: panel visible at once")
	expect(app.compare_panel.modulate.a == 1.0, "reduced motion: panel fully opaque at once")
	expect(app.compare_panel.scale == Vector2.ONE, "reduced motion: panel at rest scale")
	app._set_reduced_motion(false)

	app.queue_free()
	await process_frame
	_clean()
	print("Odd Bloom compare panel: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
