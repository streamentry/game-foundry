extends SceneTree
## My pictures: which boards count as solved, the badge-file reader, and the read-only sheet
## in the real scene (pages, labels, closing) without changing any saved state.
const Gallery = preload("res://scripts/gallery.gd")
const Progress = preload("res://scripts/progress.gd")
const Milestones = preload("res://scripts/milestones.gd")
const MIN_FONT := 16
var checks: int = 0
var failures: int = 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	var watchdog := create_timer(18.0)
	watchdog.timeout.connect(func() -> void:
		push_error("gallery test watchdog: scene did not finish")
		quit(1))
	call_deferred("_run")


func _remove(path: String) -> void:
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _pure_checks() -> void:
	var five: Array = Gallery.solved_set(5, [], 130).keys()
	five.sort()
	expect(five == [0, 1, 2, 3], "unlocked 5 solves boards 1-4 only, got %s" % str(five))

	var badges: Array = Gallery.solved_set(1, ["7", "x", "-1", "999", "2026-12-04", "7"], 130).keys()
	expect(badges == [7], "only in-range whole-number badge keys count, got %s" % str(badges))

	expect(Gallery.solved_set(500, [], 130).size() == 129, "unlocked is clamped; 129 boards below the top")
	expect(Gallery.page_count(130) == 13, "130 boards make 13 chapter pages")
	expect(Gallery.page_count(10) == 1 and Gallery.page_count(11) == 2, "page count rounds up")

	_remove(Milestones.PATH)
	expect(Gallery.milestone_keys().is_empty(), "missing milestone file gives no keys")
	var file := FileAccess.open(Milestones.PATH, FileAccess.WRITE)
	file.store_string("{\"solved\":[\"3\",\"x\"]}")
	file.close()
	expect(Gallery.milestone_keys() == ["3", "x"], "milestone keys are read from the saved file")
	file = FileAccess.open(Milestones.PATH, FileAccess.WRITE)
	file.store_string("not json")
	file.close()
	expect(Gallery.milestone_keys().is_empty(), "a bad milestone file gives no keys")
	_remove(Milestones.PATH)

	var solved_thumb: Control = Gallery.build_thumb(0, true)
	expect(solved_thumb.accessibility_name.ends_with(", solved"), "solved thumb is named as solved")
	var open_thumb: Control = Gallery.build_thumb(22, false)
	expect(open_thumb.accessibility_name == "Board 23, not solved yet", "unsolved thumb is named by number")
	solved_thumb.free()
	open_thumb.free()


func _all_labels_large(sheet: Node) -> bool:
	for node in sheet.find_children("*", "Label", true, false):
		var px: int = (node as Label).get_theme_font_size("font_size")
		if px < MIN_FONT:
			push_error("FAIL: label \"%s\" is %d px" % [(node as Label).text, px])
			return false
	return true


func _run() -> void:
	_pure_checks()
	_remove(Progress.FILE_PATH)
	_remove(Milestones.PATH)
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "project scene loads")
	if packed == null:
		quit(1)
		return
	var app = packed.instantiate()
	root.add_child(app)
	await process_frame
	var state_before: String = JSON.stringify(app.state)
	var history_before: int = app.history.size()

	app._open_gallery()
	await process_frame
	expect(app.gallery_sheet != null, "My pictures opens a sheet")
	expect(app.gallery_grid.get_child_count() == 10, "first page shows 10 pictures")
	expect(app.gallery_count_label.text.begins_with("0 of 130"), "count starts at 0 of 130")
	expect(app.gallery_prev.disabled, "first page cannot go back")
	expect(not app.gallery_next.disabled, "first page can go forward")
	expect(_all_labels_large(app.gallery_sheet), "every sheet label is at least %d px" % MIN_FONT)

	app._gallery_page(1)
	await process_frame
	expect(app.gallery_grid.get_child_count() == 10, "page 2 shows 10 pictures")
	expect(app.gallery_chapter_label.text != "" and app.gallery_chapter_label.text.contains("Chapter 2 of 13"),
		"chapter line changes to chapter 2")

	app._gallery_page(12)
	await process_frame
	expect(app.gallery_grid.get_child_count() == 10, "last page shows boards 121-130")
	expect(app.gallery_next.disabled, "last page cannot go forward")
	expect(app.gallery_chapter_label.text.contains("Chapter 13 of 13"), "last chapter line is chapter 13 of 13")

	app._close_gallery()
	await process_frame
	expect(app.gallery_sheet == null, "closing frees the sheet")
	expect(app.gallery_button.has_focus(), "closing gives focus back to My pictures")
	expect(JSON.stringify(app.state) == state_before, "opening and closing leaves the saved state unchanged")
	expect(app.history.size() == history_before, "opening and closing leaves history unchanged")

	app.queue_free()
	await process_frame
	_remove(Progress.FILE_PATH)
	_remove(Milestones.PATH)
	print("Gallery: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
