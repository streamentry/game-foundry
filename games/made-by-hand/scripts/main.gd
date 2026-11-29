extends Control
## Made by Hand: a turn-based merge puzzle about spotting fakes before you merge.
## Layout is built in code. Rules live in rules.gd; this script only routes input,
## saves, and shows the result.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Style = preload("res://scripts/tile_style.gd")
const Ui = preload("res://scripts/ui_kit.gd")
const TileView = preload("res://scripts/tile_view.gd")

const SWIPE_MIN: float = 40.0
const ARROW_SIZE: Vector2 = Vector2(96, 56)
const DIR_KEYS: Dictionary = {
	KEY_LEFT: "left", KEY_A: "left",
	KEY_RIGHT: "right", KEY_D: "right",
	KEY_UP: "up", KEY_W: "up",
	KEY_DOWN: "down", KEY_S: "down",
}
const ARROWS: Dictionary = {"up": "↑", "left": "←", "right": "→", "down": "↓"}
const HOW_TO: String = "Made by Hand is a merge puzzle. Swipe the board, or press an arrow, to slide every tile.\n" \
	+ "- Two real tiles of the same tier merge into the next tier. Sketch and Sketch make a Zine.\n" \
	+ "- Every third changing move, a Slop tile arrives. It copies a real tier 1 to 3, but it has tells: a tilted name and extra stroke marks.\n" \
	+ "- A Slop that meets a real tile of the same shown tier becomes Engagement Bait. Bait never moves or merges, and costs 20 points.\n" \
	+ "- Two Slop tiles become a Bloat. Bloats slide but never merge. A Bloat already on the edge you swipe toward slides off for 30 points.\n" \
	+ "- Tell strength sets how obvious the tells are. Labeled adds an AI? badge.\n" \
	+ "- Undo is unlimited. Restart asks first. There is no timer."

var data: Dictionary = {}
var state: Dictionary = {}
var cells: Array = []
var arrow_buttons: Array = []
var score_label: Label
var best_label: Label
var moves_label: Label
var slop_label: Label
var status_label: Label
var over_label: Label
var board_tray: PanelContainer
var undo_button: Button
var tell_select: OptionButton
var reduce_toggle: CheckButton
var over_panel: PanelContainer
var help_panel: PanelContainer
var confirm: ConfirmationDialog
var _swipe_from: Vector2 = Vector2.ZERO
var _swiping: bool = false


func _ready() -> void:
	data = Progress.load_saved(Progress.new_seed())
	state = data["game"]
	_build_ui()
	refresh()


## Pure: the direction a drag represents, or "" when it is too short.
static func swipe_direction(delta: Vector2) -> String:
	if maxf(absf(delta.x), absf(delta.y)) < SWIPE_MIN:
		return ""
	if absf(delta.x) >= absf(delta.y):
		return "right" if delta.x > 0.0 else "left"
	return "down" if delta.y > 0.0 else "up"


## Pure: one status line for what a move did, most important event first.
static func describe_events(events: Array, gained: int) -> String:
	var kinds: Array = []
	for event in events:
		kinds.append(event["type"])
	if kinds.has("bait"):
		return "Engagement Bait appeared. It never moves or merges (%d points)." % gained
	if kinds.has("eject"):
		return "A Bloat slid off the edge (+%d points)." % gained
	if kinds.has("bloat"):
		return "Two Slop tiles became a Bloat. It slides but never merges."
	if kinds.has("merge"):
		return "Merged into the next tier (+%d points)." % gained
	return "Moved. No merge this time."


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo or confirm.visible:
		return
	if not DIR_KEYS.has(key.keycode):
		return
	get_viewport().set_input_as_handled()
	move(DIR_KEYS[key.keycode])


## Applies one swipe or arrow press. Returns true when the board changed.
func move(dir: String) -> bool:
	if bool(state["over"]):
		status_label.text = "No tile can move. Start a new board to keep playing."
		return false
	var result: Dictionary = Rules.apply_move(state, dir)
	if not bool(result["changed"]):
		status_label.text = "Nothing moved that way. Try another direction."
		_bump_board()
		return false
	var before: Array = state["board"]
	state = result["state"]
	data["game"] = state
	data["best"] = maxi(int(data["best"]), int(state["score"]))
	var saved: bool = _save()
	refresh()
	status_label.text = describe_events(result["events"], int(result["gained"]))
	if not saved:
		status_label.text += " Progress could not be saved on this device."
	_pulse_changed(before, state["board"])
	return true


