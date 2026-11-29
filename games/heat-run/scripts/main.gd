extends Control
## Heat Run screen: builds the layout in code and routes input to the pure rules.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Catalog = preload("res://scripts/catalog.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")

var data: Dictionary = {}
var game: Dictionary = {}
var board: BoardView
var score_label: Label
var heat_label: Label
var heat_pips: Array = []
var best_label: Label
var status_label: Label
var undo_button: Button
var reduce_check: CheckButton
var pad: Dictionary = {}
var how_root: Control
var over_root: Control
var over_label: Label
var confirm: ConfirmationDialog
var _shown: Array = []


func _ready() -> void:
	data = Progress.load_saved(_new_seed())
	game = data["game"]
	_build_ui()
	_refresh(false)


## Public entry for swipes, arrows and keys. Returns true when the board moved.
func apply_direction(dir: String) -> bool:
	if _overlay_open():
		return false
	var next: Dictionary = Rules.apply_move(game, {"dir": dir})
	if not Rules.changed(game, next):
		board.nudge()
		status_label.text = "Nothing can slide %s. Try another way." % dir
		return false
	game = next
	_commit()
	_refresh(true)
	return true


func undo_last() -> void:
	if (game["history"] as Array).is_empty():
		return
	game = Rules.undo(game)
	_commit()
	_refresh(false)


func restart_run() -> void:
	game = Rules.new_game(_new_seed(), {})
	_shown = []
	_commit()
	_refresh(false)


func _input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key: InputEventKey = event as InputEventKey
	if not key.pressed or key.echo or _overlay_open():
		return
	var dir: String = _direction_for_key(key.keycode)
	if dir == "":
		return
	get_viewport().set_input_as_handled()
	apply_direction(dir)


static func _direction_for_key(code: int) -> String:
	match code:
		KEY_UP, KEY_W:
			return "up"
		KEY_DOWN, KEY_S:
			return "down"
		KEY_LEFT, KEY_A:
			return "left"
		KEY_RIGHT, KEY_D:
			return "right"
	return ""


static func _new_seed() -> int:
	return randi() & Rules.SEED_MASK


func _overlay_open() -> bool:
	return how_root.visible or over_root.visible or confirm.visible


func _commit() -> void:
	data["game"] = game
	data["best"] = maxi(int(data["best"]), int(game["score"]))
	if not Progress.save(data):
		push_warning("Heat Run could not save this run on the device.")


func _refresh(animate: bool) -> void:
	var heat: int = int(game["heat"])
	score_label.text = "Score %d" % int(game["score"])
	heat_label.text = "Heat %d of %d" % [heat, Rules.HEAT_LIMIT]
	for i in range(heat_pips.size()):
		var pip: ColorRect = heat_pips[i]
		pip.color = Catalog.heat_color(heat) if i < heat else Catalog.PIP_OFF
	best_label.text = "Best %d" % int(data["best"])
	var cells: Array = game["cells"]
	var motion_on: bool = bool(data["reduce_motion"])
	board.reduce_motion = motion_on
	board.render(cells, _shown, animate and not motion_on)
	_shown = cells.duplicate()
	status_label.text = str(game["note"])
	undo_button.disabled = (game["history"] as Array).is_empty()
	reduce_check.set_pressed_no_signal(motion_on)
	over_label.text = "No slide can move a tile.\nScore %d. Best %d." % [int(game["score"]), int(data["best"])]
	over_root.visible = bool(game["over"])


func _toggle_motion(on: bool) -> void:
	data["reduce_motion"] = on
	board.reduce_motion = on
	Progress.save(data)


func _build_ui() -> void:
	var background: ColorRect = ColorRect.new()
	background.color = Catalog.BG
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll: ScrollContainer = ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin: MarginContainer = MarginContainer.new()
	scroll.add_child(margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 12], ["margin_bottom", 12]]:
		margin.add_theme_constant_override(kv[0], kv[1])
	var column: VBoxContainer = VBoxContainer.new()
	margin.add_child(column)
	column.add_theme_constant_override("separation", 6)
	column.add_child(_label("Heat Run", 30, Catalog.INK, false))
	column.add_child(_label("A caper in Port Saltmere. Merge the jobs.", 16, Catalog.MUTED))
	column.add_child(_score_row())
	board = BoardView.new()
	board.build()
	board.swipe_requested.connect(apply_direction)
	column.add_child(board)
	status_label = _label("", 16, Catalog.INK)
	status_label.custom_minimum_size = Vector2(0, 44)
	column.add_child(status_label)
	column.add_child(_controls_row())
	column.add_child(_footer_row())
	_build_how_panel()
	_build_over_panel()
	confirm = ConfirmationDialog.new()
	confirm.title = "Restart this run?"
	confirm.dialog_text = "Your current run ends. Your best score stays saved."
	confirm.ok_button_text = "Restart run"
	confirm.cancel_button_text = "Keep playing"
	confirm.confirmed.connect(restart_run)
	add_child(confirm)


func _score_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	score_label = _label("", 18, Catalog.INK, false)
	row.add_child(score_label)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	heat_label = _label("", 18, Catalog.INK, false)
	row.add_child(heat_label)
	var pips: HBoxContainer = HBoxContainer.new()
	pips.add_theme_constant_override("separation", 4)
	for i in range(Rules.HEAT_LIMIT):
		var pip: ColorRect = ColorRect.new()
		pip.custom_minimum_size = Vector2(18, 14)
		pip.color = Catalog.PIP_OFF
		pip.mouse_filter = Control.MOUSE_FILTER_IGNORE
		pips.add_child(pip)
		heat_pips.append(pip)
	row.add_child(pips)
	return row


