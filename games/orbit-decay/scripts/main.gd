extends Control
## Orbit Decay screen: layout, input, animation and persistence. Every rule lives in rules.gd.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const SPIN_SECONDS: float = 0.16
const MARK_SECONDS: float = 0.6
const AUTOPLAY_DELAY: float = 0.3
const AUTOPLAY_CAP: int = 500
const AUTOPLAY_FILE: String = "user://qa_autoplay_done.txt"
const QA_SEED: int = 20261129
const BG: Color = Color("#0B1020")
const SURFACE_ALT: Color = Color("#22305A")
const INK: Color = Color("#EEF3FF")
const INK_MUTED: Color = Color("#B9C6E3")
const ACCENT: Color = Color("#7FD8E8")
const ACCENT_INK: Color = Color("#0B1020")
const EDGE: Color = Color("#3E5285")
const FOCUS: Color = Color("#FFD166")
const RING_NAMES: Array = ["low", "middle", "high"]
const HOW_LINES: Array = [
	"Orbit Decay is a turn-based merge puzzle around a planet. Nothing moves unless you move.",
	"Orbit left and Orbit right turn the rings counter-clockwise or clockwise. The low ring turns two sectors, the middle ring one, and the high ring never turns.",
	"If every slot is taken, turning the rings burns 1 fuel. Each merge gives 1 back.",
	"Thrust out moves every piece one step outward along its sector. Thrust in moves them inward. Equal tiers that meet merge into the next tier, once per move.",
	"Kessler collision: when a tier 4 or higher piece slides and then hits a different tier 4 or higher piece, both shatter into Debris and two more Debris appear.",
	"Debris drifts one sector clockwise after each move. It destroys tier 1 and 2 pieces and is blocked by anything else.",
	"Laser Broom: while Debris exists, some launches are brooms. A broom that slides into Debris clears all Debris in that ring and is used up.",
	"Each move adds one launch to the lowest empty ring: CubeSat (tier 1) most of the time, MicroSat (tier 2) sometimes.",
	"The orbit locks only when the board is full and no thrust would change it at any ring alignment you can reach by turning. Undo is unlimited. Restart asks first.",
	"Tier shapes: 1 circle, 2 triangle, 3 square, 4 diamond, 5 pentagon, 6 hexagon, 7 ring, 8 star. Debris is an X. A broom is a bar with a dot.",
	"Tier names: 1 CubeSat, 2 MicroSat, 3 Relay, 4 Telescope, 5 Station, 6 Depot, 7 Lunar Gate, 8 Deep Gate.",
	"Controls: swipe across the board (40 px or more), the four buttons, or arrow keys and W A S D. Left and Right orbit; Up thrusts out; Down thrusts in.",
	"Suggest names the move that merges most right now. It never moves for you.",
	"Tap any ring cell to read what it holds. Text size (100%, 125% or 150%), Reduce motion and High contrast sit under the buttons. Nothing here is timed. The game sends anonymous usage statistics; the switch for it sits there too.",
]
const MSG_NEW: String = "New orbit. Two launches are in place."
const MSG_REFUSED: String = "That direction changes nothing. Try an orbit or a thrust."
const MSG_UNDO: String = "Undid one move. The rings and launches are restored exactly."
const MSG_NO_SAVE: String = "Progress could not be saved on this device."
const MSG_OVER: String = "The board is full and no thrust can change it at any ring alignment. Undo can take you back one step at a time."
const MSG_RESTART: String = "Start a new orbit? The current board and its undo history will be lost."
const MSG_SUGGEST_MERGE: String = "Suggestion: %s merges for +%d."
const MSG_SUGGEST_NONE: String = "Suggestion: no move merges now. %s still changes the board."
const MSG_SUGGEST_NOTHING: String = "No move changes the board."
const MSG_RECOVERED: String = "Your saved orbit could not be read, so a new one has begun."

