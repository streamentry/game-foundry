extends Control
## Made by Hand: a turn-based merge puzzle about spotting fakes before you merge.
## Layout is built in code. Rules live in rules.gd; this script only routes input,
## saves, and shows the result. The qa_* methods and the debug-only autoplay
## drive the same move path the player uses.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Hints = preload("res://scripts/hints.gd")
const Progress = preload("res://scripts/progress.gd")
const Style = preload("res://scripts/tile_style.gd")
const Ui = preload("res://scripts/ui_kit.gd")
const TileView = preload("res://scripts/tile_view.gd")
const Moments = preload("res://scripts/moments.gd")
const Gallery = preload("res://scripts/gallery.gd")
const Lesson = preload("res://scripts/lesson.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const PULSE_FROM: float = 0.92
const PULSE_SEC: float = 0.16
const MERGE_PULSE_FROM: float = 0.86
const MERGE_PULSE_SEC: float = 0.24
const SWIPE_MIN: float = 40.0
const SWIPE_TRAVEL: float = 140.0
const SWIPE_STEPS: int = 7
const AUTOPLAY_GAP_SEC: float = 0.3
const QA_SEED: int = 20261129
const DIR_KEYS: Dictionary = {
	KEY_LEFT: "left", KEY_A: "left",
	KEY_RIGHT: "right", KEY_D: "right",
	KEY_UP: "up", KEY_W: "up",
	KEY_DOWN: "down", KEY_S: "down",
}
const DIR_VECTORS: Dictionary = {
	"left": Vector2(-1, 0), "right": Vector2(1, 0), "up": Vector2(0, -1), "down": Vector2(0, 1),
}
const ARROW_LABELS: Dictionary = {"up": "Up", "left": "Left", "right": "Right", "down": "Down"}
const TELL_CHOICES: Array = ["Tells: Subtle", "Tells: Clear", "Tells: Labeled + AI?"]
const TEXT_CHOICES: Array = ["Text 100%", "Text 125%", "Text 150%"]
const HOW_TO: String = "Made by Hand is a merge puzzle. Swipe the board, or tap an arrow, to slide every tile.\n" \
	+ "- Two real tiles of the same tier merge into the next tier. Sketch and Sketch make a Zine.\n" \
	+ "- Every third changing move, a Slop tile arrives. It copies a real tier 1 to 3. Its name and tier look like a real tile, but it has tells: a tilted glyph and extra stroke marks.\n" \
	+ "- A Slop that meets a real tile of the same shown tier becomes Engagement Bait. Bait never moves or merges, and costs 20 points.\n" \
	+ "- Two Slop tiles become a Bloat. Bloats slide but never merge. A Bloat already on the edge you swipe toward slides off for 30 points.\n" \
	+ "- Tells sets how obvious the tells are. Labeled adds an AI? badge.\n" \
	+ "- Text size makes all text and tiles larger.\n" \
	+ "- High contrast makes every outline solid and darker.\n" \
	+ "- Hint names one direction and the reason. It never moves for you.\n" \
	+ "- Undo is unlimited. Restart asks first. There is no timer."
const COPY: Dictionary = {
	"start": "Spot the fake before you merge it. Swipe the board or tap an arrow to begin.",
	"over_blocked": "No tile can move. Start a new board to keep playing.",
	"no_change": "Nothing moved that way. Try another direction.",
	"no_hint": "No direction can move. Start a new board to keep playing.",
	"unsaved": " Progress could not be saved on this device.",
	"undo": "Undid one move. The spawn is undone too.",
	"new_board": "New board. Every third changing move brings a Slop tile.",
	"over": "No tile can move. Final score %d, best %d.",
	"forecast": "Next Slop tile after %d more changing move%s",
	"bait": "Engagement Bait appeared. It never moves or merges (%d points).",
	"eject": "A Bloat slid off the edge (+%d points).",
	"bloat": "Two Slop tiles became a Bloat. It slides but never merges.",
	"merge": "Merged into the next tier (+%d points).",
	"moved": "Moved. No merge this time.",
	"confirm": "Start a new board? The current board is discarded. Your best score stays.",
	"confirm_ok": "Start over",
	"score": "Score %d",
	"best": "Best %d",
	"moves": "Moves %d",
}

var data: Dictionary = {}
var state: Dictionary = {}
var cells: Array = []
var arrow_buttons: Array = []
var column: VBoxContainer
var score_label: Label
var best_label: Label
var moves_label: Label
var forecast_label: Label
var gallery_label: Label
var status_label: Label
var over_label: Label
var board_tray: PanelContainer
var undo_button: Button
var hint_button: Button
var tell_select: OptionButton
var text_select: OptionButton
var reduce_toggle: CheckButton
var high_contrast_toggle: CheckButton
var over_panel: PanelContainer
var help_panel: PanelContainer
var confirm: ConfirmationDialog
var autoplay_started: bool = false
var framed_cell: int = -1
var _status: String = COPY["start"]
var _qa_session: bool = false
var _cursor: int = 0
var _swipe_from: Vector2 = Vector2.ZERO
var _swiping: bool = false


func _ready() -> void:
	data = Progress.load_saved(Progress.new_seed())
	state = data["game"]
	Ui.text_scale = float(int(data["text_percent"])) / 100.0
	Ui.high_contrast = bool(data["high_contrast"])
	_build_ui()
	refresh()
	var n: int = autoplay_moves(OS.get_environment("QA_AUTOPLAY"), OS.is_debug_build())
	if n > 0:
		autoplay_started = true
		qa_reset(QA_SEED)
		_autoplay(n)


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
		return COPY["bait"] % gained
	if kinds.has("eject"):
		return COPY["eject"] % gained
	if kinds.has("bloat"):
		return COPY["bloat"]
	if kinds.has("merge"):
		return COPY["merge"] % gained
	return COPY["moved"]


## Pure: how many autoplay moves the QA_AUTOPLAY value asks for. Zero unless this
## is a debug build and the value is a positive integer.
static func autoplay_moves(env_value: String, debug_build: bool) -> int:
	if not debug_build or not env_value.is_valid_int():
		return 0
	return maxi(int(env_value), 0)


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
		_say(COPY["over_blocked"])
		return false
	var result: Dictionary = Rules.apply_move(state, dir)
	if not bool(result["changed"]):
		_say(COPY["no_change"])
		_bump_board()
		return false
	var before: Array = state["board"]
	state = result["state"]
	data["game"] = state
	data["best"] = maxi(int(data["best"]), int(state["score"]))
	var tier: int = Moments.new_top_tier(before, state["board"])
	framed_cell = Moments.frame_cell(state["board"], result["events"], tier) if tier > 0 else -1
	if framed_cell < 0:
		tier = 0
	var old_gallery: int = int(data["gallery_tier"])
	data["gallery_tier"] = Gallery.raised(old_gallery, state["board"])
	var gallery_rose: bool = int(data["gallery_tier"]) > old_gallery
	# The First Slop lesson is shown once per device, on the first Slop that arrives.
	var lesson_text: String = ""
	if not bool(data["slop_taught"]):
		var slop_cell: int = Lesson.spawned_slop_cell(before, dir, state["board"])
		if slop_cell >= 0:
			data["slop_taught"] = true
			lesson_text = Lesson.message(slop_cell)
	var saved: bool = _save()
	refresh()
	var message: String = describe_events(result["events"], int(result["gained"]))
	if lesson_text != "":
		message = lesson_text
	elif gallery_rose:
		message = Gallery.new_entry_line(int(data["gallery_tier"])) + " " + message
	elif tier > 0:
		message = Moments.first_line(tier) + " " + message
	if not saved:
		message += COPY["unsaved"]
	_say(message)
	_pulse_changed(before, state["board"], Moments.merge_cells(result["events"]))
	return true


func undo_move() -> void:
	if (state["history"] as Array).is_empty():
		return
	state = Rules.undo(state)
	data["game"] = state
	framed_cell = -1
	_save()
	refresh()
	_say(COPY["undo"])


func start_new_game() -> void:
	state = Rules.new_game(Progress.new_seed())
	data["game"] = state
	framed_cell = -1
	_save()
	refresh()
	_say(COPY["new_board"])


func set_tell(index: int) -> void:
	data["tell"] = Style.TELLS[clampi(index, 0, Style.TELLS.size() - 1)]
	_save()
	refresh()


func set_reduce(on: bool) -> void:
	data["reduce_motion"] = on
	_save()


## Same path as the Text size control: stores the choice, then rebuilds the layout
## so outlines and muted text switch at once.
func set_high_contrast(on: bool) -> void:
	data["high_contrast"] = on
	_save()
	Ui.high_contrast = on
	_fill_column()
	refresh()


## Same path as the Text size control: stores the choice and rebuilds the layout.
func set_text_size(index: int) -> void:
	var percent: int = Progress.TEXT_PERCENTS[clampi(index, 0, Progress.TEXT_PERCENTS.size() - 1)]
	data["text_percent"] = percent
	_save()
	Ui.text_scale = float(percent) / 100.0
	_fill_column()
	refresh()


## Names one direction and why. Reads the board only: state, score, history and
## the save are never changed.
func show_hint() -> void:
	var hint: Dictionary = Hints.suggest(state)
	if hint.is_empty():
		_say(COPY["no_hint"])
	else:
		_say(str(hint["reason"]))


func toggle_help() -> void:
	help_panel.visible = not help_panel.visible


func refresh() -> void:
	var board: Array = state["board"]
	var tell: String = data["tell"]
	for i in range(cells.size()):
		cells[i].show_tile(board[i], tell, i, Ui.text_scale, bool(data["high_contrast"]), i == framed_cell)
	score_label.text = COPY["score"] % int(state["score"])
	best_label.text = COPY["best"] % int(data["best"])
	moves_label.text = COPY["moves"] % int(state["moves"])
	var wait: int = Rules.moves_until_slop(int(state["moves"]))
	forecast_label.text = COPY["forecast"] % [wait, "" if wait == 1 else "s"]
	gallery_label.text = Gallery.line(int(data["gallery_tier"]))
	undo_button.disabled = (state["history"] as Array).is_empty()
	over_panel.visible = bool(state["over"])
	over_label.text = COPY["over"] % [int(state["score"]), int(data["best"])]
	reduce_toggle.set_pressed_no_signal(bool(data["reduce_motion"]))
	high_contrast_toggle.set_pressed_no_signal(bool(data["high_contrast"]))
	tell_select.select(Style.tell_index(tell))
	text_select.select(maxi(Progress.TEXT_PERCENTS.find(int(data["text_percent"])), 0))
	if status_label != null:
		status_label.text = _status


func _say(message: String) -> void:
	_status = message
	if status_label != null:
		status_label.text = message


func _save() -> bool:
	if _qa_session:
		return true
	return Progress.save(data)


# ---- QA hooks (used by tools/qa_capture.gd and the iOS simulator check) -------

## Starts a fresh, deterministic run. Best score and settings are kept. The QA
## session does not write the save file, so a QA run never replaces a player's game.
func qa_reset(seed: int) -> void:
	_qa_session = true
	state = Rules.new_game(seed)
	data["game"] = state
	framed_cell = -1
	_swiping = false
	_say(COPY["new_board"])
	refresh()


func qa_set_text_scale(scale: float) -> void:
	set_text_size(Progress.TEXT_PERCENTS.find(roundi(scale * 100.0)))


## Makes n changing moves through the normal move path, stopping at game over.
func qa_play_moves(n: int) -> void:
	var made: int = 0
	while made < n and not bool(state["over"]):
		var dir: String = _next_changing_dir()
		if dir == "" or not move(dir):
			break
		made += 1


## Cycles through the four directions and returns the first that changes the board.
func _next_changing_dir() -> String:
	for k in range(Rules.DIRECTIONS.size()):
		var dir: String = Rules.DIRECTIONS[(_cursor + k) % Rules.DIRECTIONS.size()]
		if bool(Rules.apply_move(state, dir)["changed"]):
			_cursor = (_cursor + k + 1) % Rules.DIRECTIONS.size()
			return dir
	return ""


## Debug autoplay: real touch swipes over the board, one per changing move.
func _autoplay(total: int) -> void:
	await get_tree().process_frame
	var made: int = 0
	var attempts: int = 0
	while made < total and attempts < total * 4 and not bool(state["over"]):
		attempts += 1
		await get_tree().create_timer(AUTOPLAY_GAP_SEC).timeout
		var dir: String = _next_changing_dir()
		if dir == "":
			break
		var before: int = int(state["moves"])
		await _inject_swipe(dir)
		if int(state["moves"]) > before:
			made += 1
	print("QA_AUTOPLAY_DONE moves=%d" % made)
	# iOS does not route print() to the simulator log; the sim check polls this file.
	var marker := FileAccess.open("user://qa_autoplay_done.txt", FileAccess.WRITE)
	if marker != null:
		marker.store_string("moves=%d\n" % made)


## Sends one press, several drags and a release through Input, like a finger.
func _inject_swipe(dir: String) -> void:
	var xf: Transform2D = get_viewport().get_final_transform()
	var start: Vector2 = board_tray.get_global_rect().get_center()
	var travel: Vector2 = DIR_VECTORS[dir] * SWIPE_TRAVEL
	_send_touch(true, xf * start)
	await get_tree().process_frame
	for i in range(1, SWIPE_STEPS + 1):
		var step: Vector2 = travel * (float(i) / float(SWIPE_STEPS))
		_send_drag(xf * (start + step), xf.basis_xform(travel / float(SWIPE_STEPS)))
		await get_tree().process_frame
	_send_touch(false, xf * (start + travel))
	await get_tree().process_frame
	await get_tree().process_frame


func _send_touch(pressed: bool, at: Vector2) -> void:
	var touch := InputEventScreenTouch.new()
	touch.index = 0
	touch.pressed = pressed
	touch.position = at
	Input.parse_input_event(touch)


func _send_drag(at: Vector2, relative: Vector2) -> void:
	var drag := InputEventScreenDrag.new()
	drag.index = 0
	drag.position = at
	drag.relative = relative
	Input.parse_input_event(drag)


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
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 12)
	scroll.add_child(margin)
	column = VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	_fill_column()
	confirm = ConfirmationDialog.new()
	confirm.dialog_text = COPY["confirm"]
	confirm.ok_button_text = COPY["confirm_ok"]
	confirm.confirmed.connect(start_new_game)
	add_child(confirm)
	_style_confirm()


