extends SceneTree
## Scene gate: the real main scene builds, one move goes through main's own methods,
## the save round-trips and resumes, the menu carries one Reduce motion switch, and
## every QA mode runs to its intended state.
const R = preload("res://scripts/rules.gd")
const SCENE := "res://scenes/main.tscn"
var checks := 0
var failures := 0


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _settle(frames: int = 3) -> void:
	for i in frames:
		await process_frame


func _spawn() -> Node:
	var scene: Node = load(SCENE).instantiate()
	root.add_child(scene)
	return scene


func _run() -> void:
	var scene := _spawn()
	await _settle(4)
	expect(scene.page != null and scene.page.get_child_count() > 2, "scene builds the page")
	expect(scene.is_daily_page() and scene.puzzle_difficulty() == 0, "first launch opens today's Gentle page")
	expect(scene.coach_step == 0, "coach starts at step 0")
	expect(scene.grid.cell_control(0, 0) is Button, "number squares are buttons")

	# One real move through main's own methods.
	var cell: Vector2i = scene._blank_cell(0)
	scene.tap_cell(cell.x, cell.y)
	expect(scene.selected == 0 and scene.coach_step == 1, "tapping an empty square selects it and advances the coach")
	var tile: int = scene._tile_for_value(scene._solution_at(cell))
	scene.tap_tile(tile)
	expect(scene.assign[0] == tile, "tapping a tray tile writes it in")
	expect(scene.selected != 0 and (scene.selected == -1 or scene.assign[scene.selected] == -1),
		"after writing, the next empty square is selected")
	expect(scene.coach_step == 2, "placing a number advances the coach")
	expect(scene.grid.cell_control(cell.x, cell.y).accessibility_name.contains("you wrote"), "written square is named")

	# Save and read back.
	var saved: Dictionary = scene.read_data()
	expect(saved.get("current", {}).get("kind", "") == "daily", "save records today's page")
	expect(saved.get("boards", {}).has(scene.current["key"]), "save keeps the board")
	expect(int(saved.get("coach", -1)) == 2, "save keeps the coach step")

	# A fresh scene resumes the same board.
	scene.queue_free()
	await _settle(2)
	var again := _spawn()
	await _settle(4)
	expect(again.assign[0] == tile, "a fresh scene resumes the written number")
	expect(again.coach_step == 2, "a fresh scene resumes the coach")
	again.sheets.open_menu(false)
	await _settle(2)
	expect(again.find_children("ReduceMotionToggle", "CheckButton", true, false).size() == 1,
		"the Menu holds exactly one Reduce motion switch")
	again.sheets.close_all()

	# Take the number back, hint, then undo the hint.
	again.tap_cell(cell.x, cell.y)
	expect(again.assign[0] == -1, "tapping a written number takes it back")
	expect(again.coach_step == 3, "taking a number back completes the coach")
	again.hint_page()
	# The reasoned hint may choose any empty square, so check the square it wrote.
	var hinted_at := -1
	for b in again.hinted.size():
		if again.hinted[b]:
			hinted_at = b
	expect(hinted_at >= 0 and again.assign[hinted_at] >= 0 and again.helped, "hint writes a number and records help")
	expect(hinted_at >= 0 and again.assign[hinted_at] >= 0
		and int(again.puzzle["tray"][again.assign[hinted_at]]) == again._solution_at(again._blank_cell(hinted_at)),
		"hint writes the solution value")
	expect(again.note.contains("Row") or again.note.contains("Column") or again.note.contains("back in the tray"),
		"hint names its reason in the status line")
	again.undo()
	expect(again.assign[0] == -1 and again.helped, "undo removes the hint and keeps the help record")
	again.queue_free()
	await _settle(2)

	# Every QA mode runs to its intended state.
	var mid := _spawn()
	await _settle(3)
	mid.qa_mode("mid")
	await _settle(3)
	expect(mid.puzzle_difficulty() == 1 and mid._filled() == 3, "mid: a Standard page with three numbers")
	mid.queue_free()
	await _settle(2)

	var wrong := _spawn()
	await _settle(3)
	wrong.qa_mode("wrong")
	await _settle(3)
	var wrong_lines: Array = R.check(wrong.puzzle, wrong._placed())["wrong_equations"]
	expect(wrong._filled() == wrong.assign.size() and wrong_lines.size() >= 1 and not wrong.done,
		"wrong: a full page with lines that do not balance")
	expect(wrong.show_marks, "wrong: the mark is shown")
	wrong.queue_free()
	await _settle(2)

	var win := _spawn()
	await _settle(3)
	win.qa_mode("win")
	await _settle(4)
	expect(win.done and win.ledger[1] == 1, "win: the page is balanced and counted in the ledger")
	expect(win.sheet_layer.get_child_count() > 0, "win: the summary card is open")
	win.sheets.close_all()
	win.queue_free()
	await _settle(2)

	var tough := _spawn()
	await _settle(3)
	tough.qa_mode("tough")
	await _settle(3)
	expect(tough.puzzle_difficulty() == 2 and int(tough.puzzle["n"]) == 7, "tough: a 7 by 7 page")
	expect(tough.tiles.size() == tough.puzzle["tray"].size(), "tough: one tray tile per number")
	tough.queue_free()
	await _settle(2)

	var menu := _spawn()
	await _settle(3)
	menu.qa_mode("menu")
	await _settle(3)
	expect(menu.sheet_layer.get_child_count() > 0, "menu: the Menu sheet is open")
	menu.sheets.close_all()
	menu.queue_free()
	await _settle(2)

	var pages := _spawn()
	await _settle(3)
	pages.qa_mode("pages")
	await _settle(3)
	expect(pages.sheet_layer.get_child_count() > 0, "pages: the page chooser is open")
	pages.sheets.close_all()
	pages.queue_free()
	await _settle(2)

	# A first run: no save file at all.
	if FileAccess.file_exists("user://playtest_v1.json"):
		DirAccess.remove_absolute(ProjectSettings.globalize_path("user://playtest_v1.json"))
	var launch := _spawn()
	await _settle(3)
	expect(launch.puzzle.size() > 0 and launch.coach_step == 0, "launch: a fresh first run")
	launch.queue_free()
	await _settle(2)

	print("scene checks=%d failures=%d" % [checks, failures])
	quit(1 if failures > 0 else 0)