func undo_move() -> void:
	if (state["history"] as Array).is_empty():
		return
	state = Rules.undo(state)
	data["game"] = state
	_save()
	refresh()
	status_label.text = "Undid one move. The spawn is undone too."


func start_new_game() -> void:
	state = Rules.new_game(Progress.new_seed())
	data["game"] = state
	_save()
	refresh()
	status_label.text = "New board. Every third changing move brings a Slop tile."


func set_tell(index: int) -> void:
	data["tell"] = Style.TELLS[clampi(index, 0, Style.TELLS.size() - 1)]
	_save()
	refresh()


func set_reduce(on: bool) -> void:
	data["reduce_motion"] = on
	_save()


func toggle_help() -> void:
	help_panel.visible = not help_panel.visible


func refresh() -> void:
	var board: Array = state["board"]
	var tell: String = data["tell"]
	for i in range(cells.size()):
		cells[i].show_tile(board[i], tell)
	score_label.text = "Score %d" % int(state["score"])
	best_label.text = "Best %d" % int(data["best"])
	moves_label.text = "Moves %d" % int(state["moves"])
	var wait: int = Rules.moves_until_slop(int(state["moves"]))
	slop_label.text = "Next Slop tile after %d more changing move%s" % [wait, "" if wait == 1 else "s"]
	undo_button.disabled = (state["history"] as Array).is_empty()
	over_panel.visible = bool(state["over"])
	over_label.text = "No tile can move. Final score %d, best %d." % [int(state["score"]), int(data["best"])]
	reduce_toggle.set_pressed_no_signal(bool(data["reduce_motion"]))
	tell_select.select(Style.tell_index(tell))


func _save() -> bool:
	return Progress.save(data)


# ---- layout ------------------------------------------------------------------

func _build_ui() -> void:
	var paper: ColorRect = ColorRect.new()
	paper.color = Ui.PAPER
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(paper)
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll: ScrollContainer = ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin: MarginContainer = MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 28)
	scroll.add_child(margin)
	var column: VBoxContainer = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 12)
	margin.add_child(column)
	column.add_child(_header())
	column.add_child(_score_row())
	column.add_child(_board_block())
	column.add_child(_arrow_pad())
	column.add_child(_action_row())
	column.add_child(_settings_block())
	status_label = Ui.label("", 17)
	column.add_child(status_label)
	over_panel = _game_over_panel()
	column.add_child(over_panel)
	help_panel = _help_panel()
	column.add_child(help_panel)
	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Start a new board? The current board is discarded. Your best score stays."
	confirm.ok_button_text = "Start over"
	confirm.confirmed.connect(start_new_game)
	add_child(confirm)


func _header() -> Control:
	var column: VBoxContainer = VBoxContainer.new()
	column.add_child(Ui.label("MADE BY HAND  ·  A MERGE PUZZLE", 16, Ui.INK_MUTED))
	column.add_child(Ui.label("Spot the fake before you merge it.", 28))
	return column


func _score_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	score_label = Ui.label("", 18)
	best_label = Ui.label("", 18)
	moves_label = Ui.label("", 18)
	for item in [score_label, best_label, moves_label]:
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item)
	return row


func _board_block() -> Control:
	var block: VBoxContainer = VBoxContainer.new()
	block.add_theme_constant_override("separation", 8)
	slop_label = Ui.label("", 16, Ui.INK_MUTED)
	block.add_child(slop_label)
	board_tray = PanelContainer.new()
	board_tray.add_theme_stylebox_override("panel", _tray_style())
	board_tray.mouse_filter = Control.MOUSE_FILTER_STOP
	board_tray.gui_input.connect(_on_board_input)
	var grid: GridContainer = GridContainer.new()
	grid.columns = Rules.SIZE
	grid.add_theme_constant_override("h_separation", 2)
	grid.add_theme_constant_override("v_separation", 2)
	board_tray.add_child(grid)
	for i in range(Rules.CELLS):
		var view: TileView = TileView.new()
		grid.add_child(view)
		cells.append(view)
	var center: CenterContainer = CenterContainer.new()
	center.add_child(board_tray)
	block.add_child(center)
	block.add_child(Ui.label("Swipe the board or press an arrow. Equal real tiles merge into the next tier.", 16))
	return block


func _tray_style() -> StyleBoxFlat:
	var shape: StyleBoxFlat = Ui.box(Ui.TRAY, Ui.TRAY, 0, 8)
	shape.set_content_margin_all(0.0)
	return shape


