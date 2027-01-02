extends SceneTree
## Every phone size, Larger text off and on: a newly laid corner has squares of at least 44 points,
## nothing runs off the screen, the keys are at least 44 by 44, and the clue and its line are whole.
## Prints checks=N failures=M; exits 1 on any failure.

const Display = preload("res://scripts/kit/display.gd")
const Words = preload("res://scripts/words.gd")
const SIZES := [Vector2i(375, 667), Vector2i(390, 844), Vector2i(414, 896), Vector2i(430, 932), Vector2i(360, 780)]
var checks := 0
var failures := 0


func expect(ok: bool, message: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + message)


func _initialize() -> void:
	create_timer(200.0).timeout.connect(func() -> void:
		push_error("fit test watchdog")
		quit(1))
	call_deferred("_run")


func _settle(frames: int = 4) -> void:
	for i in frames:
		await process_frame


func _clear() -> void:
	for f in ["user://notebook.json", "user://notebook.json.tmp"]:
		if FileAccess.file_exists(f):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(f))
	Display.clear_saved()


func _whole(app, label: String) -> void:
	var view: Rect2 = app.get_viewport_rect()
	for node in app.find_children("*", "Control", true, false):
		var c := node as Control
		if not c.is_visible_in_tree() or c.size.x <= 0 or c is ScrollContainer or app.sheet_root.is_ancestor_of(c):
			continue
		var r := c.get_global_rect()
		expect(r.end.x <= view.size.x + 1.0 and r.end.y <= view.size.y + 1.0 and r.position.x >= -1.0 and r.position.y >= -1.0,
			"%s: %s %s inside the screen (%s)" % [label, c.get_class(), c.name, str(r)])


func _run() -> void:
	for large in [false, true]:
		for size in SIZES:
			_clear()
			Display.set_large_text(large)
			root.size = size
			var app = load("res://scenes/main.tscn").instantiate()
			root.add_child(app)
			await _settle(6)
			var label := "%dx%d%s" % [size.x, size.y, " large" if large else ""]
			for round_ in 8:
				app.data["corner"] = round_ * 3
				app.next_corner()
				await _settle(3)
				var smallest := 999.0
				for cell in app.grid_view.buttons:
					var b: Button = app.grid_view.buttons[cell]
					smallest = minf(smallest, minf(b.size.x, b.size.y))
					expect(app.grid_view.get_global_rect().grow(1.0).encloses(b.get_global_rect()), "%s: square %s inside the grid area" % [label, str(cell)])
				expect(smallest >= 44.0, "%s corner %d: squares of at least 44 (%d, %s)" % [label, round_, smallest, str(app.corner.size)])
			for node in app.keys_box.get_children():
				var key := node as Control
				expect(key.size.x >= 43.5 and key.size.y >= 43.5, "%s: key %s is 44 by 44 (%s)" % [label, key.name, str(key.size)])
			# The longest clue and the longest note stay whole.
			var longest := ""
			for e in Words.all():
				if String(e["clue"]).length() > longest.length():
					longest = e["clue"]
			app.clue_label.text = longest
			app.fit_clue()
			app.message = ""
			for e in Words.all():
				var line := "%s: %s" % [e["word"], e["note"]]
				if e["note"] != "" and line.length() > app.message.length():
					app.message = line
			app.meta_label.text = app.message
			await _settle(3)
			expect(app.clue_label.get_line_count() <= 3, "%s: the longest clue fits (%d lines)" % [label, app.clue_label.get_line_count()])
			expect(app.meta_label.get_line_count() <= 2, "%s: the longest note fits (%d lines)" % [label, app.meta_label.get_line_count()])
			var clue_card := app.find_child("ClueCard", true, false) as Control
			expect(clue_card != null and app.get_viewport_rect().encloses(clue_card.get_global_rect()),
				"%s: the clue card is inside the screen" % label)
			expect(app.grid_view.cell_size >= 44.0, "%s: the squares are at least 44 (%s)" % [label, str(app.grid_view.cell_size)])
			_whole(app, label)
			app.queue_free()
			await _settle(3)
	_clear()
	print("checks=%d failures=%d" % [checks, failures])
	quit(1 if failures else 0)