func _controls_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	var arrows: GridContainer = GridContainer.new()
	arrows.columns = 3
	arrows.add_theme_constant_override("h_separation", 6)
	arrows.add_theme_constant_override("v_separation", 6)
	var layout: Array = [["", ""], ["Up", "up"], ["", ""], ["Left", "left"], ["", ""],
		["Right", "right"], ["", ""], ["Down", "down"], ["", ""]]
	for item in layout:
		if str(item[1]) == "":
			var gap: Control = Control.new()
			gap.custom_minimum_size = Vector2(68, 50)
			arrows.add_child(gap)
			continue
		var direction: String = str(item[1])
		var arrow: Button = _button(str(item[0]), apply_direction.bind(direction))
		arrow.custom_minimum_size = Vector2(68, 50)
		arrow.accessibility_name = "Slide %s" % direction
		pad[direction] = arrow
		arrows.add_child(arrow)
	row.add_child(arrows)
	var side: VBoxContainer = VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 6)
	undo_button = _button("Undo", undo_last)
	side.add_child(undo_button)
	side.add_child(_button("Restart", confirm_restart))
	side.add_child(_button("How to play", _show_how.bind(true)))
	row.add_child(side)
	return row


func _footer_row() -> HBoxContainer:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	best_label = _label("", 16, Catalog.MUTED, false)
	row.add_child(best_label)
	var spacer: Control = Control.new()
	spacer.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(spacer)
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.accessibility_name = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0, 44)
	reduce_check.add_theme_font_size_override("font_size", 16)
	reduce_check.add_theme_color_override("font_color", Catalog.INK)
	reduce_check.add_theme_color_override("font_hover_color", Catalog.INK)
	reduce_check.toggled.connect(_toggle_motion)
	row.add_child(reduce_check)
	return row


func confirm_restart() -> void:
	confirm.popup_centered(Vector2i(360, 200))


func _build_how_panel() -> void:
	var body: Label = _label("", 16, Catalog.INK)
	body.text = ("Slide every job with a swipe or the arrows. Two equal jobs merge into the next one up.\n"
		+ "Merges at Boost Car and above add Heat. At 5 Heat a Patrol car rolls into an empty square.\n"
		+ "Patrols move the opposite way to your swipe. A Patrol that reaches a job busts it two levels; level 1 and 2 jobs are removed.\n"
		+ "Drive a Getaway Car into a Patrol and both are removed. A Driver and a Planner that meet form a Crew, which clears every Patrol in its row.\n"
		+ "Heat cools by 1 after 8 quiet moves in a row. The run ends when no swipe can move anything.\n"
		+ "Undo is unlimited. Nothing here is timed.")
	how_root = _overlay("How to play", body, [["Got it", _show_how.bind(false)]])


func _build_over_panel() -> void:
	over_label = _label("", 18, Catalog.INK)
	over_root = _overlay("Run over", over_label, [["Undo last move", undo_last], ["New run", confirm_restart]])


func _show_how(on: bool) -> void:
	how_root.visible = on


## Full-screen dimmer with a centred card. actions: Array of [text, Callable].
func _overlay(title: String, body: Control, actions: Array) -> Control:
	var root: Control = Control.new()
	root.visible = false
	add_child(root)
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var dimmer: ColorRect = ColorRect.new()
	dimmer.color = Color(0, 0, 0, 0.6)
	dimmer.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(dimmer)
	dimmer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var center: CenterContainer = CenterContainer.new()
	root.add_child(center)
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var card: PanelContainer = PanelContainer.new()
	card.custom_minimum_size = Vector2(340, 0)
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = Catalog.PANEL
	shape.border_color = Catalog.BRASS
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(16)
	shape.set_content_margin_all(18)
	card.add_theme_stylebox_override("panel", shape)
	center.add_child(card)
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	card.add_child(column)
	column.add_child(_label(title, 22, Catalog.BRASS))
	var scroll: ScrollContainer = ScrollContainer.new()
	scroll.custom_minimum_size = Vector2(0, 240)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	scroll.add_child(body)
	for action in actions:
		column.add_child(_button(str(action[0]), action[1]))
	return root


func _label(text_value: String, px: int, color: Color, wrap: bool = true) -> Label:
	var label: Label = Label.new()
	label.text = text_value
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	label.add_theme_font_size_override("font_size", px)
	label.add_theme_color_override("font_color", color)
	return label


func _button(title: String, action: Callable) -> Button:
	var button: Button = Button.new()
	button.text = title
	button.accessibility_name = title
	button.custom_minimum_size = Vector2(0, 50)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 17)
	var shape: StyleBoxFlat = StyleBoxFlat.new()
	shape.bg_color = Catalog.BUTTON
	shape.border_color = Catalog.EDGE
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	shape.set_content_margin_all(6)
	var hover: StyleBoxFlat = shape.duplicate() as StyleBoxFlat
	hover.bg_color = Catalog.BUTTON.lightened(0.08)
	var pressed: StyleBoxFlat = shape.duplicate() as StyleBoxFlat
	pressed.bg_color = Catalog.BUTTON.darkened(0.1)
	var focus: StyleBoxFlat = StyleBoxFlat.new()
	focus.draw_center = false
	focus.border_color = Catalog.BRASS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	button.add_theme_stylebox_override("normal", shape)
	button.add_theme_stylebox_override("hover", hover)
	button.add_theme_stylebox_override("pressed", pressed)
	button.add_theme_stylebox_override("disabled", shape)
	button.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		button.add_theme_color_override(mode, Catalog.INK)
	button.add_theme_color_override("font_disabled_color", Catalog.MUTED)
	button.pressed.connect(action)
	return button