func _arrow_pad() -> Control:
	var center: CenterContainer = CenterContainer.new()
	var pad: GridContainer = GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 6)
	pad.add_theme_constant_override("v_separation", 6)
	var layout: Array = [null, "up", null, "left", null, "right", null, "down", null]
	for dir in layout:
		if dir == null:
			var gap: Control = Control.new()
			gap.custom_minimum_size = ARROW_SIZE
			pad.add_child(gap)
			continue
		var item: Button = Ui.button(ARROWS[dir], move.bind(dir))
		item.accessibility_name = "Move " + str(dir)
		item.custom_minimum_size = ARROW_SIZE
		item.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
		item.add_theme_font_size_override("font_size", 26)
		arrow_buttons.append(item)
		pad.add_child(item)
	center.add_child(pad)
	return center


func _action_row() -> Control:
	var row: HBoxContainer = HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	undo_button = Ui.button("Undo", undo_move)
	row.add_child(undo_button)
	row.add_child(Ui.button("Restart", _ask_restart))
	return row


func _settings_block() -> Control:
	var block: VBoxContainer = VBoxContainer.new()
	block.add_theme_constant_override("separation", 8)
	block.add_child(Ui.label("Tell strength for Slop tiles", 17))
	tell_select = OptionButton.new()
	tell_select.add_item("Subtle (default): slight tilt, one stroke", 0)
	tell_select.add_item("Clear: stronger tilt, three strokes", 1)
	tell_select.add_item("Labeled: subtle tells plus an AI? badge", 2)
	tell_select.custom_minimum_size = Vector2(0, 52)
	tell_select.accessibility_name = "Tell strength"
	tell_select.add_theme_font_size_override("font_size", 17)
	tell_select.item_selected.connect(set_tell)
	block.add_child(tell_select)
	reduce_toggle = CheckButton.new()
	reduce_toggle.text = "Reduce motion"
	reduce_toggle.accessibility_name = "Reduce motion"
	reduce_toggle.custom_minimum_size = Vector2(0, 48)
	reduce_toggle.add_theme_font_size_override("font_size", 17)
	reduce_toggle.toggled.connect(set_reduce)
	block.add_child(reduce_toggle)
	block.add_child(Ui.button("How to play", toggle_help))
	return block


func _game_over_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var shape: StyleBoxFlat = Ui.box(Ui.CARD, Ui.EDGE, 2, 16)
	shape.set_content_margin_all(12.0)
	panel.add_theme_stylebox_override("panel", shape)
	panel.visible = false
	var column: VBoxContainer = VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	panel.add_child(column)
	over_label = Ui.label("", 18)
	column.add_child(over_label)
	column.add_child(Ui.button("New board", start_new_game, true))
	return panel


func _help_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var shape: StyleBoxFlat = Ui.box(Ui.CARD, Ui.EDGE, 1, 16)
	shape.set_content_margin_all(14.0)
	panel.add_theme_stylebox_override("panel", shape)
	panel.visible = false
	panel.add_child(Ui.label(HOW_TO, 17))
	return panel


func _ask_restart() -> void:
	confirm.popup_centered()


# ---- input and feedback --------------------------------------------------------

func _on_board_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	if touch != null:
		_swipe_event(touch.pressed, touch.position)
		return
	var click := event as InputEventMouseButton
	if click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_swipe_event(click.pressed, click.position)


func _swipe_event(pressed: bool, at: Vector2) -> void:
	if pressed:
		_swipe_from = at
		_swiping = true
	elif _swiping:
		_swiping = false
		var dir: String = swipe_direction(at - _swipe_from)
		if dir != "":
			move(dir)


## Short pop on every tile whose content changed. Skipped under reduce motion.
func _pulse_changed(before: Array, after: Array) -> void:
	if bool(data["reduce_motion"]):
		return
	for i in range(cells.size()):
		if after[i] == null or Rules.same_tile(before[i], after[i]):
			continue
		var view: Control = cells[i]
		view.pivot_offset = view.size * 0.5
		view.scale = Vector2(0.92, 0.92)
		var tw: Tween = view.create_tween()
		tw.tween_property(view, "scale", Vector2.ONE, 0.16).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Dims the tray briefly when a press changes nothing. Skipped under reduce motion.
func _bump_board() -> void:
	if bool(data["reduce_motion"]):
		return
	board_tray.modulate = Color(0.9, 0.9, 0.9)
	var tw: Tween = board_tray.create_tween()
	tw.tween_property(board_tray, "modulate", Color.WHITE, 0.14)
