extends Control
## Orbit Decay screen: layout, input, animation and persistence. Every rule lives in rules.gd.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const BoardView = preload("res://scripts/board_view.gd")

const SPIN_SECONDS: float = 0.16
const BG: Color = Color("#0B1020")
const SURFACE: Color = Color("#16213A")
const SURFACE_ALT: Color = Color("#22305A")
const INK: Color = Color("#EEF3FF")
const INK_MUTED: Color = Color("#B9C6E3")
const ACCENT: Color = Color("#7FD8E8")
const ACCENT_INK: Color = Color("#0B1020")
const EDGE: Color = Color("#3E5285")
const FOCUS: Color = Color("#FFD166")
const ALERT: Color = Color("#FF9E8A")
const RING_NAMES: Array = ["low", "middle", "high"]
const HOW_LINES: Array = [
	"Orbit Decay is a turn-based merge puzzle around a planet. Nothing moves unless you move.",
	"Orbit ◀ and Orbit ▶ turn the rings clockwise or counter-clockwise. The low ring turns two sectors, the middle ring one, and the high ring never turns.",
	"Thrust out ▲ moves every piece one step outward along its sector. Thrust in ▼ moves them inward. Equal tiers that meet merge into the next tier, once per move.",
	"Kessler collision: when a tier 4 or higher piece slides and then hits a different tier 4 or higher piece, both shatter into Debris and two more Debris appear.",
	"Debris drifts one sector clockwise after each move. It destroys tier 1 and 2 pieces and is blocked by anything else.",
	"Laser Broom: while Debris exists, some launches are brooms. A broom that slides into Debris clears all Debris in that ring and is used up.",
	"Each move adds one launch to the lowest empty ring: CubeSat (tier 1) most of the time, MicroSat (tier 2) sometimes.",
	"The orbit locks only when the board is full and no thrust would change it at any ring alignment you can reach by turning. Undo is unlimited. Restart asks first.",
	"Tier shapes: 1 circle, 2 triangle, 3 square, 4 diamond, 5 pentagon, 6 hexagon, 7 ring, 8 star. Debris is an X. A broom is a bar with a dot.",
	"Tier names: 1 CubeSat, 2 MicroSat, 3 Relay, 4 Telescope, 5 Station, 6 Depot, 7 Lunar Gate, 8 Deep Gate.",
	"Controls: swipe on the planet (40 px or more), the four buttons, or arrow keys and W A S D. Left and Right orbit; Up thrusts out; Down thrusts in.",
	"Tap any ring cell to read what it holds. Nothing here is timed, and nothing is sent anywhere.",
]

var state: Dictionary = {}
var best: int = 0
var reduce_motion: bool = false
var undo_stack: Array = []
var board: BoardView
var score_label: Label
var debris_label: Label
var status_label: Label
var undo_button: Button
var reduce_check: CheckButton
var how_overlay: Control
var over_overlay: Control
var over_score: Label
var confirm: ConfirmationDialog
var spin_tween: Tween


func _ready() -> void:
	var saved: Dictionary = Progress.load_saved()
	state = saved["game"]
	best = int(saved["best"])
	reduce_motion = bool(saved["reduce_motion"])
	_build_ui()
	_refresh()
	if bool(state["over"]):
		_show_over()


## Text face with a symbol fallback: Godot's default font has no arrow or triangle glyphs.
func _theme() -> Theme:
	var symbols := SystemFont.new()
	symbols.font_names = PackedStringArray(["Apple Symbols", "Arial Unicode MS"])
	var text := SystemFont.new()
	text.font_names = PackedStringArray(["Helvetica Neue", "Arial"])
	text.fallbacks = [symbols]
	var theme := Theme.new()
	theme.default_font = text
	return theme


