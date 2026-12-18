extends SceneTree
const I18n = preload("res://scripts/i18n.gd")
## Journey: a won board records one milestone per board key (replays do not double count), the
## tenth board shows First Ten on its end sheet, a daily win records today, progress from before
## milestones is credited once and silently, and the menu shows the journey section.
const Daily = preload("res://scripts/daily.gd")
const Milestones = preload("res://scripts/milestones.gd")
const SAVE := "user://mine_sweep_v1.json"
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	# English assertions hold on any machine language (the locale gate sets its own).
	I18n.forced_device = "en"
	TranslationServer.set_locale("en")
	var watchdog := create_timer(200.0)
	watchdog.timeout.connect(func() -> void:
		push_error("journey watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	for p in [SAVE, SAVE + ".tmp", "user://milestones.json", "user://milestones.json.tmp",
			"user://daily.json", "user://daily.json.tmp"]:
		if FileAccess.file_exists(p):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(p))
	Milestones.clear_all()
	Daily.clear_all()


## Forgets the in-memory copies, as an app restart would, so the next read comes from disk.
func _restart_progress() -> void:
	Milestones._loaded = false
	Daily._loaded = false


func _settle(n: int = 3) -> void:
	for i in n:
		await process_frame


func _new_scene() -> Node:
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	root.add_child(scene)
	return scene


## Every label text under the sheet layer (end sheet, menu, help).
func _texts(scene: Node) -> Array[String]:
	var out: Array[String] = []
	for node in scene.sheet_layer.find_children("*", "Label", true, false):
		out.append((node as Label).text)
	return out


func _run() -> void:
	_clean()
	root.size = Vector2i(375, 667)
	var scene: Node = _new_scene()
	await _settle(5)

	# (a) A win records one journey board; winning the same board again does not count twice.
	scene.qa_reset(7, 0)
	await _settle(1)
	scene.qa_play_moves(400)
	expect(scene.st["phase"] == "won", "board 7 is won by hints")
	expect(Milestones.solved_count() == 1 and Milestones._solved.has("L0-B7"), "a win records one journey board")
	scene.retry()
	scene.qa_play_moves(400)
	expect(scene.st["phase"] == "won", "the replayed board is won again")
	expect(Milestones.solved_count() == 1, "winning the same board again does not double count (%d)" % Milestones.solved_count())

	# (b) The tenth distinct board earns First Ten, and its end sheet shows that line.
	var lines: Array[String] = []
	for i in 9:
		scene.start_board(0, false, true)
		scene.qa_play_moves(400)
		if scene.milestone_line != "":
			lines.append(scene.milestone_line)
	expect(Milestones.solved_count() == 10, "ten distinct boards are recorded (%d)" % Milestones.solved_count())
	expect(lines.size() == 1 and lines[0].contains("First Ten"), "the tenth board returns the First Ten line")
	await _settle(2)
	expect(scene.sheets.is_open(), "the end sheet opens after the win")
	expect(lines.size() == 1 and _texts(scene).has(lines[0]), "the end sheet shows the First Ten line")

	# (c) A daily win records today in the streak and under its own milestone key.
	scene.start_board(0, true, false)
	expect(scene.daily and scene.daily_date == Daily.today(), "a daily board remembers the date it started on")
	scene.qa_play_moves(400)
	expect(scene.st["phase"] == "won", "the daily board is won by hints")
	expect(Daily.is_solved(Daily.today()), "a daily win records today")
	expect(Milestones._solved.has("D0-" + Daily.today()), "a daily win has its own milestone key")
	expect(scene.milestone_line == "", "the eleventh board shows no badge line")
	scene.queue_free()
	await _settle(2)

	# (d) Progress from before milestones is credited once, silently, and not again on the next load.
	_clean()
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string(JSON.stringify({"version": 1, "state": {"level": 0, "board_no": [1, 1, 1], "cleared": [4, 3, 5], "daily": false}}))
	f.close()
	_restart_progress()
	scene = _new_scene()
	await _settle(5)
	expect(Milestones.solved_count() == 12, "old progress of 12 boards is credited (%d)" % Milestones.solved_count())
	expect(scene.milestone_line == "" and not scene.sheets.is_open(), "the legacy credit shows no line")
	expect(scene.milestones_migrated, "the migration flag is saved")
	scene.queue_free()
	await _settle(2)
	_restart_progress()
	scene = _new_scene()
	await _settle(5)
	expect(Milestones.solved_count() == 12, "loading again does not credit old progress again (%d)" % Milestones.solved_count())

	# (e) The menu shows the Journey heading, the boards cleared count and the next goal.
	scene.sheets.open_menu()
	await _settle(3)
	var texts := _texts(scene)
	expect(texts.has("Journey"), "the menu has a Journey heading")
	var goal := Milestones.next_text(Milestones.STEPS.back())
	expect(goal != "" and texts.has(goal), "the menu shows the next goal (%s)" % goal)
	expect(texts.has("%d boards cleared" % scene.cleared_total()), "the menu shows the boards cleared count")
	expect(not texts.has("Boards cleared: %d" % scene.cleared_total()), "the old plain boards cleared line is gone")

	scene.queue_free()
	await _settle(2)
	_clean()
	print("journey checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