var state: Dictionary = {}
var best: int = 0
var reduce_motion: bool = false
var high_contrast: bool = false
var text_scale: float = 1.0
var undo_stack: Array = []
var board: BoardView
var page_scroll: ScrollContainer
var score_label: Label
var debris_label: Label
var fuel_label: Label
var left_button: Button
var right_button: Button
const MSG_OUT_OF_FUEL: String = "Orbit jammed, out of fuel: only thrust works."
var status_label: Label
var undo_button: Button
var size_button: Button
var reduce_check: CheckButton
var contrast_check: CheckButton
var how_overlay: Control
var over_overlay: Control
var over_score: Label
var confirm: ConfirmationDialog
var spin_tween: Tween
var mark_tween: Tween
## Every sized control with its base size in px at 100% text: [control, base_px].
var _sized: Array = []
## Button rows: [GridContainer, columns at 100%, columns at larger text].
var _rows: Array = []


func _ready() -> void:
	var saved: Dictionary = Progress.load_saved()
	state = saved["game"]
	best = int(saved["best"])
	reduce_motion = bool(saved["reduce_motion"])
	high_contrast = bool(saved["high_contrast"])
	text_scale = float(saved["text_scale"])
	_build_ui()
	_refresh()
	if bool(saved.get("recovered", false)):
		status_label.text = MSG_RECOVERED
		_persist()
	if bool(state["over"]):
		_show_over()
	var moves: int = autoplay_moves(OS.get_environment("QA_AUTOPLAY"), OS.is_debug_build())
	if moves > 0:
		_run_autoplay(moves)


## Debug-only autoplay count from the QA_AUTOPLAY value: a positive integer, else 0 (inert).
static func autoplay_moves(env_value: String, debug_build: bool) -> int:
	if not debug_build or not env_value.is_valid_int():
		return 0
	return clampi(env_value.to_int(), 0, AUTOPLAY_CAP)


## Scales a base size (px at 100%) by the current text size.
func _px(base: int) -> int:
	return roundi(float(base) * text_scale)


func _size_node(item: Control, base_px: int) -> void:
	_sized.append([item, base_px])
	item.add_theme_font_size_override("font_size", _px(base_px))


func _apply_text_scale() -> void:
	if theme != null:
		theme.default_font_size = _px(16)
	for entry in _rows:
		var row: GridContainer = entry[0]
		row.columns = int(entry[1]) if text_scale <= 1.0 else int(entry[2])
	for entry in _sized:
		var item: Control = entry[0]
		if is_instance_valid(item):
			item.add_theme_font_size_override("font_size", _px(int(entry[1])))


func _build_ui() -> void:
	theme = Theme.new()
	theme.default_font_size = _px(16)
	var backdrop := ColorRect.new()
	backdrop.color = BG
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	page_scroll = ScrollContainer.new()
	add_child(page_scroll)
	page_scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(page_scroll)
	page_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	page_scroll.add_child(margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 16], ["margin_bottom", 16]]:
		margin.add_theme_constant_override(kv[0], kv[1])
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	margin.add_child(column)
	_build_header(column)
	_build_controls(column)
	_build_how_overlay()
	_build_over_overlay()
	_apply_text_scale()
	confirm = ConfirmationDialog.new()
	confirm.title = "Restart orbit?"
	confirm.dialog_text = MSG_RESTART
	confirm.get_ok_button().text = "Restart"
	_size_node(confirm.get_label(), 16)
	_size_node(confirm.get_ok_button(), 16)
	_size_node(confirm.get_cancel_button(), 16)
	confirm.confirmed.connect(_new_game)
	add_child(confirm)
	_apply_contrast()


func _build_header(column: VBoxContainer) -> void:
	column.add_child(_label("ORBIT DECAY / MERGE LAB", 16, ACCENT))
	var stats := HBoxContainer.new()
	score_label = _label("", 16, INK)
	score_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(score_label)
	debris_label = _label("", 16, INK_MUTED)
	debris_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	stats.add_child(debris_label)
	fuel_label = _label("", 16, INK_MUTED)
	fuel_label.autowrap_mode = TextServer.AUTOWRAP_OFF
	stats.add_child(fuel_label)
	column.add_child(stats)
	board = BoardView.new()
	var center := CenterContainer.new()
	column.add_child(center)
	center.add_child(board)
	board.swipe_requested.connect(_move)
	board.cell_tapped.connect(_inspect)


