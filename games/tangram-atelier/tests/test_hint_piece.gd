## Two-step hint: the first press outlines an empty place, the second marks the tray piece that fits it.
## The mark never moves, turns or places a piece.
extends SceneTree

const Display = preload("res://scripts/kit/display.gd")
const P = preload("res://scripts/palette.gd")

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


func hinted_views(scene) -> Array:
	var out: Array = []
	for k in range(7):
		if scene.board.piece_view(k).hinted:
			out.append(k)
	return out


func run() -> void:
	clear_save()
	Display.clear_saved()
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await settle(4)
	scene.set_reduced_motion(true)
	await settle(2)
	scene.goto_figure(2)

	# Step one: an outline of one empty place, no piece mark yet, and the figure is marked as helped.
	scene.show_hint()
	check(scene.hint_slot >= 0, "first hint outlines an empty place")
	check(scene.hint_piece == -1, "first hint does not mark a piece")
	check(bool(scene.entry()["help"]), "first hint marks the figure as made with help")
	check(hinted_views(scene).is_empty(), "no piece is marked after the first hint")
	var before: Array = scene.entry()["pieces"].duplicate(true)

	# Step two: the tray piece that fits the outlined place is marked, with the note.
	scene.show_hint()
	var hp: int = scene.hint_piece
	check(hp >= 0 and hp < 7, "second hint marks a tray piece")
	if hp >= 0:
		var slot_type: String = str(scene.current_figure()["pieces"][scene.hint_slot]["type"])
		check(P.TRAY[hp] == slot_type, "marked piece has the type of the outlined place")
		check(not scene.is_placed(scene.entry()["pieces"][hp]), "marked piece is unplaced")
		check(scene.note == P.NOTE_HINT_PIECE, "second hint shows the piece note")
		check(scene.board.piece_view(hp).hinted, "marked piece view is hinted")
	check(hinted_views(scene) == [hp], "only the marked piece view is hinted")
	check(scene.entry()["pieces"] == before, "second hint changes no piece state")

	# Tapping the marked piece clears the mark and the note.
	scene.tap_piece(hp)
	check(scene.hint_piece == -1, "tapping the marked piece clears the mark")
	check(scene.note != P.NOTE_HINT_PIECE, "tapping the marked piece clears the note")
	check(hinted_views(scene).is_empty(), "no view is hinted after tapping the marked piece")

	# Reset clears the mark. Reset only acts on a touched figure, so tap a piece first.
	scene.goto_figure(2)
	scene.tap_piece(0)
	scene.show_hint()
	scene.show_hint()
	check(scene.hint_piece >= 0, "a mark is shown before reset")
	scene.reset_pieces()
	check(scene.hint_piece == -1, "reset clears the piece mark")

	# Changing figure clears the mark.
	scene.goto_figure(2)
	scene.show_hint()
	scene.show_hint()
	check(scene.hint_piece >= 0, "a mark is shown before changing figure")
	scene.goto_figure(3)
	check(scene.hint_piece == -1, "changing figure clears the piece mark")

	# Dropping the marked piece into its outlined place, in its solution turn and flip, places it and clears the mark.
	scene.goto_figure(2)
	scene.show_hint()
	scene.show_hint()
	var drop_hp: int = scene.hint_piece
	var slot: int = scene.hint_slot
	check(drop_hp >= 0 and slot >= 0, "a mark and an outline are shown before the drop")
	if drop_hp >= 0 and slot >= 0:
		var sp: Dictionary = scene.current_figure()["pieces"][slot]
		var st: Dictionary = scene.entry()["pieces"][drop_hp]
		st["rot"] = int(sp["rot"])
		st["flip"] = bool(sp["flip"])
		var target: Vector2 = scene.board.to_px(Vector2(float(sp["x"]), float(sp["y"])))
		check(scene.drop_piece(drop_hp, target), "marked piece settles in its outlined place")
		check(scene.is_placed(scene.entry()["pieces"][drop_hp]), "marked piece is placed after the drop")
		check(scene.hint_piece == -1, "placing the marked piece clears the mark")
		check(hinted_views(scene).is_empty(), "no view is hinted after placing the marked piece")

	scene.queue_free()
	await settle(2)
	clear_save()
	Display.clear_saved()
	print("hint piece checks=%d failures=%d" % [checks, failures])
	print("HINT_PIECE_FAILURES: ", failures)
	quit(1 if failures > 0 else 0)
