extends Control
## The Gateless Gate: builds the screen in code and drives the pure rules.
## Portrait stacks the board over its controls; landscape puts the board on the
## left and the controls on the right. Everything sits in one vertical scroll that
## only ever scrolls at large text sizes.

const Rules = preload("res://scripts/rules.gd")
const RoomData = preload("res://scripts/room_data.gd")
const Progress = preload("res://scripts/progress.gd")
const RunLog = preload("res://scripts/run_log.gd")
const BoardView = preload("res://scripts/board_view.gd")
const RingView = preload("res://scripts/ring_view.gd")
const Palette = preload("res://scripts/palette.gd")
const Copy = preload("res://scripts/copy.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const SAVE_INTERVAL: float = 2.0
const PORTRAIT_RESERVE: float = 392.0
const ARROW_CELL: Vector2 = Vector2(64.0, 56.0)
const PLAY_MIN_HEIGHT: float = 56.0
const PORTRAIT_STATUS_LINES: float = 3.0
const LANDSCAPE_STATUS_LINES: float = 2.0
const STATUS_LINE_HEIGHT: float = 26.0
const RING_SIZE: float = 44.0
const CARD_SHARE: float = 0.9
const CARD_MAX_WIDTH: float = 560.0
const CARD_SEP: int = 12
const CARD_BORDER: float = 2.0
const TEXT_SLACK: float = 10.0
const SCROLLBAR_ALLOWANCE: float = 16.0
const LANDSCAPE_SHARE: float = 0.40
const VERB_MIN_WIDTH: float = 84.0
const BUTTON_MIN: Vector2 = Vector2(0.0, 48.0)

var state: Dictionary = {}
var progress: Dictionary = {}
var run_log: Array = []
var pending_ticks: float = 0.0
var save_timer: float = 0.0
var message: String = ""
var buttons: Dictionary = {}
var scale_now: float = 1.0
var landscape_now: bool = false
var layout_ready: bool = false
var theme_ref: Theme

var margin: MarginContainer
var root_scroll: ScrollContainer
var content: BoxContainer
var left_col: VBoxContainer
var right_col: VBoxContainer
var header: HBoxContainer
var header_room: Label
var menu_button: Button
var board: BoardView
var ring: RingView
var status_label: Label
var controls_row: HBoxContainer
var dpad: GridContainer
var lid_button: Button
var status_row: HBoxContainer
var menu_restart: Button
var restart_armed: bool = false
var arrow_cache: Dictionary = {}
var verbs: VBoxContainer
var secondary: VBoxContainer
var room_label: Label
var riddle_label: Label
var hint_label: Label
var intro: Control
var intro_text: Label
var intro_card: PanelContainer
var intro_scroll: ScrollContainer
var intro_title: Label
var menu: Control
var menu_rooms: GridContainer
var menu_rooms_heading: Label
var menu_pace: Button
var menu_text: Button
var menu_motion: Button


func _ready() -> void:
	progress = Progress.load_saved()
	run_log = (progress["run"]["log"] as Array).duplicate(true)
	state = _resume_state()
	theme_ref = Palette.build_theme(Progress.text_scale(progress))
	theme = theme_ref
	_build()
	scale_now = Progress.text_scale(progress)
	board.set_motion(not bool(progress["settings"]["reduce_motion"]))
	SafeArea.attach(margin)
	get_viewport().size_changed.connect(_relayout)
	_relayout()
	_refresh()
	intro.visible = not bool(progress["intro_seen"])
	_apply_overlay_state()
	set_process(true)


func _notification(what: int) -> void:
	if what == NOTIFICATION_WM_CLOSE_REQUEST or what == NOTIFICATION_APPLICATION_FOCUS_OUT \
			or what == NOTIFICATION_PAUSED:
		_flush_ticks()
		_persist()


func _process(delta: float) -> void:
	save_timer += delta
	if not _overlay_open() and not Rules.is_solved(state):
		state = Rules.step(state, delta)
		pending_ticks += delta
		if pending_ticks >= RunLog.TICK_CHUNK:
			_flush_ticks()
		_refresh_clock()
	if save_timer >= SAVE_INTERVAL:
		_flush_ticks()
		_persist()


## Text size as a scale factor: 1.0, 1.25 or 1.5. Every label and button follows the
## theme, so one call rescales the whole screen.
func apply_text_scale(value: float) -> void:
	scale_now = clampf(value, 1.0, 1.5)
	if theme_ref != null:
		Palette.restyle_font(theme_ref, scale_now)
	_relayout()


func capture_play_state() -> void:
	## For screenshots: dismiss overlays, open room 1, and make two presses so the
	## board shows real game objects (the gate is open after the walk away).
	intro.visible = false
	menu.visible = false
	_apply_overlay_state()
	progress["intro_seen"] = true
	_go_room(0)
	_do("down")
	_do("up")


## Every run log starts with its pace, so replay can start from a standard room.
func _resume_state() -> Dictionary:
	var run: Dictionary = progress["run"]
	if int(run["room"]) == int(progress["room"]) and not run_log.is_empty():
		var replayed: Dictionary = RunLog.replay(int(progress["room"]), false, run_log)
		if bool(replayed["ok"]):
			return replayed["state"]
	run_log = [["pace", _gentle()]]
	return Rules.new_room(int(progress["room"]), _gentle())


func _gentle() -> bool:
	return bool(progress["settings"]["gentle"])


func _build() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Palette.PAPER
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	margin = MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	add_child(margin)
	root_scroll = ScrollContainer.new()
	root_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	root_scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	margin.add_child(root_scroll)
	content = VBoxContainer.new()
	content.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	root_scroll.add_child(content)

	header = HBoxContainer.new()
	header.add_theme_constant_override("separation", 8)
	header_room = _label("", "Label")
	header_room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_room.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	header_room.accessibility_name = "Room"
	header.add_child(header_room)
	ring = RingView.new()
	ring.custom_minimum_size = Vector2(RING_SIZE, RING_SIZE)
	ring.accessibility_name = "Stillness progress"
	header.add_child(ring)
	menu_button = _button("menu", Copy.LABEL_MENU, _open_menu)
	menu_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	header.add_child(menu_button)

	board = BoardView.new()
	board.add_to_group("board")
	board.accessibility_name = "The board"
	board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	board.cell_tapped.connect(_on_cell_tapped)

	status_label = _label("", "Label")
	status_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	status_label.accessibility_name = "Room status"
	lid_button = _button("lid", Copy.LABEL_OPEN_LID, _on_lid)
	lid_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	lid_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	lid_button.add_to_group("primary")
	status_row = HBoxContainer.new()
	status_row.add_theme_constant_override("separation", 8)
	status_row.add_child(status_label)
	status_row.add_child(lid_button)

	## A 3 by 3 cross: up top centre, left and right in the middle, down bottom centre.
	dpad = GridContainer.new()
	dpad.columns = 3
	dpad.add_theme_constant_override("h_separation", 6)
	dpad.add_theme_constant_override("v_separation", 6)
	dpad.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	dpad.add_child(_spacer())
	dpad.add_child(_arrow("up", Copy.LABEL_UP))
	dpad.add_child(_spacer())
	dpad.add_child(_arrow("left", Copy.LABEL_LEFT))
	dpad.add_child(_spacer())
	dpad.add_child(_arrow("right", Copy.LABEL_RIGHT))
	dpad.add_child(_spacer())
	dpad.add_child(_arrow("down", Copy.LABEL_DOWN))
	dpad.add_child(_spacer())
	verbs = VBoxContainer.new()
	verbs.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	verbs.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	verbs.add_theme_constant_override("separation", 6)
	verbs.add_child(_verb("sit", Copy.LABEL_SIT, _do.bind("sit")))
	verbs.add_child(_verb("put_down", Copy.LABEL_PUT_DOWN, _do.bind("put_down")))
	verbs.add_child(_verb("wait", Copy.LABEL_WAIT, _do.bind("wait")))
	controls_row = HBoxContainer.new()
	controls_row.add_theme_constant_override("separation", 8)
	controls_row.add_child(dpad)
	controls_row.add_child(verbs)

	var title := _label(Copy.GAME_TITLE, "TitleLabel")
	room_label = _label("", "Label")
	riddle_label = _label("", "Label")
	hint_label = _label("", "Label")
	secondary = VBoxContainer.new()
	secondary.add_theme_constant_override("separation", 8)
	secondary.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	secondary.add_child(title)
	secondary.add_child(room_label)
	secondary.add_child(riddle_label)
	secondary.add_child(hint_label)
	secondary.add_child(_wide_button("hint", Copy.LABEL_HINT, _on_hint))
	secondary.add_child(_wide_button("undo", Copy.LABEL_UNDO, _on_undo))
	secondary.add_child(_wide_button("previous", Copy.LABEL_PREVIOUS, _on_previous))
	secondary.add_child(_wide_button("next", Copy.LABEL_NEXT, _on_next))

	_build_intro()
	_build_menu()
	add_child(intro)
	add_child(menu)
	_rebuild_columns()


func _build_intro() -> void:
	## A card sized to its content: title, the how-to text, then a full-width Start.
	intro_title = _label(Copy.FIRST_RUN_TITLE, "TitleLabel")
	intro_scroll = ScrollContainer.new()
	intro_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	intro_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	intro_text = _label(Copy.HOW_TO_PLAY, "Label")
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_child(intro_text)
	intro_scroll.add_child(inner)
	var body := VBoxContainer.new()
	body.add_theme_constant_override("separation", CARD_SEP)
	body.add_child(intro_title)
	body.add_child(intro_scroll)
	var start := _button("start", Copy.START_BUTTON, _close_intro)
	start.add_to_group("primary")
	intro = _overlay(body, start, true)
	intro_card = intro.get_node("Card")


## Sizes the How to play card to its text, centred, at most 90% of the screen in each
## direction. The text scrolls inside only when the card would otherwise be taller.
func _fit_intro() -> void:
	if intro_card == null:
		return
	var vp: Vector2 = get_viewport_rect().size
	var card_w: float = minf(vp.x * CARD_SHARE, CARD_MAX_WIDTH)
	var card_h: float = vp.y * CARD_SHARE
	var frame: float = 2.0 * (Palette.CARD_PAD + CARD_BORDER)
	var inner_w: float = card_w - frame
	var font: Font = intro_text.get_theme_font("font")
	## Line count is measured a little narrower than the label gets (its scrollbar takes
	## some width), so the estimate errs tall. Each line adds the label's line spacing.
	var px: int = Palette.body_px(scale_now)
	var measured: float = font.get_multiline_string_size(Copy.HOW_TO_PLAY, HORIZONTAL_ALIGNMENT_LEFT,
		inner_w - SCROLLBAR_ALLOWANCE, px).y
	var lines: float = roundf(measured / font.get_height(px))
	var spacing: float = float(intro_text.get_theme_constant("line_spacing"))
	var text_h: float = lines * font.get_height(px) + maxf(lines - 1.0, 0.0) * spacing + TEXT_SLACK
	## Heights come from the font, not the controls: their cached minimum sizes can lag
	## a text-size change until the next layout pass.
	var title_h: float = font.get_height(Palette.title_px(scale_now)) + 4.0
	var button_h: float = maxf(BUTTON_MIN.y, font.get_height(Palette.body_px(scale_now)) + 20.0)
	var fixed: float = frame + title_h + button_h + 2.0 * CARD_SEP
	intro_card.custom_minimum_size = Vector2(card_w, 0.0)
	intro_scroll.custom_minimum_size = Vector2(0.0, minf(text_h, maxf(card_h - fixed, 0.0)))
	intro_text.custom_minimum_size = Vector2(0.0, text_h)


func _build_menu() -> void:
	var body := VBoxContainer.new()
	body.size_flags_vertical = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	body.add_child(_label(Copy.GAME_TITLE, "TitleLabel"))
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	var inner := VBoxContainer.new()
	inner.add_theme_constant_override("separation", 10)
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	menu_rooms_heading = _label(Copy.LABEL_ROOMS, "Label")
	inner.add_child(menu_rooms_heading)
	menu_rooms = GridContainer.new()
	menu_rooms.columns = 2
	menu_rooms.add_theme_constant_override("h_separation", 8)
	menu_rooms.add_theme_constant_override("v_separation", 8)
	menu_rooms.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for index in range(RoomData.count()):
		var room_button := _wide_button("room_%d" % index, "", _on_room_chosen.bind(index))
		menu_rooms.add_child(room_button)
	inner.add_child(menu_rooms)
	inner.add_child(_label(Copy.LABEL_SETTINGS, "Label"))
	menu_pace = _wide_button("pace", "", _on_pace)
	menu_text = _wide_button("text", "", _on_text_size)
	menu_motion = _wide_button("motion", "", _on_motion)
	inner.add_child(menu_pace)
	inner.add_child(menu_text)
	inner.add_child(menu_motion)
	Telemetry.switch_after(menu_motion)
	inner.add_child(_wide_button("how_to", Copy.LABEL_HOW_TO, _show_how_to))
	menu_restart = _wide_button("restart", Copy.LABEL_RESTART, _on_restart_pressed)
	inner.add_child(menu_restart)
	scroll.add_child(inner)
	body.add_child(scroll)
	var close := _button("close", Copy.LABEL_CLOSE, _close_menu)
	menu = _overlay(body, close, false)


func _overlay(body: Control, dismiss: Button, fit: bool) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.visible = false
	var dim := ColorRect.new()
	dim.color = Palette.DIM
	dim.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.add_child(dim)
	var panel := PanelContainer.new()
	panel.name = "Card"
	panel.add_theme_stylebox_override("panel", Palette.card_box())
	if fit:
		panel.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
		panel.grow_horizontal = Control.GROW_DIRECTION_BOTH
		panel.grow_vertical = Control.GROW_DIRECTION_BOTH
	else:
		panel.anchor_left = 0.05
		panel.anchor_right = 0.95
		panel.anchor_top = 0.05
		panel.anchor_bottom = 0.95
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.add_child(body)
	if dismiss != null:
		column.add_child(dismiss)
	panel.add_child(column)
	root.add_child(panel)
	return root


func _label(text: String, variation: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if variation != "Label":
		label.theme_type_variation = variation
	return label


func _button(key: String, text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = BUTTON_MIN
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.focus_mode = Control.FOCUS_ALL
	button.accessibility_name = text
	button.pressed.connect(handler)
	buttons[key] = button
	return button


func _arrow(direction: String, text: String) -> Button:
	var button := _button(direction, "", _do.bind(direction))
	button.accessibility_name = text
	button.icon = _arrow_texture(direction)
	button.expand_icon = true
	button.custom_minimum_size = ARROW_CELL
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	button.add_to_group("primary")
	return button


func _spacer() -> Control:
	var spacer := Control.new()
	spacer.custom_minimum_size = ARROW_CELL
	return spacer


## A solid triangle icon, so the arrows need no font glyphs. Shape carries the
## direction; the accessible name carries it for screen readers too.
func _arrow_texture(direction: String) -> Texture2D:
	if arrow_cache.has(direction):
		return arrow_cache[direction]
	var size: int = 32
	var image := Image.create_empty(size, size, false, Image.FORMAT_RGBA8)
	image.fill(Color(0.0, 0.0, 0.0, 0.0))
	var tri: Array = _arrow_points(direction)
	for y in range(size):
		for x in range(size):
			if _inside(Vector2(x + 0.5, y + 0.5), tri[0], tri[1], tri[2]):
				image.set_pixel(x, y, Palette.INK)
	var texture := ImageTexture.create_from_image(image)
	arrow_cache[direction] = texture
	return texture


func _arrow_points(direction: String) -> Array:
	match direction:
		"up":
			return [Vector2(16, 5), Vector2(5, 27), Vector2(27, 27)]
		"down":
			return [Vector2(16, 27), Vector2(5, 5), Vector2(27, 5)]
		"left":
			return [Vector2(5, 16), Vector2(27, 5), Vector2(27, 27)]
	return [Vector2(27, 16), Vector2(5, 5), Vector2(5, 27)]


static func _inside(p: Vector2, a: Vector2, b: Vector2, c: Vector2) -> bool:
	var d1: float = (p.x - b.x) * (a.y - b.y) - (a.x - b.x) * (p.y - b.y)
	var d2: float = (p.x - c.x) * (b.y - c.y) - (b.x - c.x) * (p.y - c.y)
	var d3: float = (p.x - a.x) * (c.y - a.y) - (c.x - a.x) * (p.y - a.y)
	var negative: bool = d1 < 0.0 or d2 < 0.0 or d3 < 0.0
	var positive: bool = d1 > 0.0 or d2 > 0.0 or d3 > 0.0
	return not (negative and positive)


func _verb(key: String, text: String, handler: Callable) -> Button:
	var button := _button(key, text, handler)
	button.custom_minimum_size = Vector2(VERB_MIN_WIDTH, PLAY_MIN_HEIGHT)
	button.add_to_group("primary")
	return button


func _wide_button(key: String, text: String, handler: Callable) -> Button:
	return _button(key, text, handler)


## Re-evaluated on every resize. Keeps the board and the primary controls on the
## first screen at 100% text on phones in portrait and landscape.
func _relayout() -> void:
	var vp: Vector2 = get_viewport_rect().size
	var want_landscape: bool = vp.x > vp.y
	if not layout_ready or want_landscape != landscape_now:
		landscape_now = want_landscape
		layout_ready = true
		_rebuild_columns()
	var side: float = 0.0
	ring.custom_minimum_size = Vector2(RING_SIZE, RING_SIZE)
	if landscape_now:
		side = minf(vp.y - 40.0, vp.x * LANDSCAPE_SHARE)
		side = clampf(side, 160.0, 380.0)
	else:
		side = minf(vp.x - 40.0, vp.y - PORTRAIT_RESERVE)
		side = clampf(minf(side, 360.0), 160.0, 420.0)
	board.custom_minimum_size = Vector2(side, side)
	## Landscape has room for three status lines under the controls; portrait reserves four.
	var lines: float = LANDSCAPE_STATUS_LINES if landscape_now else PORTRAIT_STATUS_LINES
	status_label.custom_minimum_size = Vector2(0.0, STATUS_LINE_HEIGHT * lines * scale_now)
	## Wrapped buttons cache the height they had at their first, narrower layout.
	for key in buttons.keys():
		(buttons[key] as Button).update_minimum_size()
	_fit_intro()


func _rebuild_columns() -> void:
	var fresh: BoxContainer = HBoxContainer.new() if landscape_now else VBoxContainer.new()
	fresh.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	fresh.add_theme_constant_override("separation", 8)
	root_scroll.add_child(fresh)
	if landscape_now:
		left_col = VBoxContainer.new()
		left_col.add_theme_constant_override("separation", 8)
		right_col = VBoxContainer.new()
		right_col.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		right_col.add_theme_constant_override("separation", 8)
		fresh.add_child(left_col)
		fresh.add_child(right_col)
		_adopt(board, left_col)
		_adopt(header, right_col)
		_adopt(controls_row, right_col)
		_adopt(status_row, right_col)
		_adopt(secondary, right_col)
	else:
		left_col = null
		right_col = null
		_adopt(header, fresh)
		_adopt(board, fresh)
		_adopt(status_row, fresh)
		_adopt(controls_row, fresh)
		_adopt(secondary, fresh)
	if content != null:
		root_scroll.remove_child(content)
		content.queue_free()
	content = fresh


func _adopt(node: Control, parent: Node) -> void:
	if node.get_parent() != null:
		node.reparent(parent, false)
	else:
		parent.add_child(node)


func _overlay_open() -> bool:
	return intro.visible or menu.visible


## While an overlay is open the page underneath is inert: its controls are hidden so
## they cannot be reached by touch, pointer or focus. The board and room name stay
## visible behind the dim layer.
func _apply_overlay_state() -> void:
	var open: bool = _overlay_open()
	controls_row.visible = not open
	secondary.visible = not open
	menu_button.visible = not open


func _do(action: String, arg: Variant = null) -> void:
	if _overlay_open():
		return
	_flush_ticks()
	var was_solved: bool = Rules.is_solved(state)
	var result: Dictionary = Rules.act(state, action, arg)
	state = result["state"]
	run_log.append(RunLog.act_entry(action, arg))
	message = "" if bool(result["ok"]) else str(result["reason"])
	var passed_now: bool = bool(result["ok"]) and not was_solved and Rules.is_solved(state)
	if passed_now:
		var before: int = Progress.passed_count(progress)
		Progress.record_solved(progress, int(state["room"]))
		message = _pass_message(Progress.milestone(before, Progress.passed_count(progress)))
	_persist()
	_refresh()
	if passed_now:
		board.start_light()


## What the player did in this room, and a milestone line when one is reached.
func _pass_message(milestone: int) -> String:
	var text: String = Copy.reflection(state["kinds"])
	if milestone > 0:
		text += " " + str(Copy.MILESTONE_LINES[milestone])
	return text


## Takes back the most recent accepted press by rebuilding the room from its log.
func _on_undo() -> void:
	if _overlay_open():
		return
	_flush_ticks()
	var plan: Dictionary = RunLog.undo_plan(int(state["room"]), false, run_log)
	if bool(plan["ok"]):
		run_log = plan["log"]
		state = plan["state"]
		message = Copy.UNDONE
		_persist()
	else:
		message = str(plan["reason"])
	_refresh()


func _on_cell_tapped(cell: Vector2i) -> void:
	_do("tap", cell)


func _on_lid() -> void:
	_do("close_chest" if bool(state["chest_open"]) else "open_chest")


func _on_hint() -> void:
	var result: Dictionary = Rules.hint(state)
	if bool(result["ok"]):
		_flush_ticks()
		state = result["state"]
		run_log.append(["hint"])
		message = ""
		_persist()
	else:
		message = str(result["reason"])
	_refresh()


func _on_pace() -> void:
	progress["settings"]["gentle"] = not _gentle()
	state = Rules.set_pace(state, _gentle())["state"]
	run_log.append(["pace", _gentle()])
	message = "Pace is now %s." % ("gentle" if _gentle() else "standard")
	_persist()
	_refresh_menu()
	_refresh()


func _on_text_size() -> void:
	var sizes: Array = Progress.TEXT_SIZES
	var at: int = sizes.find(int(progress["settings"]["text"]))
	progress["settings"]["text"] = int(sizes[(at + 1) % sizes.size()])
	apply_text_scale(Progress.text_scale(progress))
	_persist()
	_refresh_menu()


func _on_motion() -> void:
	progress["settings"]["reduce_motion"] = not bool(progress["settings"]["reduce_motion"])
	board.set_motion(not bool(progress["settings"]["reduce_motion"]))
	_persist()
	_refresh_menu()


## Restart sits in the Menu and asks once more before it clears the room.
func _on_restart_pressed() -> void:
	if not restart_armed:
		restart_armed = true
		_refresh_menu()
		return
	restart_armed = false
	menu.visible = false
	_apply_overlay_state()
	_on_restart()
	_refresh_menu()


func _on_restart() -> void:
	_go_room(int(state["room"]))
	message = "Room restarted."
	_refresh()


func _on_previous() -> void:
	if int(state["room"]) > 0:
		_go_room(int(state["room"]) - 1)


func _on_next() -> void:
	if Rules.is_solved(state) and int(state["room"]) < Rules.room_count() - 1:
		_go_room(int(state["room"]) + 1)


func _on_room_chosen(index: int) -> void:
	_go_room(index)
	menu.visible = false
	_apply_overlay_state()
	_refresh()


func _go_room(index: int) -> void:
	Progress.set_room(progress, index)
	run_log = [["pace", _gentle()]]
	pending_ticks = 0.0
	state = Rules.new_room(int(progress["room"]), _gentle())
	message = ""
	_persist()
	_refresh()


func _close_intro() -> void:
	intro.visible = false
	progress["intro_seen"] = true
	_persist()
	_apply_overlay_state()
	_refresh()


func _show_how_to() -> void:
	menu.visible = false
	intro.visible = true
	_apply_overlay_state()


func _open_menu() -> void:
	_refresh_menu()
	menu.visible = true
	_apply_overlay_state()


func _close_menu() -> void:
	menu.visible = false
	restart_armed = false
	_apply_overlay_state()
	_refresh()


func _flush_ticks() -> void:
	if pending_ticks > 0.0 and not Rules.is_solved(state):
		run_log.append_array(RunLog.time_entries(pending_ticks))
	pending_ticks = 0.0


func _persist() -> void:
	progress["run"] = {"room": int(state["room"]), "log": run_log.duplicate(true)}
	Progress.save(progress)
	save_timer = 0.0


func _refresh() -> void:
	var index: int = int(state["room"])
	var def: Dictionary = RoomData.definition(index)
	header_room.text = "Room %d of %d" % [index + 1, Rules.room_count()]
	room_label.text = str(def["name"])
	riddle_label.text = str(def["riddle"])
	board.set_state(state)
	board.accessibility_name = Copy.board_description(state, str(def["name"]), Rules.shut_reason(state))
	hint_label.text = Rules.hint_text(state)
	_refresh_clock()
	_sync_buttons()


## Clock-driven parts only: the ring and the status line while idle time runs.
func _refresh_clock() -> void:
	var def: Dictionary = RoomData.definition(int(state["room"]))
	var stillness: bool = Rules.has_kind(state, "stillness")
	ring.visible = stillness
	ring.set_fraction(Rules.still_fraction(state))
	ring.accessibility_name = "Stillness progress, %d percent" % int(roundf(Rules.still_fraction(state) * 100.0))
	status_label.text = _status_text(def)
	board.queue_redraw()


func _status_text(def: Dictionary) -> String:
	var lines: PackedStringArray = PackedStringArray()
	if message != "":
		lines.append(message)
	if Rules.is_solved(state):
		lines.append("The way is passed. NEXT ROOM is ready when you are.")
	elif Rules.has_kind(state, "stillness") and not bool(state["revealed"]):
		lines.append("Still for %.0f of %.0f seconds. A move starts the count again." % [
			minf(float(state["still"]), float(state["wait_needed"])), float(state["wait_needed"]),
		])
	else:
		lines.append(str(def["tip"]))
	return "\n".join(lines)


func _sync_buttons() -> void:
	var solved: bool = Rules.is_solved(state)
	var index: int = int(state["room"])
	for key in ["up", "down", "left", "right", "sit", "put_down", "wait", "lid"]:
		buttons[key].disabled = solved
	var has_lid: bool = Rules.has_kind(state, "chest")
	buttons["lid"].visible = has_lid
	buttons["lid"].text = Copy.LABEL_SHUT_LID if bool(state["chest_open"]) else Copy.LABEL_OPEN_LID
	buttons["hint"].disabled = not Rules.hint_ready(state)
	buttons["hint"].text = "%s (%d OF %d)" % [Copy.LABEL_HINT, int(state["hints"]), Rules.HINT_LIMIT]
	buttons["undo"].disabled = solved or not bool(RunLog.undo_plan(index, false, run_log)["ok"])
	buttons["previous"].disabled = index <= 0
	buttons["next"].disabled = not (solved and index < Rules.room_count() - 1)
	_refresh_menu()


func _refresh_menu() -> void:
	if menu_pace == null:
		return
	menu_pace.text = Copy.LABEL_PACE_GENTLE if _gentle() else Copy.LABEL_PACE_STANDARD
	menu_text.text = "TEXT SIZE: %d%%" % int(progress["settings"]["text"])
	var reduced: bool = bool(progress["settings"]["reduce_motion"])
	menu_motion.text = Copy.LABEL_MOTION_ON if reduced else Copy.LABEL_MOTION_OFF
	if menu_restart != null:
		menu_restart.text = Copy.LABEL_RESTART_CONFIRM if restart_armed else Copy.LABEL_RESTART
	menu_rooms_heading.text = Copy.rooms_heading(Progress.passed_count(progress), RoomData.count())
	for index in range(RoomData.count()):
		var room_button: Button = buttons["room_%d" % index]
		var open: bool = index <= int(progress["unlocked"])
		room_button.disabled = not open
		room_button.text = ("%d  %s" % [index + 1, RoomData.definition(index)["name"]]) if open \
			else "%d  %s" % [index + 1, Copy.LABEL_LOCKED]
		if Progress.is_passed(progress, index):
			room_button.text += " — " + Copy.LABEL_PASSED
		room_button.accessibility_name = room_button.text