func _build_controls(column: VBoxContainer) -> void:
	status_label = _label("", 16, INK)
	status_label.custom_minimum_size = Vector2(0.0, 48.0)
	column.add_child(status_label)
	left_button = _button("Orbit left", _move.bind("left"), false, "Orbit left: turn the rings counter-clockwise")
	right_button = _button("Orbit right", _move.bind("right"), false, "Orbit right: turn the rings clockwise")
	column.add_child(_row([left_button, right_button], 2))
	column.add_child(_row([
		_button("Thrust out", _move.bind("up"), false, "Thrust out: move pieces outward"),
		_button("Thrust in", _move.bind("down"), false, "Thrust in: move pieces inward"),
	], 2))
	undo_button = _button("Undo", _undo, false, "Undo last move")
	column.add_child(_row([
		undo_button,
		_button("Suggest", _suggest, false, "Suggest a move"),
		_button("Restart", _ask_restart, false, "Restart orbit"),
	], 2))
	var how_button: Button = _button("How to play", _show_how, false, "Open how to play")
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.accessibility_name = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0.0, 48.0)
	reduce_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	reduce_check.add_theme_color_override("font_color", INK)
	reduce_check.button_pressed = reduce_motion
	reduce_check.toggled.connect(_on_reduce_toggled)
	_size_node(reduce_check, 16)
	contrast_check = CheckButton.new()
	contrast_check.text = "High contrast"
	contrast_check.accessibility_name = "High contrast"
	contrast_check.custom_minimum_size = Vector2(0.0, 48.0)
	contrast_check.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	contrast_check.add_theme_color_override("font_color", INK)
	contrast_check.button_pressed = high_contrast
	contrast_check.toggled.connect(_on_contrast_toggled)
	_size_node(contrast_check, 16)
	size_button = _button("", _cycle_text_size)
	_update_size_button()
	column.add_child(_row([how_button, size_button], 1))
	column.add_child(_row([reduce_check, contrast_check], 1))
	# Usage statistics switch on a full-width row of its own: its label is too long for half a row.
	var share := Telemetry.switch_in(column)
	if share != null:
		share.custom_minimum_size.y = 48.0
		share.add_theme_color_override("font_color", INK)
		_size_node(share, 16)


func _label(value: String, base_px: int, color: Color) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_color_override("font_color", color)
	_size_node(item, base_px)
	return item


func _style(item: Button, bg: Color, ink: Color, primary: bool) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = ACCENT if primary else EDGE
	shape.set_border_width_all(2 if primary else 1)
	shape.set_corner_radius_all(12)
	shape.shadow_color = Color(0.0, 0.0, 0.0, 0.35)
	shape.shadow_size = 4
	shape.shadow_offset = Vector2(0.0, 2.0)
	var hover := shape.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.08)
	var pressed := shape.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	pressed.shadow_size = 1
	pressed.shadow_offset = Vector2(0.0, 1.0)
	item.add_theme_stylebox_override("normal", shape)
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", pressed)
	item.add_theme_stylebox_override("disabled", shape)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = FOCUS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	item.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color"]:
		item.add_theme_color_override(mode, ink)


func _button(title: String, cb: Callable, primary: bool = false, access: String = "") -> Button:
	var button := Button.new()
	button.text = title
	button.accessibility_name = access if access != "" else title
	button.custom_minimum_size = Vector2(0.0, 52.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_size_node(button, 16)
	_style(button, ACCENT if primary else SURFACE_ALT, ACCENT_INK if primary else INK, primary)
	button.pressed.connect(cb)
	return button


## A row of controls: one row of equal cells at 100% text, fewer columns at larger text.
func _row(items: Array, larger_text_columns: int) -> GridContainer:
	var row := GridContainer.new()
	row.columns = items.size()
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	for item in items:
		row.add_child(item)
	_rows.append([row, items.size(), larger_text_columns])
	return row


func _overlay() -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.visible = false
	var shade := ColorRect.new()
	shade.color = BG  # fully opaque: the game must not show through panel text
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.add_child(shade)
	add_child(layer)
	return layer


func _build_how_overlay() -> void:
	how_overlay = _overlay()
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 24], ["margin_bottom", 24]]:
		margin.add_theme_constant_override(kv[0], kv[1])
	how_overlay.add_child(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 10)
	margin.add_child(column)
	column.add_child(_label("How to play", 24, ACCENT))
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	for line in HOW_LINES:
		body.add_child(_label(line, 16, INK))
	column.add_child(_button("Back to orbit", _hide_how, false, "Close how to play"))


