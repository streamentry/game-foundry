extends SceneTree
## The system review request: asked at most once per release, only after boards finished on three
## different days, only when a finished board is at rest, and never without the native plugin.
const R = preload("res://scripts/rules.gd")
const ReviewBridge = preload("res://scripts/foundry/review_bridge.gd")
const Milestones = preload("res://scripts/milestones.gd")
const Daily = preload("res://scripts/daily.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
const SAVE := "user://killer_sudoku_v1.json"
const GATE := "user://foundry_review_gate.json"
var checks := 0
var failures := 0
var asked := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(100.0).timeout.connect(func() -> void:
		push_error("FAIL: review watchdog")
		quit(1))
	call_deferred("_run")


func _clean() -> void:
	DailyBoard.clear_all()
	Milestones.clear_all()
	Daily.clear_all()
	asked = 0
	for f in [SAVE, SAVE + ".tmp", GATE, GATE + ".tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))


func _settle(n: int = 4) -> void:
	for i in n:
		await process_frame


func _open(plugin: bool = true) -> Node:
	root.size = Vector2i(414, 896)
	var scene: Node = load("res://scenes/main.tscn").instantiate()
	scene.instant = true
	if plugin:
		scene.review = ReviewBridge.new(GATE, func() -> bool:
			asked += 1
			return true)
	root.add_child(scene)
	await _settle(5)
	return scene


func _again(scene: Node, plugin: bool = true) -> Node:
	scene.queue_free()
	await _settle()
	return await _open(plugin)


## Two finished days already on record, the last one yesterday.
func _two_days(extra: Dictionary = {}) -> void:
	var gate := {"count": 2, "days": 2, "day": ReviewBridge.local_day_ordinal() - 1, "attempt_day": 0, "release": 0}
	gate.merge(extra, true)
	_write(GATE, gate)
	_write(SAVE, {"version": 1, "state": {"finished": gate["count"], "coach": 9}})


func _write(path: String, data: Dictionary) -> void:
	var f := FileAccess.open(path, FileAccess.WRITE)
	f.store_string(JSON.stringify(data))
	f.close()


func _gate() -> Dictionary:
	return JSON.parse_string(FileAccess.get_file_as_string(GATE)) if FileAccess.file_exists(GATE) else {}


func _finish(scene: Node) -> void:
	scene.vals = scene.p["solution"].duplicate()
	scene._after_move()
	await _settle()


func _press(scene: Node, text: String) -> void:
	for b in scene.sheet_layer.find_children("*", "Button", true, false):
		if b.text == text:
			b.pressed.emit()
			await _settle()
			return
	expect(false, "a button says " + text)


func _run() -> void:
	_clean()
	var scene := await _open()
	await _finish(scene)
	await _press(scene, "View the board")
	expect(asked == 0 and int(_gate()["days"]) == 1, "one day of play is not enough")
	scene.restart_board()
	await _finish(scene)
	expect(scene.finished == 2 and int(_gate()["count"]) == 2 and int(_gate()["days"]) == 1, "a second finish the same day counts, the day does not")
	scene._after_move()
	expect(scene.finished == 2, "the same finish is counted once")
	scene = await _again(scene)
	expect(scene.finished == 2, "the count survives a restart")
	scene.queue_free()
	await _settle()

	_clean()
	_two_days()
	scene = await _open()
	expect(asked == 0, "never at launch")
	await _finish(scene)
	expect(asked == 0, "never over the solved sheet")
	await _press(scene, "View the board")
	expect(asked == 1, "asked when the finished board is at rest")
	scene.sheets.open_boards()
	await _settle()
	scene.restart_board()
	await _finish(scene)
	await _press(scene, "Boards")
	expect(asked == 1, "asked once per release")
	scene = await _again(scene)
	await _finish(scene)
	await _press(scene, "View the board")
	expect(asked == 1, "and not again after a restart")
	scene.queue_free()
	await _settle()

	_clean()
	_two_days()
	scene = await _open()
	await _finish(scene)
	await _press(scene, "Next board")
	expect(asked == 0 and not scene.is_done(), "never on the way into the next board")
	scene.sheets.open_menu()
	await _settle()
	await _press(scene, "Close")
	scene.sheets.open_boards()
	await _settle()
	expect(asked == 0, "never in the middle of a board")
	scene.queue_free()
	await _settle()

	_clean()
	_two_days()
	scene = await _open()
	await _finish(scene)
	await _press(scene, "Boards")
	expect(asked == 1, "going to the boards from a finished board is a pause too")
	scene.queue_free()
	await _settle()

	_clean()
	_two_days()
	scene = await _open()
	scene.enter_daily()
	await _finish(scene)
	expect(scene.finished == 3, "today's board counts as a finished board")
	await _press(scene, "View the board")
	expect(asked == 1, "with the same single budget")
	scene.restart_board()
	await _finish(scene)
	expect(scene.finished == 4, "today's board counts again after a restart")
	scene.queue_free()
	await _settle()

	_clean()
	_two_days({"count": 9, "days": 3, "attempt_day": ReviewBridge.local_day_ordinal() - 119, "release": 1})
	scene = await _open()
	await _finish(scene)
	await _press(scene, "View the board")
	expect(asked == 0, "not within 120 days, nor twice for one release")
	scene.queue_free()
	await _settle()

	_clean()
	_two_days()
	scene = await _open(false)
	await _finish(scene)
	await _press(scene, "View the board")
	expect(int(_gate()["release"]) == 0, "without the native plugin nothing is asked and the chance is kept")
	scene.queue_free()
	await _settle()

	_clean()
	_two_days({"count": 50})
	DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))
	scene = await _open()
	await _finish(scene)
	expect(scene.finished == 51 and int(_gate()["days"]) == 3, "a lost save does not hold the count back")
	scene.queue_free()
	await _settle()

	_clean()
	scene = await _open()
	scene.sheets.open_boards()
	scene.goto_board(2)
	await _finish(scene)
	await _press(scene, "View the board")
	expect(root.gui_get_focus_owner() == scene.next_btn, "closing the solved sheet leads to Next board, not to the menu")
	scene.queue_free()
	await _settle()

	_clean()
	_write(GATE, {"count": "broken"})
	scene = await _open()
	await _finish(scene)
	await _press(scene, "View the board")
	expect(asked == 0 and scene.is_done(), "a damaged record means no request, and play goes on")
	scene.queue_free()
	await _settle()

	_clean()
	print("review checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
