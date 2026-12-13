extends SceneTree
## Decision for DESIGN.md known gap G4 (recorded 2026-12-14): a board's unlock is permanent.
## Solving a board unlocks the next one; Undo of that completing move does not re-lock it,
## so a player is never punished for undoing. This test pins that behaviour.
const Factory = preload("res://scripts/level_factory.gd")
const Progress = preload("res://scripts/progress.gd")
const Rules = preload("res://scripts/rules.gd")
const DailyBoard = preload("res://scripts/daily_board.gd")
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
		push_error("Unlock permanence test watchdog")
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

	expect(app.next_button.disabled, "next board is locked before the first solve")
	for word_id in Factory.reference_solution(0):
		app._choose(int(word_id))
	expect(Rules.complete(app.level, app.state["entries"]), "first board solved")
	expect(not app.next_button.disabled, "solving unlocks the next board")

	app._undo()
	await process_frame
	expect(not Rules.complete(app.level, app.state["entries"]), "Undo reopens the solved board")
	expect(int(app.state["unlocked"]) == 2, "unlock count stays at board 2 after Undo")
	expect(Progress.can_advance(app.state), "next board stays unlocked after Undo")
	expect(not app.next_button.disabled, "Next stays enabled after Undo")

	app.queue_free()
	await process_frame
	if FileAccess.file_exists(Progress.FILE_PATH):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(Progress.FILE_PATH))
	print("Unlock permanence: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