func _build_over_overlay() -> void:
	over_overlay = _overlay()
	var center := CenterContainer.new()
	center.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	over_overlay.add_child(center)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 14)
	column.custom_minimum_size = Vector2(366.0, 0.0)
	center.add_child(column)
	column.add_child(_label("Orbit locked", 28, ACCENT))
	column.add_child(_label(MSG_OVER, 16, INK))
	over_score = _label("", 20, INK)
	column.add_child(over_score)
	column.add_child(_button("Start new orbit", _new_game, true))
	column.add_child(_button("Undo", _undo))


func _move(dir: String) -> void:
	if bool(state["over"]) or how_overlay.visible:
		return
	if (dir == "left" or dir == "right") and Rules.rotation_blocked(state):
		status_label.text = MSG_OUT_OF_FUEL
		return
	var next: Dictionary = Rules.apply_move(state, dir)
	if not bool(next["last_changed"]):
		status_label.text = MSG_REFUSED
		return
	_clear_mark()
	undo_stack.append(state)
	var before_cells: Array = state["cells"]
	state = next
	_animate(dir)
	_refresh()
	status_label.text = MSG_OUT_OF_FUEL if Rules.rotation_blocked(state) else _describe(dir)
	var peak: Dictionary = Rules.new_peak(before_cells, state["cells"])
	if not peak.is_empty():
		status_label.text += " First %s this orbit." % Rules.tier_name(int(peak["tier"]))
		_mark(int(peak["index"]))
	if not _persist():
		status_label.text += " " + MSG_NO_SAVE
	if bool(state["over"]):
		_show_over()


## Outlines the cell holding a new first-of-tier. Reduce motion holds the outline at full strength
## until the next changing move; otherwise it fades once over MARK_SECONDS.
func _mark(index: int) -> void:
	if mark_tween != null and mark_tween.is_valid():
		mark_tween.kill()
	board.set_mark(index, 1.0)
	if reduce_motion:
		return
	mark_tween = create_tween()
	mark_tween.tween_method(func(v: float) -> void: board.set_mark(index, v), 1.0, 0.0, MARK_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _clear_mark() -> void:
	if mark_tween != null and mark_tween.is_valid():
		mark_tween.kill()
	board.set_mark(-1, 0.0)


## Names the best move in words only. Never changes the state, the undo history or the save.
func _suggest() -> void:
	if bool(state["over"]) or how_overlay.visible:
		return
	var hint: Dictionary = Rules.suggest(state)
	if hint.is_empty():
		status_label.text = MSG_SUGGEST_NOTHING
	elif int(hint["gain"]) > 0:
		status_label.text = MSG_SUGGEST_MERGE % [_move_name(String(hint["dir"])), int(hint["gain"])]
	else:
		status_label.text = MSG_SUGGEST_NONE % _move_name(String(hint["dir"]))


static func _move_name(dir: String) -> String:
	match dir:
		"left":
			return "Orbit left"
		"right":
			return "Orbit right"
		"up":
			return "Thrust out"
		_:
			return "Thrust in"


func _describe(dir: String) -> String:
	var parts := PackedStringArray()
	match dir:
		"left":
			parts.append("Orbit turned counter-clockwise.")
		"right":
			parts.append("Orbit turned clockwise.")
		"up":
			parts.append("Thrust out.")
		_:
			parts.append("Thrust in.")
	if int(state["last_kessler"]) > 0:
		parts.append("Kessler collision: both pieces shattered into debris.")
	if int(state["last_broom"]) > 0:
		parts.append("Laser Broom cleared the debris in its ring.")
	return " ".join(parts)


## Turns the rings from their old positions to the new ones; the drawn board is the new state.
func _animate(dir: String) -> void:
	if spin_tween != null and spin_tween.is_valid():
		spin_tween.kill()
	var sign_dir: int = 0
	if dir == "left":
		sign_dir = -1
	elif dir == "right":
		sign_dir = 1
	var base: Array = [0.0, 0.0, 0.0]
	for ring in 3:
		base[ring] = -float(sign_dir * int(Rules.SPEEDS[ring])) * TAU / 8.0
	if sign_dir == 0 or reduce_motion:
		board.set_turn(base, 0.0)
		return
	board.set_turn(base, 1.0)
	spin_tween = create_tween()
	spin_tween.tween_method(board.set_progress, 1.0, 0.0, SPIN_SECONDS).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)


