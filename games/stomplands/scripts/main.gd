extends Control
## Stomplands: a turn-based merge puzzle where your Giant crushes your own city.
const SafeArea = preload("res://scripts/safe_area.gd")
const Codes = preload("res://scripts/codes.gd")
const Giants = preload("res://scripts/giants.gd")
const Palette = preload("res://scripts/palette.gd")
const Rules = preload("res://scripts/rules.gd")
const Progress = preload("res://scripts/progress.gd")
const Settings = preload("res://scripts/settings.gd")
const Gesture = preload("res://scripts/gesture.gd")
const BoardView = preload("res://scripts/board_view.gd")
const Events = preload("res://scripts/events.gd")
const Hint = preload("res://scripts/hint.gd")
const Records = preload("res://scripts/records.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const TITLE: String = "Stomplands"
const GUTTER: float = 16.0
const MAX_BOARD: float = 352.0
const KEY_MOVES: Dictionary = {
	KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
	KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
}
const ARROW_LABELS: Dictionary = {"up": "Up", "down": "Down", "left": "Left", "right": "Right"}
const ARROW_NAMES: Dictionary = {"up": "Move up", "down": "Move down", "left": "Move left", "right": "Move right"}
const HOW_TO: String = "Swipe the city, press an arrow button, or use the arrow keys (or W, A, S, D). Every move slides all buildings and rubble toward that side.\n\nTwo Skyscrapers that meet hatch your Giant. It starts at power 3 and stands still on the move it appears. After that it steps one cell on every move, crushing buildings it walks onto.\n\nEach Skyscraper your Giant crushes adds 1 power. Buildings it crushes turn into Rubble behind it. A Giant cannot walk onto Rubble.\n\nIf your Giant walks into a Wild Giant, the higher power wins. The winner loses half the loser's power. A tie costs each Giant 1 power.\n\nRubble that meets Rubble vanishes for 10 points. A Wild Giant arrives every 25 moves after your first hatch.\n\nNo timer, no account, no ads. Undo is unlimited. Restart asks first.\n\nSuggest looks one move ahead and names a good side to swipe. It is free and unlimited."
const AUTOPLAY_ENV: String = "QA_AUTOPLAY"
const AUTOPLAY_SEED: int = 20261129
const AUTOPLAY_GAP_SECONDS: float = 0.3
const SWIPE_STEPS: int = 5
const BOARD_GAP: float = 8.0

var state: Dictionary = {}
var best: int = 0
var history: Array = []
var reduce_motion: bool = false
var text_scale: float = 1.0
## Set by the QA hooks: the session never writes the save or the settings file.
var qa_session: bool = false
var scroll: ScrollContainer
var overlay: MarginContainer
var content: VBoxContainer
var board: BoardView
var score_label: Label
var best_label: Label
var giant_label: Label
var wild_label: Label
var hint_label: Label
var undo_button: Button
var reduce_toggle: CheckButton
var text_scale_option: OptionButton
var help_panel: PanelContainer
var over_panel: PanelContainer
var over_label: Label
var confirm: ConfirmationDialog
var arrows: Array = []
var arrow_by_dir: Dictionary = {}
var records: Dictionary = {}
var moment_label: Label
var records_label: Label
var help_records_label: Label
var suggest_button: Button


func _ready() -> void:
	var saved: Dictionary = Progress.load_saved()
	state = saved["game"]
	best = int(saved["best"])
	var prefs: Dictionary = Settings.load_settings()
	reduce_motion = bool(prefs["reduced_motion"])
	text_scale = float(prefs["text_scale"])
	records = Records.load_records()
	_build_shell()
	_build_content()
	get_viewport().size_changed.connect(_fit_board)
	_fit_board()
	_refresh()
	var autoplay: int = autoplay_moves()
	if autoplay > 0:
		_run_autoplay(autoplay)


func _input(event: InputEvent) -> void:
	if event is InputEventKey:
		_handle_key(event as InputEventKey)
		return
	# Panels cover the board; their own buttons and scrolling must keep working.
	if help_panel.visible or over_panel.visible:
		return
	if board.claim_pointer(event):
		get_viewport().set_input_as_handled()


func _handle_key(key: InputEventKey) -> void:
	if not key.pressed or key.echo or help_panel.visible:
		return
	if KEY_MOVES.has(key.keycode):
		_move(String(KEY_MOVES[key.keycode]))
		get_viewport().set_input_as_handled()


func _move(dir: String) -> void:
	if bool(state["over"]) or help_panel.visible:
		return
	var next: Dictionary = Rules.apply_move(state, dir)
	if not bool(next["changed"]):
		hint_label.text = "Nothing can slide that way. Try another side."
		if not reduce_motion:
			board.nudge(dir)
		return
	var events: Array = Events.describe(state, next)
	var old_records: Dictionary = records
	records = Records.update(records, state, next)
	history.append(state)
	state = next
	best = maxi(best, int(state["score"]))
	_save()
	_save_records()
	_refresh()
	var moment: String = Events.headline(events)
	var note: String = Records.broken(old_records, records)
	if note != "":
		moment = (moment + " " + note).strip_edges()
	moment_label.text = moment
	board.set_highlight(_has_moment_kind(events))
	if not reduce_motion:
		board.pulse()


func _undo() -> void:
	if history.is_empty():
		return
	state = history.pop_back()
	_clear_moment()
	_save()
	_refresh()


func _request_restart() -> void:
	confirm.popup_centered()


func _restart_now() -> void:
	history.clear()
	state = Progress.fresh_game()
	_clear_moment()
	_save()
	_refresh()


## Clears the moment line and its board highlight.
func _clear_moment() -> void:
	moment_label.text = ""
	board.set_highlight(false)


## True when an event is one the board should point at (hatch, fight, power up).
func _has_moment_kind(events: Array) -> bool:
	for ev: Dictionary in events:
		if String(ev["kind"]) in ["hatch", "fight_won", "power_up"]:
			return true
	return false


## Shows the best one-move suggestion. Never changes state, history or rng.
func _suggest() -> void:
	if bool(state["over"]) or help_panel.visible:
		return
	var s: Dictionary = Hint.suggest(state)
	if s.is_empty():
		return
	hint_label.text = String(s["reason"])
	var button: Button = arrow_by_dir.get(String(s["dir"]))
	if button != null:
		button.grab_focus()


func _show_help() -> void:
	help_panel.visible = true
	_refresh()


func _hide_help() -> void:
	help_panel.visible = false
	_refresh()


func _refresh() -> void:
	score_label.text = "Score %d" % int(state["score"])
	best_label.text = "Best %d" % best
	giant_label.text = _giant_text()
	wild_label.text = _wild_text()
	hint_label.text = _hint_text()
	board.show_state(state)
	undo_button.disabled = history.is_empty()
	var over: bool = bool(state["over"])
	for button: Button in arrows:
		button.disabled = over
	suggest_button.disabled = over
	over_panel.visible = over
	over_label.text = "No move can change your city any more.\nScore %d. Best %d." % [
		int(state["score"]), best]
	var records_text: String = "City records\n" + Records.summary(records)
	records_label.text = records_text
	help_records_label.text = records_text


func _save_records() -> void:
	if qa_session:
		return
	if not Records.save_records(records):
		push_warning(TITLE + " could not save city records.")


func _giant_text() -> String:
	var k: int = Giants.player_index(state)
	if k >= 0:
		var g: Dictionary = state["giants"][k]
		return "Your Giant: power %d" % int(g["power"])
	if int(state["hatch_move"]) < 0:
		return "No Giant yet: merge 2 Skyscrapers."
	return "Your Giant fell. Keep building."


func _wild_text() -> String:
	var n: int = Rules.wild_countdown(state)
	if n < 0:
		return "Wild Giants come after the first hatch."
	if n == 0:
		return "A Wild Giant is arriving now."
	return "Wild Giant in %d move%s" % [n, "" if n == 1 else "s"]


func _hint_text() -> String:
	if bool(state["over"]):
		return "Game over. Start a new game."
	return "Swipe the city or press an arrow."


func _save() -> void:
	if qa_session:
		return
	if not Progress.save(best, state):
		push_warning(TITLE + " could not save local progress.")


func _save_settings() -> void:
	if qa_session:
		return
	if not Settings.save_settings({"reduced_motion": reduce_motion, "text_scale": text_scale}):
		push_warning(TITLE + " could not save display settings.")


func _fit_board() -> void:
	var width: float = get_viewport_rect().size.x - GUTTER * 2.0
	var side: float = minf(width, MAX_BOARD)
	board.custom_minimum_size = Vector2(side, side)


## Scale for every font size in the UI (base sizes are the 100% values).
func _fs(px: int) -> int:
	return roundi(float(px) * text_scale)


## Persistent shell: background, scroller and confirmation dialog.
func _build_shell() -> void:
	var background := ColorRect.new()
	background.color = Palette.PAPER
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll = ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	# Vertical scrolling is only for large text. Board swipes never reach the scroller.
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	confirm = ConfirmationDialog.new()
	confirm.dialog_text = "Start a new game? Your city and this score will be lost."
	confirm.ok_button_text = "Restart"
	add_child(confirm)
	confirm.confirmed.connect(_restart_now)


## Everything that depends on the text size. Rebuilt when the size changes.
func _build_content() -> void:
	arrows.clear()
	arrow_by_dir.clear()
	overlay = MarginContainer.new()
	overlay.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	overlay.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.add_child(overlay)
	overlay.add_theme_constant_override("margin_left", 16)
	overlay.add_theme_constant_override("margin_right", 16)
	overlay.add_theme_constant_override("margin_top", 12)
	overlay.add_theme_constant_override("margin_bottom", 8)
	content = VBoxContainer.new()
	content.add_theme_constant_override("separation", 8)
	overlay.add_child(content)
	_build_hud()
	_build_board()
	_build_pad()
	_build_actions()
	_build_settings()
	_build_panels()


## Rebuilds the content with a new text size. The game state is untouched.
func _apply_text_scale(value: float, persist: bool) -> void:
	text_scale = value
	if persist:
		_save_settings()
	scroll.remove_child(overlay)
	overlay.queue_free()
	_build_content()
	_fit_board()
	_refresh()


func _on_text_scale_selected(index: int) -> void:
	_apply_text_scale.call_deferred(float(Settings.SCALES[index]), true)


func _build_hud() -> void:
	var row := HBoxContainer.new()
	content.add_child(row)
	score_label = _label("Score 0", 26)
	score_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	row.add_child(score_label)
	best_label = _label("Best 0", 18, Palette.ACCENT_TEXT)
	row.add_child(best_label)
	giant_label = _label("", 16, Palette.INK, true)
	content.add_child(giant_label)
	wild_label = _label("", 16, Palette.INK, true)
	content.add_child(wild_label)
	hint_label = _label("", 16, Palette.INK, true)
	content.add_child(hint_label)
	# Always present (empty most of the time) so the layout does not jump.
	moment_label = _label("", 16, Palette.INK, true)
	moment_label.custom_minimum_size.y = roundi(float(_fs(16)) * 1.4)
	content.add_child(moment_label)


func _build_board() -> void:
	var center := CenterContainer.new()
	content.add_child(center)
	board = BoardView.new()
	board.text_scale = text_scale
	board.swipe.connect(_move)
	center.add_child(board)
	# Breathing room between the board frame and the arrow row.
	var gap := Control.new()
	gap.custom_minimum_size = Vector2(0, BOARD_GAP)
	content.add_child(gap)


## Four arrows in one row; a 2x2 grid when the text is large.
func _build_pad() -> void:
	var grid := GridContainer.new()
	grid.columns = 4 if text_scale <= 1.0 else 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	for dir in ["up", "left", "down", "right"]:
		grid.add_child(_arrow(dir))


func _build_actions() -> void:
	var grid := GridContainer.new()
	grid.columns = 4 if text_scale <= 1.0 else 2
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	content.add_child(grid)
	undo_button = _button("Undo", _undo, false)
	grid.add_child(undo_button)
	grid.add_child(_button("Restart", _request_restart, false))
	grid.add_child(_button("Rules", _show_help, true, "How to play"))
	suggest_button = _button("Suggest", _suggest, false, "Suggest a move")
	grid.add_child(suggest_button)


func _build_settings() -> void:
	reduce_toggle = CheckButton.new()
	reduce_toggle.text = "Reduce motion"
	reduce_toggle.accessibility_name = "Reduce motion"
	reduce_toggle.custom_minimum_size = Vector2(0, 48)
	reduce_toggle.add_theme_font_size_override("font_size", _fs(16))
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		reduce_toggle.add_theme_color_override(mode, Palette.INK)
	reduce_toggle.button_pressed = reduce_motion
	reduce_toggle.toggled.connect(_on_reduce_toggled)
	content.add_child(reduce_toggle)
	# Usage statistics switch in the same look; builds without telemetry config add nothing.
	Telemetry.switch_after(reduce_toggle)

	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	content.add_child(row)
	row.add_child(_label("Text size", 16))
	text_scale_option = OptionButton.new()
	text_scale_option.accessibility_name = "Text size"
	text_scale_option.custom_minimum_size = Vector2(0, 52)
	text_scale_option.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	text_scale_option.add_theme_font_size_override("font_size", _fs(17))
	for option_value in Settings.SCALES:
		text_scale_option.add_item("%d%%" % roundi(float(option_value) * 100.0))
	text_scale_option.selected = Settings.SCALES.find(text_scale)
	_style(text_scale_option, Palette.BUTTON_ALT, Palette.INK)
	text_scale_option.item_selected.connect(_on_text_scale_selected)
	row.add_child(text_scale_option)


func _build_panels() -> void:
	help_panel = _panel()
	help_panel.visible = false
	overlay.add_child(help_panel)
	var help_col := VBoxContainer.new()
	help_col.add_theme_constant_override("separation", 10)
	help_panel.add_child(help_col)
	help_col.add_child(_label("How to play", 24))
	var help_scroll := ScrollContainer.new()
	help_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	help_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	help_col.add_child(help_scroll)
	var help_body := VBoxContainer.new()
	help_body.add_theme_constant_override("separation", 12)
	help_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_scroll.add_child(help_body)
	var help_text := _label(HOW_TO, 16, Palette.INK, true)
	# A wrapping label inside a ScrollContainer needs to fill the width, or it
	# collapses to zero width and wraps after every letter.
	help_text.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_body.add_child(help_text)
	help_records_label = _label("", 16, Palette.INK, true)
	help_records_label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	help_body.add_child(help_records_label)
	help_col.add_child(_button("Close", _hide_help, true))
	over_panel = _panel()
	over_panel.visible = false
	overlay.add_child(over_panel)
	var over_col := VBoxContainer.new()
	over_col.add_theme_constant_override("separation", 12)
	over_panel.add_child(over_col)
	over_col.add_child(_label("Game over", 24))
	over_label = _label("", 16, Palette.INK, true)
	over_col.add_child(over_label)
	records_label = _label("", 16, Palette.INK, true)
	over_col.add_child(records_label)
	over_col.add_child(_button("New game", _restart_now, true))


func _panel() -> PanelContainer:
	var panel := PanelContainer.new()
	var shape := StyleBoxFlat.new()
	shape.bg_color = Palette.PAPER
	shape.border_color = Palette.FRAME
	shape.set_border_width_all(2)
	shape.set_corner_radius_all(14)
	shape.set_content_margin_all(16)
	panel.add_theme_stylebox_override("panel", shape)
	panel.size_flags_vertical = Control.SIZE_EXPAND_FILL
	return panel


func _arrow(dir: String) -> Button:
	var button := _button(ARROW_LABELS[dir], _move.bind(dir), false, ARROW_NAMES[dir])
	button.custom_minimum_size = Vector2(0, 52)
	arrows.append(button)
	arrow_by_dir[dir] = button
	return button


## Short labels in rows do not wrap (a 1 px minimum width would wrap every letter).
func _label(text_value: String, px: int, color: Color = Palette.INK, wrap: bool = false) -> Label:
	var item := Label.new()
	item.text = text_value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART if wrap else TextServer.AUTOWRAP_OFF
	item.add_theme_font_size_override("font_size", _fs(px))
	item.add_theme_color_override("font_color", color)
	return item


func _button(title: String, cb: Callable, primary: bool, spoken: String = "") -> Button:
	var button := Button.new()
	button.text = title
	button.accessibility_name = spoken if spoken != "" else title
	button.custom_minimum_size = Vector2(0, 52)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	button.add_theme_font_size_override("font_size", _fs(17))
	var ink: Color = Palette.PAPER if primary else Palette.INK
	var bg: Color = Palette.BUTTON if primary else Palette.BUTTON_ALT
	_style(button, bg, ink)
	button.pressed.connect(cb)
	return button


func _style(item: Button, bg: Color, ink: Color) -> void:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = Palette.FRAME
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(12)
	shape.shadow_color = Color(0, 0, 0, 0.3)
	shape.shadow_size = 3
	shape.shadow_offset = Vector2(0, 2)
	var hover := shape.duplicate() as StyleBoxFlat
	hover.bg_color = bg.lightened(0.06)
	var pressed := shape.duplicate() as StyleBoxFlat
	pressed.bg_color = bg.darkened(0.08)
	pressed.shadow_size = 1
	item.add_theme_stylebox_override("normal", shape)
	item.add_theme_stylebox_override("hover", hover)
	item.add_theme_stylebox_override("pressed", pressed)
	item.add_theme_stylebox_override("disabled", shape)
	var focus := StyleBoxFlat.new()
	focus.bg_color = Color.TRANSPARENT
	focus.border_color = Palette.FOCUS
	focus.set_border_width_all(3)
	focus.set_corner_radius_all(12)
	item.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_disabled_color", "font_focus_color"]:
		item.add_theme_color_override(mode, ink)


func _on_reduce_toggled(on: bool) -> void:
	reduce_motion = on
	_save_settings()


## QA hooks for tools/qa_capture.gd. They never write the save or settings files.
func qa_reset(seed_value: int) -> void:
	qa_session = true
	help_panel.visible = false
	history.clear()
	state = Rules.new_game(seed_value)
	_clear_moment()
	_refresh()


## Same path as the Text size control, without saving the choice.
func qa_set_text_scale(value: float) -> void:
	_apply_text_scale(value if Settings.SCALES.has(value) else 1.0, false)


## Makes up to n changing moves through the normal move path.
func qa_play_moves(count: int) -> void:
	for i in range(count):
		if bool(state["over"]) or not _play_changing_move(i):
			break


func _play_changing_move(offset: int) -> bool:
	var before: int = history.size()
	for k in range(Codes.DIRS.size()):
		_move(String(Codes.DIRS[(offset + k) % Codes.DIRS.size()]))
		if history.size() > before:
			return true
	return false


## Debug builds only, and only when QA_AUTOPLAY is a positive integer.
static func autoplay_moves() -> int:
	if not OS.is_debug_build():
		return 0
	var raw: String = OS.get_environment(AUTOPLAY_ENV).strip_edges()
	if not raw.is_valid_int():
		return 0
	return maxi(0, raw.to_int())


func _run_autoplay(count: int) -> void:
	await get_tree().process_frame
	await get_tree().process_frame
	qa_reset(AUTOPLAY_SEED)
	var made: int = 0
	while made < count and not bool(state["over"]):
		if not await _swipe_for_change(made):
			break
		made += 1
		await get_tree().create_timer(AUTOPLAY_GAP_SECONDS).timeout
	print("QA_AUTOPLAY_DONE moves=%d" % made)
	# iOS does not route print() to the simulator log; the sim check polls this file.
	var marker := FileAccess.open("user://qa_autoplay_done.txt", FileAccess.WRITE)
	if marker != null:
		marker.store_string("moves=%d\n" % made)


## Sends real touch swipes, trying each direction until one changes the board.
func _swipe_for_change(offset: int) -> bool:
	var before: int = history.size()
	for k in range(Codes.DIRS.size()):
		var dir: String = String(Codes.DIRS[(offset + k) % Codes.DIRS.size()])
		var events: Array = Gesture.swipe_events(board.get_global_rect().get_center(), dir,
			get_viewport().get_final_transform(), SWIPE_STEPS, true)
		for ev: InputEvent in events:
			Input.parse_input_event(ev)
			await get_tree().process_frame
		if history.size() > before:
			return true
	return false