## Rebuilds the content column. Old nodes leave the tree at once and are freed
## at the end of the frame, so the scroll and its safe-area binding stay put.
func _fill_column() -> void:
	var help_open: bool = help_panel != null and help_panel.visible
	for child in column.get_children():
		column.remove_child(child)
		child.queue_free()
	cells.clear()
	arrow_buttons.clear()
	column.add_child(_header())
	column.add_child(_score_row())
	column.add_child(_board_block())
	column.add_child(_arrow_row())
	column.add_child(_action_row())
	column.add_child(_tell_row())
	column.add_child(_motion_row())
	_share_switch()
	status_label = Ui.label(_status, 17)
	status_label.custom_minimum_size = Vector2(0, roundi(2.0 * 17.0 * Ui.text_scale * 1.3))
	column.add_child(status_label)
	over_panel = _game_over_panel()
	column.add_child(over_panel)
	help_panel = _help_panel()
	help_panel.visible = help_open
	column.add_child(help_panel)
	_style_confirm()


func _style_confirm() -> void:
	if confirm == null:
		return
	confirm.get_label().add_theme_font_size_override("font_size", Ui.scaled(17))
	Ui.control_font(confirm.get_ok_button())
	Ui.control_font(confirm.get_cancel_button())


func _header() -> Control:
	return Ui.label("Made by Hand", 28)