func _refresh() -> void:
	best = maxi(best, int(state["score"]))
	board.set_cells(state["cells"])
	score_label.text = "Score %d   Best %d" % [int(state["score"]), best]
	debris_label.text = "Debris %d" % Rules.debris_count(state)
	undo_button.disabled = undo_stack.is_empty()
	var blocked: bool = Rules.rotation_blocked(state)
	var fuel_note: String = ", costs 1 fuel, fuel %d of %d" % [int(state["fuel"]), Rules.FUEL_MAX] if Rules.is_full(state["cells"]) else ""
	fuel_label.text = "Fuel %d/%d" % [int(state["fuel"]), Rules.FUEL_MAX]
	left_button.disabled = blocked
	right_button.disabled = blocked
	left_button.accessibility_name = "Orbit left: disabled, out of fuel" if blocked else "Orbit left: turn the rings counter-clockwise" + fuel_note
	right_button.accessibility_name = "Orbit right: disabled, out of fuel" if blocked else "Orbit right: turn the rings clockwise" + fuel_note
	over_overlay.visible = bool(state["over"])


func _persist() -> bool:
	best = maxi(best, int(state["score"]))
	return Progress.save({"version": Progress.VERSION, "best": best,
		"reduce_motion": reduce_motion, "high_contrast": high_contrast,
		"text_scale": text_scale, "game": state})


func _undo() -> void:
	if undo_stack.is_empty():
		return
	_clear_mark()
	state = undo_stack.pop_back()
	board.set_turn([0.0, 0.0, 0.0], 0.0)
	_refresh()
	status_label.text = MSG_UNDO
	_persist()


func _ask_restart() -> void:
	confirm.popup_centered(Vector2i(360, 200))


func _new_game() -> void:
	_start_game(Rules.new_game(randi() & Rules.SEED_MASK))


## Replaces the board with a fresh game. Best score and settings are kept, as in a normal new orbit.
func _start_game(next: Dictionary) -> void:
	_clear_mark()
	state = next
	undo_stack.clear()
	board.set_turn([0.0, 0.0, 0.0], 0.0)
	_refresh()
	status_label.text = MSG_NEW
	_persist()


func _show_over() -> void:
	over_score.text = "Final score %d   Best %d" % [int(state["score"]), best]
	over_overlay.visible = true


func _show_how() -> void:
	how_overlay.visible = true


func _hide_how() -> void:
	how_overlay.visible = false


func _on_reduce_toggled(on: bool) -> void:
	reduce_motion = on
	_persist()


func _on_contrast_toggled(on: bool) -> void:
	high_contrast = on
	_apply_contrast()
	_persist()


## Applies High contrast to the board and to the two stat labels that would otherwise be muted.
func _apply_contrast() -> void:
	if board == null:
		return
	board.set_high_contrast(high_contrast)
	var stat_ink: Color = INK if high_contrast else INK_MUTED
	debris_label.add_theme_color_override("font_color", stat_ink)
	fuel_label.add_theme_color_override("font_color", stat_ink)


func _cycle_text_size() -> void:
	var at: int = Progress.TEXT_SCALES.find(text_scale)
	_set_text_scale(float(Progress.TEXT_SCALES[(at + 1) % Progress.TEXT_SCALES.size()]))


## The one path for text size: the Text size button and the QA hook both come through here.
func _set_text_scale(value: float) -> void:
	text_scale = Progress.valid_text_scale(value)
	_apply_text_scale()
	_update_size_button()
	_persist()


