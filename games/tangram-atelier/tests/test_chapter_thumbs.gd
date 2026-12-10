## Chapter thumbs: each non-Studies chapter button shows its silhouette, inked once made.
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

	var sheets = scene.sheets
	sheets.open_chapters()
	await settle(2)

	var thumbs: Dictionary = sheets.chapter_thumbs
	var expected := 0
	var studies_ok := true
	var all_unmade := true
	var ignore_ok := true
	var height_ok := true
	for i in range(scene.figures.size()):
		var is_study: bool = scene.figures[i]["chapter"] == "Studies"
		if is_study:
			if thumbs.has(i):
				studies_ok = false
			continue
		expected += 1
		if not thumbs.has(i):
			studies_ok = false
			continue
		var thumb: Control = thumbs[i]
		if thumb.made:
			all_unmade = false
		if thumb.mouse_filter != Control.MOUSE_FILTER_IGNORE:
			ignore_ok = false
		var b: Button = sheets.chapter_buttons[i]
		if b.custom_minimum_size.y < 52.0:
			height_ok = false
	check(thumbs.size() == expected, "one thumb per non-Studies figure, got %d of %d" % [thumbs.size(), expected])
	check(studies_ok, "every non-Studies figure has a thumb and Studies figures have none")
	check(all_unmade, "all thumbs are unmade on a fresh save")
	check(ignore_ok, "thumbs ignore the mouse so taps reach the button")
	check(height_ok, "chapter buttons keep a minimum height of 52")

	# Make figure 0 through the game's own drop path, then reopen the chapters.
	scene.goto_figure(0)
	scene.qa_play_moves(7)
	await settle(2)
	sheets.open_chapters()
	await settle(2)
	check(thumbs.has(0) and thumbs[0].made, "the thumb for a made figure is inked")
	var others_unmade := true
	for i in thumbs:
		if i != 0 and thumbs[i].made:
			others_unmade = false
	check(others_unmade, "only the made figure's thumb is inked")
	check(str(sheets.chapter_buttons[0].text).contains("made"), "the made figure's button still says made")

	scene.queue_free()
	await settle(2)
	clear_save()
	Display.clear_saved()
	print("thumb checks=%d failures=%d" % [checks, failures])
	print("THUMB_FAILURES: ", failures)
	quit(0 if failures == 0 else 1)