## A row of controls. Equal-width boxes at 100% text; wraps onto more lines at
## larger text sizes so nothing runs off the screen.
func _row(gap: int = 8) -> Container:
	if Ui.text_scale > 1.0:
		var flow: HFlowContainer = HFlowContainer.new()
		flow.add_theme_constant_override("h_separation", gap)
		flow.add_theme_constant_override("v_separation", gap)
		return flow
	var box: HBoxContainer = HBoxContainer.new()
	box.add_theme_constant_override("separation", gap)
	return box


func _score_row() -> Control:
	var row: Container = _row(12)
	score_label = Ui.label("", 18)
	best_label = Ui.label("", 18)
	moves_label = Ui.label("", 18)
	for item in [score_label, best_label, moves_label]:
		item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(item)
	return row


func _board_block() -> Control:
	var block: VBoxContainer = VBoxContainer.new()
	block.add_theme_constant_override("separation", 2)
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
	forecast_label = Ui.label("", 16, Ui.INK_MUTED)
	block.add_child(forecast_label)
	gallery_label = Ui.label("", 16, Ui.INK_MUTED)
	block.add_child(gallery_label)
	return block


func _tray_style() -> StyleBoxFlat:
	var shape: StyleBoxFlat = Ui.box(Ui.TRAY, Ui.TRAY, 0, 8)
	shape.set_content_margin_all(0.0)
	return shape