func _update_size_button() -> void:
	if size_button == null:
		return
	var percent: int = roundi(text_scale * 100.0)
	size_button.text = "Text size %d%%" % percent
	size_button.accessibility_name = "Text size %d percent. Tap to change." % percent


func _inspect(index: int) -> void:
	if index < 0 or index >= state["cells"].size():
		return
	var code: int = int(state["cells"][index])
	var where: String = "%s ring, sector %d" % [RING_NAMES[index / 8].capitalize(), index % 8 + 1]
	if code >= 1:
		status_label.text = "%s: %s, tier %d, worth %d." % [where, Rules.tier_name(code), code, Rules.tile_value(code)]
	elif code == Rules.DEBRIS:
		status_label.text = "%s: debris. It drifts clockwise and cannot merge." % where
	elif code == Rules.BROOM:
		status_label.text = "%s: a laser broom. Sliding it into debris clears that ring." % where
	else:
		status_label.text = "%s: empty." % where


func _input(event: InputEvent) -> void:
	var key := event as InputEventKey
	if key == null or not key.pressed or key.echo:
		return
	if how_overlay.visible or over_overlay.visible or confirm.visible:
		return
	var dir: String = ""
	match key.keycode:
		KEY_LEFT, KEY_A:
			dir = "left"
		KEY_RIGHT, KEY_D:
			dir = "right"
		KEY_UP, KEY_W:
			dir = "up"
		KEY_DOWN, KEY_S:
			dir = "down"
	if dir.is_empty():
		return
	get_viewport().set_input_as_handled()
	_move(dir)


## QA hook: a fresh deterministic run (same path as a new orbit; best and settings are kept).
func qa_reset(seed_value: int) -> void:
	_start_game(Rules.new_game(seed_value & Rules.SEED_MASK))


## QA hook: the same path as the Text size button.
func qa_set_text_scale(scale: float) -> void:
	_set_text_scale(scale)


## QA hook: n changing moves through the normal move path. Stops early at game over.
func qa_play_moves(n: int) -> void:
	var made: int = 0
	var cursor: int = 0
	var tries: int = 0
	while made < n and not bool(state["over"]) and tries < n * 16:
		tries += 1
		var dir: String = Rules.DIRS[cursor % Rules.DIRS.size()]
		cursor += 1
		if bool(Rules.preview(state["cells"], dir)["changed"]):
			_move(dir)
			made += 1


## Debug autoplay: qa_reset, then exactly N changing swipes injected as real touch events over
## the board. When a run ends early, a new run starts from QA_SEED + runs so far.
func _run_autoplay(wanted: int) -> void:
	if FileAccess.file_exists(AUTOPLAY_FILE):
		DirAccess.remove_absolute(ProjectSettings.globalize_path(AUTOPLAY_FILE))
	var runs: int = 0
	qa_reset(QA_SEED)
	await get_tree().create_timer(AUTOPLAY_DELAY).timeout
	var made: int = 0
	var cursor: int = 0
	var tries: int = 0
	while made < wanted and tries < wanted * 16:
		if bool(state["over"]):
			runs += 1
			qa_reset(QA_SEED + runs)
			await get_tree().create_timer(AUTOPLAY_DELAY).timeout
		tries += 1
		var dir: String = Rules.DIRS[cursor % Rules.DIRS.size()]
		cursor += 1
		if not bool(Rules.preview(state["cells"], dir)["changed"]):
			continue
		var before: int = int(state["moves"])
		await _inject_swipe(dir)
		if int(state["moves"]) == before + 1:
			made += 1
		await get_tree().create_timer(AUTOPLAY_DELAY).timeout
	print("QA_AUTOPLAY_DONE moves=%d" % made)
	var file := FileAccess.open(AUTOPLAY_FILE, FileAccess.WRITE)
	if file != null:
		file.store_string("moves=%d\n" % made)
		file.close()


func _inject_swipe(dir: String) -> void:
	var center: Vector2 = get_viewport().get_final_transform() * board.get_global_rect().get_center()
	for ev in BoardView.swipe_events(center, BoardView.swipe_vector(dir), 4):
		Input.parse_input_event(ev)
		await get_tree().process_frame
