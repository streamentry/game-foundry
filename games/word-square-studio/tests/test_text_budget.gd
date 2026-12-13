extends SceneTree
## Text budget on the play screen (play-first rule). With the help sheet closed:
##   1. the board's rules paragraph is not on the play screen (it lives in the "?" sheet);
##   2. board 1 shows one moment line, at most 8 words;
##   3. no instruction line shows on later boards.
const Progress = preload("res://scripts/progress.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const FIRST_BOARD_WORDS := 8
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(15.0)
	watchdog.timeout.connect(func() -> void:
		push_error("Text budget test watchdog")
		quit(1))
	call_deferred("_run")


func _run() -> void:
	DailyBoard.clear_all()
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	var packed: PackedScene = load("res://scenes/main.tscn")
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame

	expect(not app.help_sheet.visible, "help sheet is closed for the budget check")
	expect(not app.intro.is_visible_in_tree(), "rules paragraph is not on the play screen")
	expect(app.help_label.is_visible_in_tree(), "board 1 shows its one moment line")
	var words: int = str(app.help_label.text).split(" ", false).size()
	expect(words <= FIRST_BOARD_WORDS, "board 1 moment line within %d words (has %d)" % [FIRST_BOARD_WORDS, words])

	Progress.set_level(app.state, 1)
	app._load_level(0)
	await process_frame
	expect(not app.help_label.is_visible_in_tree(), "the moment line is gone after board 1")
	expect(not app.intro.is_visible_in_tree(), "rules paragraph stays off the play screen on board 2")

	app.queue_free()
	await process_frame
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	print("Text budget: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