func _arrow_row() -> Control:
	var row: Container = _row()
	for dir in ["left", "up", "down", "right"]:
		var item: Button = Ui.button(ARROW_LABELS[dir], move.bind(dir))
		item.accessibility_name = "Move " + str(dir)
		arrow_buttons.append(item)
		row.add_child(item)
	return row


func _action_row() -> Control:
	var row: Container = _row()
	undo_button = Ui.button("Undo", undo_move)
	undo_button.accessibility_name = "Undo last move"
	row.add_child(undo_button)
	hint_button = Ui.button("Hint", show_hint)
	hint_button.accessibility_name = "Hint: suggest a direction"
	row.add_child(hint_button)
	var restart: Button = Ui.button("Restart", _ask_restart)
	restart.accessibility_name = "Restart board"
	row.add_child(restart)
	var help: Button = Ui.button("Help", toggle_help)
	help.accessibility_name = "How to play"
	row.add_child(help)
	return row


## Row A: the tell and text size dropdowns. Both expand to share the row.
func _tell_row() -> Control:
	var row: Container = _row()
	tell_select = OptionButton.new()
	for i in range(TELL_CHOICES.size()):
		tell_select.add_item(TELL_CHOICES[i], i)
	tell_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	tell_select.accessibility_name = "Tell strength"
	Ui.dropdown(tell_select)
	tell_select.item_selected.connect(set_tell)
	row.add_child(tell_select)
	text_select = OptionButton.new()
	for i in range(TEXT_CHOICES.size()):
		text_select.add_item(TEXT_CHOICES[i], i)
	text_select.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_select.accessibility_name = "Text size"
	Ui.dropdown(text_select)
	text_select.item_selected.connect(set_text_size)
	row.add_child(text_select)
	return row


