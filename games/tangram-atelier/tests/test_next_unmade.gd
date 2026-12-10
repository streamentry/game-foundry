## The summary card's Next figure goes to the next figure not yet made; plain Next still steps one.
extends SceneTree

const Display = preload("res://scripts/kit/display.gd")

const SAVE := "user://playtest_v1.json"
const MAIN := "res://scenes/main.tscn"

var failures := 0
var checks := 0


func _initialize() -> void:
	call_deferred("run")


func check(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error(what)
		print("FAIL: " + what)


func settle(frames: int = 4) -> void:
	for i in range(frames):
		await process_frame


func clear_save() -> void:
	if FileAccess.file_exists(SAVE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(SAVE))


func run() -> void:
	clear_save()
	Display.clear_saved()
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await settle(4)
	scene.set_reduced_motion(true)
	await settle(2)
	var last: int = scene.figures.size() - 1

	# Fresh save: nothing is made, so the first unmade figure after 0 is 1.
	check(scene.next_unmade(0) == 1, "fresh save: next unmade after 0 is 1")

	# Finish figures 1 and 2.
	scene.goto_figure(1)
	scene.qa_play_moves(7)
	check(scene.figure_done(1), "figure 1 is finished by qa_play_moves(7)")
	scene.goto_figure(2)
	scene.qa_play_moves(7)
	check(scene.figure_done(2), "figure 2 is finished by qa_play_moves(7)")

	# Finish figure 0: 1 and 2 are made, so the next unmade after 0 is 3.
	scene.goto_figure(0)
	scene.qa_play_moves(7)
	check(scene.figure_done(0), "figure 0 is finished by qa_play_moves(7)")
	check(scene.next_unmade(0) == 3, "after 0,1,2 are made the next unmade after 0 is 3")

	# The summary card's button goes to figure 3, not figure 1.
	scene.next_unmade_figure()
	check(scene.index == 3, "next unmade figure moves from 0 to 3")

	# From the last figure, the search wraps to the first unmade figure.
	scene.goto_figure(last)
	scene.qa_play_moves(7)
	check(scene.figure_done(last), "last figure is finished by qa_play_moves(7)")
	check(scene.next_unmade(last) == 3, "from the last figure the search wraps to figure 3")
	check(not scene.win_next_btn.disabled, "Next figure stays enabled on the last figure while others are unmade")

	# Plain next still steps one at a time.
	scene.goto_figure(0)
	scene.next_figure()
	check(scene.index == 1, "plain next_figure steps from 0 to 1")

	scene.queue_free()
	await settle(2)
	clear_save()
	Display.clear_saved()
	print("next unmade checks=%d failures=%d" % [checks, failures])
	print("NEXT_UNMADE_FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
