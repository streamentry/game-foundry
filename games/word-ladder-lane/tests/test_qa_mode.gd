extends SceneTree
## Capture modes (tools/qa_shot.gd) on the real scene: each mode is reached by real moves and really
## shows the state its name promises.
const Factory = preload("res://scripts/level_factory.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const Milestones = preload("res://scripts/milestones.gd")
const HintLog = preload("res://scripts/hint_log.gd")
const LetterWheel = preload("res://scripts/letter_wheel.gd")
const MODES := ["choose", "try", "mid", "hint", "long", "full", "solved", "daily", "help", "menu"]

var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	var watchdog := create_timer(55.0)
	watchdog.timeout.connect(func() -> void:
		push_error("FAIL: QA mode watchdog, a capture mode did not finish")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for file in DirAccess.get_files_at("user://"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://" + file))
	Daily.clear_all()
	DailyBoard.clear_all()
	Milestones.clear_all()
	HintLog.clear_all()


func _run() -> void:
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "project scene loads")
	if packed == null:
		quit(1)
		return
	for mode in MODES:
		await _check_mode(packed, mode)
	_clean()
	print("QA mode checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)


func _check_mode(packed: PackedScene, mode: String) -> void:
	_clean()
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	app.qa_mode(mode)
	for i in 8:
		await process_frame
	expect(app.motion.reduced_motion, "%s: motion is reduced for resting captures" % mode)
	var level: Dictionary = app.level
	var path: Array = app.state["path"]
	match mode:
		"choose":
			expect(app.chosen == 0 and app.wheel.letter() == str(level["start"])[0], "choose: the first tile is chosen and the wheel shows its letter")
		"try":
			expect(app.chosen == 0 and app.trying == "H" and app.wheel.letter() == "H", "try: the wheel shows a letter being tried")
			expect(app.chosen == 0 and app._changed(), "try: the tried letter differs from the rung")
		"mid":
			expect(int(app.state["level"]) == 60 and path.size() == 2, "mid: ladder 61 with two steps climbed")
			expect(app.chosen >= 0 and app._attempt() == level["route"][2], "mid: the next step is being tried")
		"hint":
			expect(int(app.state["level"]) == 60 and path.size() == 2, "hint: ladder 61 with two steps climbed")
			expect(app._changed() and app._attempt() == Hints.next_hint(level, path)["word"],
				"hint: the hinted letter is on the wheel after two presses")
			expect(app.status_label.text != "", "hint: the status line explains the hint")
		"long", "full":
			expect(int(app.state["level"]) == 199 and path.size() == 5, "%s: ladder 200 with five steps climbed" % mode)
			expect(app.heading.text == "Ladder 200", "%s: the heading names ladder 200" % mode)
		"solved":
			expect(Rules.complete(level, path), "solved: ladder 1 is climbed to the goal")
			expect(app.solved_box.visible and app.lane.evening, "solved: the win shows and the evening lights")
		"daily":
			expect(app._in_daily() and path.size() == 1, "daily: Today's board is open with one step")
			expect(app.sheets.daily_button.text == "Back to my boards", "daily: the Menu offers Back to my boards")
		"help":
			expect(app.sheets.is_open() and app.sheets.help.visible and not app.sheets.menu.visible, "help: the How to climb sheet is open")
			expect(app.sheets.why_label.text != "", "help: the Why line has its text")
		"menu":
			expect(app.sheets.is_open() and app.sheets.menu.visible and not app.sheets.help.visible, "menu: the Menu sheet is open")
			expect(app.sheets.chapter_label.text != "", "menu: the chapter line has its text")
	app.queue_free()
	await process_frame
	await process_frame