## Row B: the reduce motion and high contrast switches.
func _motion_row() -> Control:
	var row: Container = _row()
	reduce_toggle = _switch("Reduce motion", set_reduce)
	row.add_child(reduce_toggle)
	high_contrast_toggle = _switch("High contrast", set_high_contrast)
	row.add_child(high_contrast_toggle)
	return row


## Row C: the usage statistics switch, on its own row because its label is long.
## Added only in builds with telemetry config.
func _share_switch() -> void:
	var item := Telemetry.switch_in(column) as CheckButton
	if item == null:
		return
	item.custom_minimum_size = Vector2(0, 52)
	Ui.control_font(item, 17)
	Ui.frame_toggle(item)


func _switch(title: String, cb: Callable) -> CheckButton:
	var item: CheckButton = CheckButton.new()
	item.text = title
	item.accessibility_name = title
	item.custom_minimum_size = Vector2(0, 52)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Ui.control_font(item, 17)
	Ui.frame_toggle(item)
	item.toggled.connect(cb)
	return item


func _game_over_panel() -> PanelContainer:
	var panel: PanelContainer = PanelContainer.new()
	var shape: StyleBoxFlat = Ui.box(Ui.CARD, Ui.EDGE, 2, 16)
	shape.set_content_margin_all(12.0)
	panel.add_theme_stylebox_override("panel", shape)
	panel.visible = false
	var stack: VBoxContainer = VBoxContainer.new()
	stack.add_theme_constant_override("separation", 10)
	panel.add_child(stack)
	over_label = Ui.label("", 18)
	stack.add_child(over_label)
	stack.add_child(Ui.button("New board", start_new_game, true))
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

## The board owns its gestures: once a touch or drag starts on the tray it is
## accepted here, so the page's ScrollContainer never scrolls from a board swipe.
func _on_board_input(event: InputEvent) -> void:
	var touch := event as InputEventScreenTouch
	var drag := event as InputEventScreenDrag
	var click := event as InputEventMouseButton
	var motion := event as InputEventMouseMotion
	if touch != null:
		_swipe_event(touch.pressed, touch.position)
	elif click != null and click.button_index == MOUSE_BUTTON_LEFT:
		_swipe_event(click.pressed, click.position)
	elif drag == null and not (motion != null and _swiping):
		return
	accept_event()
	get_viewport().set_input_as_handled()


func _swipe_event(pressed: bool, at: Vector2) -> void:
	if pressed:
		_swipe_from = at
		_swiping = true
	elif _swiping:
		_swiping = false
		var dir: String = swipe_direction(at - _swipe_from)
		if dir != "":
			move(dir)


## Short pop on every tile whose content changed. Merged cells pop a little
## harder and longer. Skipped under reduce motion.
func _pulse_changed(before: Array, after: Array, merged: Array = []) -> void:
	if bool(data["reduce_motion"]):
		return
	for i in range(cells.size()):
		if after[i] == null or Rules.same_tile(before[i], after[i]):
			continue
		var view: Control = cells[i]
		var is_merge: bool = merged.has(i)
		var start: float = MERGE_PULSE_FROM if is_merge else PULSE_FROM
		var span: float = MERGE_PULSE_SEC if is_merge else PULSE_SEC
		view.pivot_offset = view.size * 0.5
		view.scale = Vector2(start, start)
		var tw: Tween = view.create_tween()
		tw.tween_property(view, "scale", Vector2.ONE, span).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)


## Dims the tray briefly when a press changes nothing. Skipped under reduce motion.
func _bump_board() -> void:
	if bool(data["reduce_motion"]):
		return
	board_tray.modulate = Color(0.9, 0.9, 0.9)
	var tw: Tween = board_tray.create_tween()
	tw.tween_property(board_tray, "modulate", Color.WHITE, 0.14).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