func _build_ui() -> void:
	theme = _theme()
	var backdrop := ColorRect.new()
	backdrop.color = BG
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(backdrop)
	backdrop.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	scroll.add_child(margin)
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for kv in [["margin_left", 16], ["margin_right", 16], ["margin_top", 16], ["margin_bottom", 24]]:
		margin.add_theme_constant_override(kv[0], kv[1])
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	column.add_child(_label("ORBIT DECAY / MERGE LAB", 16, ACCENT))
	column.add_child(_label("Turn the rings. Thrust the pieces.", 24, INK))
	var stats := HBoxContainer.new()
	score_label = _label("", 16, INK)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	stats.add_child(score_label)
	debris_label = _label("", 16, INK_MUTED)
	stats.add_child(debris_label)
	column.add_child(stats)
	board = BoardView.new()
	var center := CenterContainer.new()
	column.add_child(center)
	center.add_child(board)
	board.swipe_requested.connect(_move)
	board.cell_tapped.connect(_inspect)
	status_label = _label("", 16, INK)
	status_label.custom_minimum_size = Vector2(0.0, 48.0)
	column.add_child(status_label)
	column.add_child(_row([
		_button("Orbit ◀", _move.bind("left")),
		_button("Orbit ▶", _move.bind("right")),
	]))
	column.add_child(_row([
		_button("Thrust out ▲", _move.bind("up")),
		_button("Thrust in ▼", _move.bind("down")),
	]))
	undo_button = _button("Undo", _undo)
	column.add_child(_row([
		undo_button,
		_button("Restart", _ask_restart),
		_button("How to play", _show_how),
	]))
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0.0, 48.0)
	reduce_check.add_theme_font_size_override("font_size", 16)
	reduce_check.add_theme_color_override("font_color", INK)
	reduce_check.button_pressed = reduce_motion
	reduce_check.toggled.connect(_on_reduce_toggled)
	column.add_child(reduce_check)
	_build_how_overlay()
	_build_over_overlay()
	confirm = ConfirmationDialog.new()
	confirm.title = "Restart orbit?"
	confirm.dialog_text = "Start a new orbit? The current board and its undo history will be lost."
	confirm.get_ok_button().text = "Restart"
	confirm.confirmed.connect(_new_game)
	add_child(confirm)


func _label(value: String, px: int, color: Color) -> Label:
	var item := Label.new()
	item.text = value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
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


func _button(title: String, cb: Callable, primary: bool = false) -> Button:
	var button := Button.new()
	button.text = title
	button.accessibility_name = title
	button.custom_minimum_size = Vector2(0.0, 52.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", 16)
	_style(button, ACCENT if primary else SURFACE_ALT, ACCENT_INK if primary else INK, primary)
	button.pressed.connect(cb)
	return button


func _row(items: Array) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	for item in items:
		row.add_child(item)
	return row


func _overlay() -> Control:
	var layer := Control.new()
	layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer.mouse_filter = Control.MOUSE_FILTER_STOP
	layer.visible = false
	var shade := ColorRect.new()
	shade.color = Color(BG.r, BG.g, BG.b, 0.97)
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
	column.add_child(_button("Back to orbit", _hide_how))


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
	column.add_child(_label("The board is full and no thrust can change it at any ring alignment. Undo can take you back one step at a time.", 16, INK))
	over_score = _label("", 20, INK)
	column.add_child(over_score)
	column.add_child(_button("Start new orbit", _new_game, true))
	column.add_child(_button("Undo", _undo))


func _move(dir: String) -> void:
	if bool(state["over"]) or how_overlay.visible:
		return
	var next: Dictionary = Rules.apply_move(state, dir)
	if not bool(next["last_changed"]):
		status_label.text = "That direction changes nothing. Try an orbit or a thrust."
		return
	undo_stack.append(state)
	state = next
	_animate(dir)
	_refresh()
	status_label.text = _describe(dir)
	if not _persist():
		status_label.text += " Progress could not be saved on this device."
	if bool(state["over"]):
		_show_over()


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
	over_overlay.visible = bool(state["over"])


func _persist() -> bool:
	best = maxi(best, int(state["score"]))
	return Progress.save({"version": Progress.VERSION, "best": best,
		"reduce_motion": reduce_motion, "game": state})


func _undo() -> void:
	if undo_stack.is_empty():
		return
	state = undo_stack.pop_back()
	board.set_turn([0.0, 0.0, 0.0], 0.0)
	_refresh()
	status_label.text = "Undid one move. The rings and launches are restored exactly."
	_persist()


func _ask_restart() -> void:
	confirm.popup_centered(Vector2i(360, 200))


func _new_game() -> void:
	state = Rules.new_game(randi() & Rules.SEED_MASK)
	undo_stack.clear()
	board.set_turn([0.0, 0.0, 0.0], 0.0)
	_refresh()
	status_label.text = "New orbit. Two launches are in place."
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


func _inspect(index: int) -> void:
	if index < 0 or index >= state["cells"].size():
		return
	var code: int = int(state["cells"][index])
	var where: String = "%s ring, sector %d" % [RING_NAMES[index / 8], index % 8 + 1]
	if code >= 1:
		status_label.text = "%s: %s, tier %d, worth %d." % [where.capitalize(), Rules.tier_name(code), code, Rules.tile_value(code)]
	elif code == Rules.DEBRIS:
		status_label.text = "%s: debris. It drifts clockwise and cannot merge." % where.capitalize()
	elif code == Rules.BROOM:
		status_label.text = "%s: a laser broom. Sliding it into debris clears that ring." % where.capitalize()
	else:
		status_label.text = "%s: empty." % where.capitalize()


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
