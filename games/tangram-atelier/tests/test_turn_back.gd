## Turn back: a counter-clockwise turn of the selected loose piece, and the row that holds it and Flip.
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

	# Fresh figure: nothing selected, so neither the row nor Turn back is shown.
	check(scene.selected == -1, "nothing is selected on a fresh figure")
	check(not scene.turn_back_btn.visible, "Turn back is hidden with nothing selected")
	check(not scene.piece_row.visible, "piece row is hidden with nothing selected")

	# Turn back with nothing selected changes nothing.
	var before: Array = scene.entry()["pieces"].duplicate(true)
	scene.turn_back_selected()
	check(scene.entry()["pieces"] == before, "turn back with nothing selected changes nothing")

	# Tap turns clockwise, selects, and reveals Turn back.
	scene.tap_piece(0)
	check(int(scene.entry()["pieces"][0]["rot"]) == 1, "a tap turns the piece to rot 1")
	check(scene.turn_back_btn.visible, "Turn back is shown for a selected loose piece")
	check(scene.piece_row.visible, "piece row is shown for a selected loose piece")
	check(not scene.flip_btn.visible, "Flip is hidden for a non-parallelogram piece")

	# Turn back undoes the tap, then goes past zero to rot 7.
	scene.turn_back_selected()
	check(int(scene.entry()["pieces"][0]["rot"]) == 0, "turn back makes rot 0")
	scene.turn_back_selected()
	check(int(scene.entry()["pieces"][0]["rot"]) == 7, "turn back from rot 0 makes rot 7")
	check(scene.selected == 0, "turn back keeps the piece selected")

	# The parallelogram shows both Flip and Turn back.
	scene.tap_piece(6)
	check(scene.turn_back_btn.visible and scene.flip_btn.visible, "parallelogram shows Turn back and Flip")
	check(scene.piece_row.visible, "piece row is shown for the parallelogram")

	# Dropping a piece into its solution place places it, clears selection and hides Turn back.
	scene.qa_reset(0)
	scene.goto_figure(0)
	scene.set_reduced_motion(true)
	var fig: Dictionary = scene.current_figure()
	var sp: Dictionary = fig["pieces"][0]
	var turns := 0
	while int(scene.entry()["pieces"][0]["rot"]) != int(sp["rot"]) and turns < 8:
		scene.tap_piece(0)
		turns += 1
	var target: Vector2 = scene.board.to_px(Vector2(float(sp["x"]), float(sp["y"])))
	check(scene.drop_piece(0, target), "piece drops into its solution place")
	check(scene.selected == -1, "selection clears after a piece is placed")
	check(not scene.turn_back_btn.visible, "Turn back is hidden once the piece is placed")
	var rot_placed := int(scene.entry()["pieces"][0]["rot"])
	scene.turn_back_selected()
	check(int(scene.entry()["pieces"][0]["rot"]) == rot_placed, "turn back does not change a placed piece")

	scene.queue_free()
	await settle(2)
	clear_save()
	Display.clear_saved()
	print("turn back checks=%d failures=%d" % [checks, failures])
	print("TURN_BACK_FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
