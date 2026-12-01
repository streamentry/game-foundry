extends SceneTree
## Loads the real main scene at a phone size. Checks the controls, text scale, touch input
## (a tap places one tile, drags never scroll the page), the two-tap Sweep, reduced motion,
## hints, the garden list, and the pass and fail flows.

const Rules = preload("res://scripts/dust_rules.gd")
const GardenRun = preload("res://scripts/garden_run.gd")
const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")
const Seam = preload("res://scripts/seam.gd")
var checks: int = 0
var failures: int = 0
var vp: SubViewport
var app: Node


func expect(ok: bool, what: String) -> void:
	checks += 1
	if not ok:
		failures += 1
		push_error("FAIL: " + what)


func _initialize() -> void:
	call_deferred("_run")


func _cleanup() -> void:
	for path in [Progress.FILE_PATH, Progress.FILE_PATH + ".tmp", Progress.LEGACY_PATH]:
		if FileAccess.file_exists(path):
			DirAccess.remove_absolute(ProjectSettings.globalize_path(path))


func _frames(count: int) -> void:
	for _i in range(count):
		await process_frame


func _all(node: Node, kind: String, out: Array) -> void:
	if node.get_class() == kind or (kind == "Button" and node is Button):
		out.append(node)
	for child in node.get_children():
		_all(child, kind, out)


func _button_named(text: String) -> Button:
	var buttons: Array = []
	_all(app, "Button", buttons)
	for button in buttons:
		if String((button as Button).text) == text:
			return button
	return null


func _first_open(state: Dictionary, except: int = -1) -> int:
	for index in range(state["cells"].size()):
		var cell: Dictionary = state["cells"][index]
		if int(cell["kind"]) == Rules.EMPTY and not bool(cell["dust"]) and index != except:
			return index
	return -1


func _cell_point(board: Control, index: int) -> Vector2:
	var width: int = int(app.progress["run"]["board"]["w"])
	var col: int = index % width
	var row: int = floori(float(index) / float(width))
	var cell: float = board.cell_size()
	return board.get_global_position() + board.origin() + (Vector2(col, row) + Vector2(0.5, 0.5)) * cell


func _touch(point: Vector2, pressed: bool) -> void:
	var event := InputEventScreenTouch.new()
	event.index = 0
	event.pressed = pressed
	event.position = point
	vp.push_input(event)


func _drag(point: Vector2, by: Vector2) -> void:
	var event := InputEventScreenDrag.new()
	event.index = 0
	event.position = point + by
	event.relative = by
	vp.push_input(event)


func _emulated_press(point: Vector2) -> void:
	var event := InputEventMouseButton.new()
	event.button_index = MOUSE_BUTTON_LEFT
	event.pressed = true
	event.position = point
	event.device = InputEvent.DEVICE_ID_EMULATION
	vp.push_input(event)


## Places the same five tiles on a fresh garden and returns the resulting board as JSON.
func _seeded_outcome(owner: Node) -> String:
	owner.open_garden(0)
	var kinds: Array = owner.progress["run"]["board"]["kinds"]
	for step in range(5):
		owner.select_kind(int(kinds[step % kinds.size()]))
		owner.place_at(_first_open(owner.progress["run"]["board"]))
	return JSON.stringify(owner.progress["run"]["board"])


