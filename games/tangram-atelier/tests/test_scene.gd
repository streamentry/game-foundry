## Scene tests: one real move, save round-trip, resume, the single motion switch, corrupt saves, QA modes.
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


func placed_count(scene) -> int:
	var n := 0
	for st in scene.entry()["pieces"]:
		if int(st["slot"]) >= 0:
			n += 1
	return n


func run() -> void:
	# CI isolates the home directory; this test still starts from no save and leaves none behind.
	clear_save()
	Display.clear_saved()
	var scene = load(MAIN).instantiate()
	root.add_child(scene)
	await settle(4)
	check(scene.page != null and scene.board != null, "scene builds its page and board")
	check(scene.figures.size() >= 36, "at least 36 figures")
	check(scene.index == 0 and placed_count(scene) == 0, "opens on figure 1 with nothing placed")

	# One real move through the game's own methods: turn the large triangle to its solution turn, then drop it.
	var fig: Dictionary = scene.current_figure()
	var sp: Dictionary = fig["pieces"][0]
	var turns := 0
	while int(scene.entry()["pieces"][0]["rot"]) != int(sp["rot"]) and turns < 8:
		scene.tap_piece(0)
		turns += 1
	check(int(scene.entry()["pieces"][0]["rot"]) == int(sp["rot"]), "tapping turns a piece to its solution turn")
	var target: Vector2 = scene.board.to_px(Vector2(float(sp["x"]), float(sp["y"])))
	check(scene.drop_piece(0, target), "a piece dropped on its place snaps into the slot")
	check(int(scene.entry()["pieces"][0]["slot"]) >= 0, "the snapped slot is recorded")
	check(scene.coach_step == 3, "the coach finishes after the first snap")

	# Save and read back.
	scene.persist()
	var saved: Dictionary = scene.read_data()
	var prog: Variant = saved.get("progress")
	check(prog is Dictionary and prog.has(str(fig["id"])), "progress is saved under the figure id")
	check(int(saved.get("current", -1)) == 0, "current figure is saved")

	# A fresh scene resumes the same placement.
	scene.queue_free()
	await settle(2)
	var again = load(MAIN).instantiate()
	root.add_child(again)
	await settle(4)
	check(placed_count(again) == 1, "a fresh scene resumes the saved placement")

	# The Menu carries exactly one motion switch.
	check(again.find_children("ReduceMotionToggle", "CheckButton", true, false).size() == 1,
		"exactly one ReduceMotionToggle")

	# A solved figure ends in the finished state.
	again.qa_mode("win")
	await settle(2)
	check(again.is_done(), "qa win finishes the first figure")
	check(again.win_card.visible and not again.coach_card.visible, "finished figure shows the summary card")

	# Mid mode: figure 14 with four pieces snapped.
	again.qa_mode("mid")
	await settle(2)
	check(again.index == 13, "mid mode opens figure 14")
	check(placed_count(again) == 4, "mid mode has four pieces snapped, got %d" % placed_count(again))

	# Every other QA mode runs without error.
	for mode in ["menu", "chapter", "gallery"]:
		again.qa_mode(mode)
		await settle(2)
	again.sheets.close()

	# A corrupt save loads as a fresh game rather than crashing.
	var f := FileAccess.open(SAVE, FileAccess.WRITE)
	f.store_string("{ not json")
	f.close()
	again.queue_free()
	await settle(2)
	var fresh = load(MAIN).instantiate()
	root.add_child(fresh)
	await settle(4)
	check(fresh.index == 0 and placed_count(fresh) == 0 and not fresh.is_done(), "a corrupt save loads as a fresh game")

	fresh.queue_free()
	await settle(2)
	clear_save()
	Display.clear_saved()
	print("scene checks=%d failures=%d" % [checks, failures])
	print("SCENE_FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