func _run() -> void:
	_cleanup()
	var packed: PackedScene = load("res://scenes/main.tscn")
	expect(packed != null, "the main scene loads")
	if packed == null:
		quit(1)
		return
	vp = SubViewport.new()
	vp.size = Vector2i(414, 896)
	vp.gui_embed_subwindows = true
	root.add_child(vp)
	app = packed.instantiate()
	vp.add_child(app)
	await _frames(3)

	# The first-run overlay opens on a new player's first launch; the Menu can open it at any time
	expect(app.help_overlay.visible and not app.play_page.kind_buttons[0].visible, "the first-run overlay shows and hides the controls behind it")
	app.dismiss_help()
	expect(not app.help_overlay.visible and app.play_page.kind_buttons[0].visible, "closing the overlay shows the controls again")
	expect(bool(app.progress["settings"]["help_seen"]), "closing the overlay records that it was seen")
	var chips: Node = app.play_page.chips
	expect(chips.is_in_group("primary") and chips.labels.size() == 6, "six status chips are in the primary group")
	expect(String(chips.labels[0].text).begins_with("Garden 1/") and String(chips.labels[4].text).begins_with("Left "), "status chips show the garden and placements left")

	var undo_button: Button = _button_named(Copy.UNDO_LABEL)
	expect(undo_button != null and undo_button.disabled, "the undo button exists and is disabled before any placement")

	# Controls and layout
	var board: Control = app.play_page.board
	expect(board.is_in_group("board") and String(board.accessibility_name) != "", "the garden board is in the board group and named")
	expect(app.play_page.kind_buttons.size() == 3, "three tile buttons exist")
	var buttons: Array = []
	_all(app, "Button", buttons)
	var tall: bool = true
	var labelled: bool = true
	for button in buttons:
		if (button as Button).is_visible_in_tree() and (button as Button).custom_minimum_size.y < 48.0:
			tall = false
		if String((button as Button).text).strip_edges() == "" and String((button as Button).accessibility_name).strip_edges() == "":
			labelled = false
	expect(tall, "every button is at least 48 px tall")
	expect(labelled, "every button has text or an accessible name")
	var scrolls: Array = []
	_all(app, "ScrollContainer", scrolls)
	var horizontal_off: bool = true
	for scroll in scrolls:
		horizontal_off = horizontal_off and (scroll as ScrollContainer).horizontal_scroll_mode == ScrollContainer.SCROLL_MODE_DISABLED
	expect(scrolls.size() >= 1 and horizontal_off, "every page scrolls vertically only")
	expect(app.play_page.board.get_global_rect().intersects(app.page_scroll.get_global_rect()), "the garden board is on screen at the start")

	# Text scale rescales every font through the theme
	app.apply_text_scale(1.5)
	await _frames(2)
	expect(app.theme.get_font_size("font_size", "Label") == 33, "150% text makes body labels 33 px")
	expect(app.theme.get_font_size("font_size", "TitleLabel") == 39, "150% text makes the title 39 px")
	app.apply_text_scale(1.0)
	await _frames(2)
	expect(app.theme.get_font_size("font_size", "Label") == 22 and app.theme.get_font_size("font_size", "TitleLabel") == 26, "100% text keeps body 22 px and title 26 px")

	# Touch: one tap places one tile; emulated mouse events do not add a second; drags do not scroll the page
	var first: int = _first_open(app.progress["run"]["board"])
	var before: int = int(app.progress["run"]["placed"])
	_touch(_cell_point(board, first), true)
	_touch(_cell_point(board, first), false)
	await _frames(1)
	expect(int(app.progress["run"]["placed"]) == before + 1, "a tap on an open square places one tile")
	var second: int = _first_open(app.progress["run"]["board"], first)
	_emulated_press(_cell_point(board, second))
	await _frames(1)
	expect(int(app.progress["run"]["placed"]) == before + 1, "an emulated mouse press from touch is not counted again")
	expect(String(app.play_page.chips.labels[4].text) == "Left %d" % (int(app.progress["run"]["budget"]) - int(app.progress["run"]["placed"])), "the placements-left chip follows the placement")
	expect(String(app.play_page.chips.labels[3].text).begins_with("Banked "), "the banked chip shows points against the target")
	# At 150% text the page is taller than the phone, so a drag could scroll it
	app.apply_text_scale(1.5)
	await _frames(3)
	var scroll_before: int = app.page_scroll.scroll_vertical
	var scrollable: bool = app.page_scroll.get_v_scroll_bar().max_value > app.page_scroll.size.y
	expect(scrollable, "the page is taller than the phone at 150% text, so scrolling is possible")
	expect(board.get_global_rect().intersects(app.page_scroll.get_global_rect()), "the board is on screen at 150% text")
	var start: Vector2 = _cell_point(board, second)
	_touch(start, true)
	for step in range(4):
		_drag(start, Vector2(0.0, -60.0 * float(step + 1)))
	_touch(start + Vector2(0.0, -240.0), false)
	await _frames(2)
	expect(app.page_scroll.scroll_vertical == scroll_before, "a drag that starts on the board does not scroll the page")
	expect(int(app.progress["run"]["placed"]) == before + 2, "the touch that started on the board still reached the game")

	# Undo: enabled after a real board tap, and takes that placement back
	expect(undo_button != null and undo_button.get_combined_minimum_size().y >= 56.0, "the undo button is at least 56 px tall")
	expect(undo_button != null and not undo_button.disabled, "undo is enabled after placements")
	var fresh_cell: int = _first_open(app.progress["run"]["board"])
	var board_before_tap: String = JSON.stringify(app.progress["run"]["board"])
	var tiles_before_tap: int = Rules.tile_count(app.progress["run"]["board"])
	_touch(_cell_point(board, fresh_cell), true)
	_touch(_cell_point(board, fresh_cell), false)
	await _frames(1)
	expect(Rules.tile_count(app.progress["run"]["board"]) == tiles_before_tap + 1, "a board tap places one more tile before undo")
	expect(not undo_button.disabled, "undo stays enabled after the board tap")
	undo_button.pressed.emit()
	await _frames(1)
	expect(Rules.tile_count(app.progress["run"]["board"]) == tiles_before_tap, "undo restores the tile count")
	expect(JSON.stringify(app.progress["run"]["board"]) == board_before_tap, "undo restores the garden exactly as it was")
	expect(undo_button.disabled and not app.progress["run"].has("last"), "undo is disabled again after one step")

	# Sweep needs a second tap
	var sweeps: int = int(app.progress["sweeps"])
	app.sweep_pressed()
	expect(app.sweep_armed and int(app.progress["sweeps"]) == sweeps, "the first Sweep tap only asks for confirmation")
	app.sweep_pressed()
	expect(int(app.progress["sweeps"]) == sweeps + 1 and not app.sweep_armed, "the second Sweep tap clears the garden")
	expect(Rules.tile_count(app.progress["run"]["board"]) == 2, "the swept garden starts with two tiles")

	# Reduced motion: fades jump straight to their targets
	app.toggle_motion()
	expect(bool(app.progress["settings"]["reduce_motion"]), "reduce motion turns on")
	app.place_at(_first_open(app.progress["run"]["board"]))
	await _frames(2)
	var prime: int = Rules.prime_age(app.progress["run"]["board"])
	var settled: bool = true
	var cells: Array = app.progress["run"]["board"]["cells"]
	for index in range(cells.size()):
		settled = settled and absf(float(app.play_page.fades[index]) - Rules.fade_target(cells[index], prime)) < 0.01
	expect(settled, "with reduce motion on, fading shows at once")
	app.toggle_motion()

	# Strong contrast: the Menu button flips the setting, the board follows it, and it is switched back off
	app.show_page("menu")
	app.menu_page.refresh()
	var contrast_button: Button = null
	var menu_buttons: Array = []
	_all(app.menu_page, "Button", menu_buttons)
	for candidate in menu_buttons:
		if String((candidate as Button).text).begins_with("Strong contrast"):
			contrast_button = candidate
	expect(contrast_button != null and contrast_button.text.ends_with("Off"), "the Menu has a Strong contrast button, off at the start")
	if contrast_button != null:
		contrast_button.pressed.emit()
		await _frames(2)
		expect(bool(app.progress["settings"]["strong_contrast"]), "pressing Strong contrast turns the setting on")
		app.play_page.refresh()
		expect(app.play_page.board.strong, "the board draws in strong contrast after the setting changes")
		expect(contrast_button.text.ends_with("On"), "the Strong contrast button reads On")
		contrast_button.pressed.emit()
		await _frames(2)
		expect(not bool(app.progress["settings"]["strong_contrast"]), "pressing Strong contrast again turns it off")
		app.play_page.refresh()
		expect(not app.play_page.board.strong and contrast_button.text.ends_with("Off"), "the board and button return to off")
	app.show_page("play")

	# Reduce motion: the board's flag follows the setting, and a seeded outcome does not depend on it
	app.toggle_motion()
	app.play_page.refresh()
	expect(app.play_page.board.reduce_motion == bool(app.progress["settings"]["reduce_motion"]) and app.play_page.board.reduce_motion, "the board's motion flag follows reduce motion (on)")
	var seeded_on: String = _seeded_outcome(app)
	app.toggle_motion()
	app.play_page.refresh()
	expect(not app.play_page.board.reduce_motion, "the board's motion flag follows reduce motion (off)")
	var seeded_off: String = _seeded_outcome(app)
	expect(seeded_on == seeded_off and seeded_on != "", "a seeded placement sequence gives the same garden with reduce motion on and off")

	# Play-state capture: overlay dismissed, garden 1 open, five tiles of mixed age on the board
	app.capture_play_state()
	await _frames(3)
	expect(not app.help_overlay.visible and int(app.progress["run"]["garden"]) == 0, "capture_play_state closes the overlay and opens garden 1")
	expect(Rules.tile_count(app.progress["run"]["board"]) == 7 and int(app.progress["run"]["placed"]) == 5, "capture_play_state places five tiles through the rules")

	# Pace and palette
	var pace: int = int(app.progress["settings"]["pace"])
	app.cycle_pace()
	expect(int(app.progress["settings"]["pace"]) != pace, "pace switches between Slow and Normal")
	app.cycle_pace()
	app.cycle_palette()
	expect(int(app.progress["palette"]) == 0, "with one palette unlocked, cycling keeps the first")

	# Hints: none for one failure, a question after two, plainer after three
	var hint: Label = app.play_page.hint_label
	app.progress["failed_garden"] = int(app.progress["run"]["garden"])
	app.progress["failures"] = 1
	app._refresh()
	expect(not hint.visible, "no hint after one failure")
	app.progress["failures"] = 2
	app._refresh()
	expect(hint.visible and hint.text.find(Copy.HINT_QUESTION) != -1, "the question hint appears after two failures")
	app.progress["failures"] = 3
	app._refresh()
	expect(hint.visible and hint.text.find(Copy.HINT_PLAIN) != -1, "a plainer hint appears after three failures")
	app.progress["failed_garden"] = -1
	app.progress["failures"] = 0
	app._refresh()

	# Garden list: only the first garden is open at the start
	expect(not app.gardens_page.buttons[0].disabled and app.gardens_page.buttons[1].disabled, "only the first garden is open at the start")
	expect(app.gardens_page.buttons[59].disabled, "the last garden is locked at the start")
	app.open_garden(5)
	expect(int(app.progress["run"]["garden"]) == 0 and String(app.message).find("locked") != -1, "a locked garden cannot be opened")

	# Pass flow: reaching the target by sweeping opens the next garden
	app.open_garden(0)
	app.progress["run"]["target"] = 1
	app.place_at(_first_open(app.progress["run"]["board"]))
	app.place_at(_first_open(app.progress["run"]["board"]))
	app.sweep_pressed()
	app.sweep_pressed()
	expect(int(app.progress["passed"]) == 1 and int(app.progress["run"]["garden"]) == 1, "passing garden 1 opens garden 2")
	expect(app.gardens_page.buttons[1].disabled == false, "the next garden is listed as open")
	expect(String(app.message).begins_with("Garden 1, Gate Stones, passed") and String(app.message).find("Garden 2, Bare Corner, is open.") != -1, "the pass message names garden 1 and the next garden")

	# Gold seam card: a pass covers the board; a tap on it closes the card and places nothing, the next tap places
	await _frames(2)
	var card_board: Control = app.play_page.board
	expect(card_board.card_visible, "a pass shows the gold seam card over the board")
	expect(Seam.reveal(card_board.card_elapsed, true) == 1.0, "with reduce motion on the seam is drawn in full at once")
	var card_cell: int = _first_open(app.progress["run"]["board"])
	var tiles_on_card: int = Rules.tile_count(app.progress["run"]["board"])
	_touch(_cell_point(card_board, card_cell), true)
	_touch(_cell_point(card_board, card_cell), false)
	await _frames(1)
	expect(not card_board.card_visible, "a tap on the board closes the seam card")
	expect(Rules.tile_count(app.progress["run"]["board"]) == tiles_on_card, "the tap that closes the seam card places no tile")
	_touch(_cell_point(card_board, card_cell), true)
	_touch(_cell_point(card_board, card_cell), false)
	await _frames(1)
	expect(Rules.tile_count(app.progress["run"]["board"]) == tiles_on_card + 1, "the next tap places a tile")

	# Fail flow: using every placement without the target counts a failure
	app.progress["run"]["budget"] = 1
	app.place_at(_first_open(app.progress["run"]["board"]))
	expect(String(app.progress["run"]["status"]) == GardenRun.FAILED, "using the last placement without the target fails the garden")
	expect(int(app.progress["failures"]) == 1 and int(app.progress["failed_garden"]) == 1, "the failure is counted on that garden")
	app.restart_pressed()
	expect(app.restart_armed and String(app.progress["run"]["status"]) == GardenRun.FAILED, "the first restart tap only asks for confirmation")
	app.restart_pressed()
	expect(String(app.progress["run"]["status"]) == GardenRun.PLAYING and int(app.progress["failures"]) == 1, "a confirmed restart starts the garden again and keeps the failure count")
	expect(FileAccess.file_exists(Progress.FILE_PATH), "progress is saved to the device")

	# Garden names and stage groups on the Gardens page
	app.show_page("gardens")
	await _frames(2)
	var gardens_labels: Array = []
	_all(app, "Label", gardens_labels)
	var has_courtyard: bool = false
	var has_old_cloister: bool = false
	for label in gardens_labels:
		var label_text: String = String((label as Label).text)
		has_courtyard = has_courtyard or label_text.begins_with("Courtyard")
		has_old_cloister = has_old_cloister or label_text.begins_with("Old Cloister")
	expect(has_courtyard, "the Gardens page has a Courtyard group heading")
	expect(has_old_cloister, "the Gardens page has an Old Cloister group heading")
	expect(app.gardens_page.buttons[0].text.begins_with("1 · Gate Stones"), "the first garden button is named Gate Stones")

	app.show_page("menu")
	expect(app.menu_page.visible and not app.play_page.visible, "showing the menu hides the garden page")
	app.show_page("play")

	vp.queue_free()
	await _frames(1)
	_cleanup()
	print("Dust & Gold scene: %d checks, %d failures" % [checks, failures])
	quit(0 if failures == 0 else 1)
