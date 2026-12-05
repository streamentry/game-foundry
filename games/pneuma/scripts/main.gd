extends Control
## Pneuma screen. One compact header (title and Menu), the board with its primary
## controls side by side in landscape or stacked in portrait, a first-run overlay
## with How to play, and a Menu panel for courses, settings and help. Holds and
## releases feed the pure rules; progress is saved as the player goes.

const Rules = preload("res://scripts/breath_rules.gd")
const Courses = preload("res://scripts/courses.gd")
const Progress = preload("res://scripts/progress.gd")
const KiteBoard = preload("res://scripts/kite_board.gd")
const CourseSelect = preload("res://scripts/course_select.gd")
const SettingsPanel = preload("res://scripts/settings_panel.gd")
const ThemeBuilder = preload("res://scripts/theme_builder.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Hints = preload("res://scripts/hints.gd")
const Copy = preload("res://scripts/copy.gd")
const Palette = preload("res://scripts/palette.gd")
const Records = preload("res://scripts/records.gd")
const Haptics = preload("res://scripts/haptics.gd")

const MAX_FRAME: float = 0.1
const DT_FRAME: float = 1.0 / 60.0
const STEADY_HOLD: float = 1.0
const STEADY_PERIOD: float = 3.0
const SAVE_INTERVAL: float = 2.0
const BOARD_MIN_HEIGHT: float = 170.0
const INFO_MIN_HEIGHT: float = 30.0
const STATUS_MIN_HEIGHT: float = 90.0
const HOLD_MIN_PORTRAIT: float = 140.0
const HOLD_MIN_LANDSCAPE: float = 110.0
const MIN_TITLE_PX: int = 22
const HEADER_HEIGHT: float = 56.0
const PAGE_MARGIN: int = 12
const SIDE_MARGIN: int = 16
const SEPARATION: int = 8
const SHORT_SCREEN: float = 400.0
const CARD_PADDING: float = 24.0

var progress: Dictionary = Progress.fresh()
var course_level: int = 0
var flight: Dictionary = {}
var running: bool = false
var pointer_holding: bool = false
var key_holding: bool = false
var wind_seed: int = 1
var save_timer: float = 0.0
var last_size: Vector2 = Vector2.ZERO
var view: String = "play"
var menu_open: bool = false
## Highest Air value of the flight so far, kept as the course's lowest Air peak on a clear.
var flight_peak: float = 0.0
var last_gates: int = 0
## Seconds since the last clear; negative when there is no bloom to draw.
var bloom_elapsed: float = -1.0
var clear_note: String = ""

var page: ScrollContainer
var play_box: BoxContainer
var board: Control
var info_label: Label
var status_label: Label
var hold_button: Button
var next_button: Button
var menu_restart: Button
var restart_confirm: VBoxContainer
var header_title: Label
var menu_button: Button
var intro_overlay: Control
var intro_inset: MarginContainer
var intro_column: VBoxContainer
var intro_title: Label
var intro_card: PanelContainer
var intro_scroll: ScrollContainer
var intro_body: Label
var intro_start: Button
var menu_layer: Control
var menu_views: Dictionary = {}
var nav_buttons: Dictionary = {}
var course_select: VBoxContainer
var settings: VBoxContainer
var help_view: VBoxContainer


func _ready() -> void:
	theme = ThemeBuilder.build()
	progress = Progress.load_saved()
	course_level = int(progress["level"])
	_build_ui()
	apply_text_scale(Progress.text_scale_factor(progress))
	settings.call("refresh", progress)
	course_select.call("refresh", progress)
	_restore_flight()
	_show_menu(false)
	intro_overlay.visible = not bool(progress["intro_seen"])
	_set_modal(intro_overlay.visible)
	resized.connect(_relayout)
	_relayout.call_deferred()


func apply_text_scale(scale: float) -> void:
	ThemeBuilder.apply_scale(theme, scale)
	_fit_title()


func _notification(what: int) -> void:
	if what in [NOTIFICATION_WM_CLOSE_REQUEST, NOTIFICATION_APPLICATION_PAUSED,
			NOTIFICATION_APPLICATION_FOCUS_OUT]:
		pointer_holding = false
		key_holding = false
		_pause()


func _process(delta: float) -> void:
	if size != last_size:
		last_size = size
		_relayout()
	if intro_overlay.visible:
		_fit_intro()
	if running and not flight.is_empty():
		var result: Dictionary = Rules.step(flight, minf(delta, MAX_FRAME), _is_holding())
		if result["ok"]:
			flight = result["state"]
		_track_flight()
		if Rules.finished(flight) or Rules.crashed(flight):
			_on_flight_ended()
	if bloom_elapsed >= 0.0:
		bloom_elapsed += delta
	save_timer += delta
	if running and save_timer >= SAVE_INTERVAL:
		save_timer = 0.0
		_save_run()
	_refresh()


func _unhandled_input(event: InputEvent) -> void:
	if intro_overlay.visible and event is InputEventKey and event.pressed and not event.echo:
		_on_intro_done()
		get_viewport().set_input_as_handled()
		return
	var key := event as InputEventKey
	if key != null and key.keycode == KEY_SPACE and not key.echo and view == "play" and not menu_open:
		key_holding = key.pressed
		if key_holding:
			_begin_hold()
		get_viewport().set_input_as_handled()


func _is_holding() -> bool:
	return pointer_holding or key_holding


func _begin_hold() -> void:
	if flight.is_empty() or menu_open or intro_overlay.visible:
		return
	if Rules.finished(flight) or Rules.crashed(flight):
		_new_flight(true)
	else:
		running = true


func _on_board_press() -> void:
	_set_hold(true)


func _on_board_release() -> void:
	_set_hold(false)


func _on_hold_down() -> void:
	_set_hold(true)


func _on_hold_up() -> void:
	_set_hold(false)


## While a hold is active the page stops receiving input, so a drag that leaves
## the board (touch drags are routed by position) cannot scroll it.
func _set_hold(on: bool) -> void:
	pointer_holding = on
	page.mouse_filter = Control.MOUSE_FILTER_IGNORE if on else Control.MOUSE_FILTER_STOP
	if on:
		_begin_hold()


## Restart is in the Menu and asks first: a slipped hold on the board must never lose a run.
func _ask_restart() -> void:
	menu_restart.visible = false
	restart_confirm.visible = true


func _cancel_restart() -> void:
	restart_confirm.visible = false
	menu_restart.visible = true


func _confirm_restart() -> void:
	_cancel_restart()
	_new_flight(false)
	_show_view("play")


## Air peak for the lowest-Air-peak record, and a light tick for each gate passed.
func _track_flight() -> void:
	flight_peak = maxf(flight_peak, Rules.turbulence(flight))
	var gates: int = Rules.passed_gates(flight)
	if gates > last_gates and not Rules.finished(flight):
		Haptics.play("gate", bool(progress["haptics"]), self)
	last_gates = gates


func _on_flight_ended() -> void:
	running = false
	if Rules.finished(flight):
		var peak: int = Records.percent(flight_peak)
		var previous: int = Records.best(progress, course_level)
		var before: int = Records.cleared_count(progress)
		progress = Progress.record_clear(progress, course_level, peak)
		clear_note = Records.clear_line(peak, previous)
		var milestone: int = Records.crossed(before, Records.cleared_count(progress))
		if milestone > 0:
			clear_note += "\n" + Records.milestone_line(milestone)
		bloom_elapsed = 0.0
		Haptics.play("clear", bool(progress["haptics"]), self)
	else:
		progress = Progress.record_crash(progress, course_level)
		Haptics.play("crash", bool(progress["haptics"]), self)
	Progress.save(progress)
	course_select.call("refresh", progress)


func _on_next_pressed() -> void:
	_change_course(course_level + 1)


func _change_course(level: int) -> void:
	if level < 0 or level >= int(progress["unlocked"]):
		return
	course_level = level
	progress = Progress.set_level(progress, level)
	Progress.save(progress)
	_new_flight(false)


func _on_course_chosen(level: int) -> void:
	_change_course(level)
	_show_view("play")


func _on_text_scale_chosen(percent: int) -> void:
	progress = Progress.set_text_scale(progress, percent)
	Progress.save(progress)
	apply_text_scale(float(percent) / 100.0)
	settings.call("refresh", progress)


func _on_pace_chosen(pace: String) -> void:
	progress = Progress.set_pace(progress, pace)
	Progress.save(progress)
	_new_flight(false)
	settings.call("refresh", progress)


func _on_haptics_chosen(on: bool) -> void:
	progress = Progress.set_haptics(progress, on)
	Progress.save(progress)
	settings.call("refresh", progress)


func _on_motion_chosen(on: bool) -> void:
	progress = Progress.set_reduce_motion(progress, on)
	Progress.save(progress)
	settings.call("refresh", progress)


func _on_intro_done() -> void:
	intro_overlay.visible = false
	_set_modal(false)
	if not bool(progress["intro_seen"]):
		progress = Progress.mark_intro_seen(progress)
		Progress.save(progress)


## While the overlay is open its button is the only control on screen.
func _set_modal(on: bool) -> void:
	menu_button.visible = not on
	hold_button.visible = not on


## Shows the real game state for screenshots: overlays closed, course one, and
## three seconds of steady flying through the rules (no hidden shortcut).
func capture_play_state() -> void:
	_on_intro_done()
	_show_menu(false)
	course_level = 0
	progress = Progress.set_level(progress, 0)
	_new_flight(true)
	var clock: float = 0.0
	for i in range(180):
		var result: Dictionary = Rules.step(flight, DT_FRAME, fmod(clock, STEADY_PERIOD) < STEADY_HOLD)
		if result["ok"]:
			flight = result["state"]
		clock += DT_FRAME
	running = false
	_refresh()


func _new_flight(start_now: bool) -> void:
	wind_seed = randi() % Progress.MAX_SEED + 1
	flight = Rules.new_flight(Rules.new_course(course_level), String(progress["pace"]), wind_seed)
	running = start_now
	_reset_flight_marks()
	save_timer = 0.0
	progress = Progress.set_run(progress, null)
	Progress.save(progress)


func _restore_flight() -> void:
	var restored: Dictionary = Progress.restore_flight(progress["run"])
	if restored.is_empty():
		_new_flight(false)
	else:
		flight = restored
		running = false
		_reset_flight_marks()
		flight_peak = Rules.turbulence(flight)
		last_gates = Rules.passed_gates(flight)


func _reset_flight_marks() -> void:
	flight_peak = 0.0
	last_gates = 0
	bloom_elapsed = -1.0
	clear_note = ""


func _pause() -> void:
	running = false
	_save_run()


func _save_run() -> void:
	if flight.is_empty():
		return
	progress = Progress.set_run(progress, Progress.run_from_flight(flight))
	Progress.save(progress)


## Menu views: "courses", "settings", "help". "play" closes the menu.
func _show_view(name: String) -> void:
	if name == "play":
		_show_menu(false)
		return
	view = name
	_show_menu(true)
	for key in menu_views:
		menu_views[key].visible = key == name
	for key in nav_buttons:
		nav_buttons[key].disabled = key == name
	if name == "courses":
		course_select.call("refresh", progress)
	if name == "settings":
		settings.call("refresh", progress)


func _show_menu(open: bool) -> void:
	if open:
		_pause()
	menu_open = open
	menu_layer.visible = open
	menu_button.disabled = open
	if restart_confirm != null:
		_cancel_restart()
	if open and view == "play":
		_show_view("courses")


func _on_menu_pressed() -> void:
	_show_menu(true)


func _on_back_pressed() -> void:
	_show_view("play")


func _refresh() -> void:
	if flight.is_empty():
		return
	var holding: bool = _is_holding()
	var still: bool = bool(progress["reduce_motion"])
	var guide: float = 0.5 if still else Rules.breath_level(flight)
	board.call("set_motion", not still)
	board.call("show_flight", flight, guide, holding)
	board.call("set_bloom", bloom_elapsed)
	info_label.text = "%d. %s" % [course_level + 1, String(flight["course"]["name"])]
	status_label.text = "Air %d%%  Gates %d/%d\n%s" % [
		roundi(Rules.turbulence(flight) * 100.0), Rules.passed_gates(flight),
		flight["course"]["gates"].size(), _message(holding)]
	hold_button.text = Copy.BUTTON_HOLDING if holding else Copy.BUTTON_HOLD
	_refresh_next()
	_refresh_hint()


## Next course appears only after a clear, when the course after it is open.
func _refresh_next() -> void:
	var next_level: int = course_level + 1
	var show: bool = Rules.finished(flight) and next_level < int(progress["unlocked"]) \
		and not intro_overlay.visible
	next_button.visible = show
	if show:
		next_button.accessibility_name = "%s: %d, %s" % [Copy.BUTTON_NEXT, next_level + 1,
			String(Courses.make(next_level)["name"])]


func _refresh_hint() -> void:
	var stage: int = Hints.stage(int(progress["fails"][course_level]))
	if stage != Hints.STAGE_NONE and not running and not intro_overlay.visible:
		var hint: String = Copy.HINT_QUESTION if stage == Hints.STAGE_QUESTION else Copy.HINT_PLAIN
		status_label.text = status_label.text.get_slice("\n", 0) + "\n" + hint


func _message(holding: bool) -> String:
	if Rules.crashed(flight):
		return "%s %s" % [String(flight["reason"]), Copy.STATUS_RESTART]
	if Rules.finished(flight):
		if course_level + 1 >= Courses.COUNT:
			return Copy.STATUS_LAST_CLEARED if clear_note.is_empty() else Copy.STATUS_LAST_CLEARED + " " + clear_note
		return Copy.STATUS_CLEARED if clear_note.is_empty() else Copy.STATUS_CLEARED_SHORT + " " + clear_note
	if not running:
		return Copy.STATUS_IDLE
	return Copy.STATUS_RISE if holding else Copy.STATUS_GLIDE


## Side by side when the screen is wider than tall; stacked otherwise.
func _relayout() -> void:
	if play_box == null:
		return
	var wide: bool = size.x > size.y
	play_box.vertical = not wide
	_fit_title()
	_fit_intro()
	var hold_min: float = HOLD_MIN_LANDSCAPE if wide else HOLD_MIN_PORTRAIT
	hold_button.custom_minimum_size.y = hold_min
	course_select.call("fit_to_width", size.x - 2.0 * SIDE_MARGIN)


func _build_ui() -> void:
	var backdrop := ColorRect.new()
	backdrop.color = Palette.PAPER
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(backdrop)
	var margin := MarginContainer.new()
	margin.set_anchors_preset(Control.PRESET_FULL_RECT)
	margin.add_theme_constant_override("margin_left", SIDE_MARGIN)
	margin.add_theme_constant_override("margin_right", SIDE_MARGIN)
	margin.add_theme_constant_override("margin_top", PAGE_MARGIN)
	margin.add_theme_constant_override("margin_bottom", PAGE_MARGIN)
	add_child(margin)
	SafeArea.attach(margin)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", SEPARATION)
	margin.add_child(column)
	column.add_child(_header())
	page = ScrollContainer.new()
	page.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	page.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	page.size_flags_vertical = Control.SIZE_EXPAND_FILL
	page.add_child(_play_box())
	column.add_child(page)
	_build_intro_overlay()
	_build_menu_layer()


func _header() -> HBoxContainer:
	var row := HBoxContainer.new()
	row.custom_minimum_size.y = HEADER_HEIGHT
	row.add_theme_constant_override("separation", SEPARATION)
	header_title = Label.new()
	header_title.text = Copy.APP_NAME
	header_title.theme_type_variation = &"TitleLabel"
	header_title.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	header_title.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	header_title.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	row.add_child(header_title)
	menu_button = _button(Copy.BUTTON_MENU, _on_menu_pressed)
	menu_button.size_flags_horizontal = 0
	menu_button.custom_minimum_size = Vector2(120.0, HEADER_HEIGHT)
	menu_button.accessibility_name = "Menu: courses, settings and how to play"
	row.add_child(menu_button)
	return row


func _play_box() -> BoxContainer:
	play_box = BoxContainer.new()
	play_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	play_box.size_flags_vertical = Control.SIZE_EXPAND_FILL
	play_box.add_theme_constant_override("separation", SEPARATION)
	play_box.add_child(_board_column())
	play_box.add_child(_control_column())
	return play_box


func _board_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", SEPARATION)
	board = KiteBoard.new()
	board.custom_minimum_size = Vector2(0.0, BOARD_MIN_HEIGHT)
	board.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	board.size_flags_vertical = Control.SIZE_EXPAND_FILL
	board.hold_started.connect(_on_board_press)
	board.hold_ended.connect(_on_board_release)
	column.add_child(board)
	info_label = _label("")
	info_label.custom_minimum_size.y = INFO_MIN_HEIGHT
	column.add_child(info_label)
	return column


func _control_column() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_theme_constant_override("separation", SEPARATION)
	hold_button = _button(Copy.BUTTON_HOLD, Callable())
	hold_button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	hold_button.custom_minimum_size.y = HOLD_MIN_PORTRAIT
	hold_button.button_down.connect(_on_hold_down)
	hold_button.button_up.connect(_on_hold_up)
	hold_button.accessibility_name = "Hold to lift the kite"
	hold_button.add_to_group("primary")
	column.add_child(hold_button)
	next_button = _button(Copy.BUTTON_NEXT, _on_next_pressed)
	next_button.visible = false
	column.add_child(next_button)
	status_label = _label("")
	status_label.custom_minimum_size.y = STATUS_MIN_HEIGHT
	column.add_child(status_label)
	return column


## First-run overlay: a centred card, at most 90 percent of the screen each way.
## The text scrolls only when it cannot fit (150 percent); the dismiss button is
## always on screen. Play buttons and the Menu button are hidden while it is open.
func _build_intro_overlay() -> void:
	intro_overlay = Control.new()
	intro_overlay.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_overlay.mouse_filter = Control.MOUSE_FILTER_STOP
	var backdrop := ColorRect.new()
	backdrop.color = Palette.PAPER
	backdrop.set_anchors_preset(Control.PRESET_FULL_RECT)
	backdrop.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_overlay.add_child(backdrop)
	intro_inset = MarginContainer.new()
	intro_inset.set_anchors_preset(Control.PRESET_FULL_RECT)
	intro_inset.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_overlay.add_child(intro_inset)
	var centre := CenterContainer.new()
	centre.mouse_filter = Control.MOUSE_FILTER_IGNORE
	intro_inset.add_child(centre)
	intro_card = PanelContainer.new()
	centre.add_child(intro_card)
	var card := intro_card
	intro_column = VBoxContainer.new()
	card.add_child(intro_column)
	intro_title = _title_label(Copy.OVERLAY_TITLE)
	intro_column.add_child(intro_title)
	intro_scroll = _scroll()
	intro_scroll.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	intro_column.add_child(intro_scroll)
	intro_body = _label(Copy.HOW_TO_PLAY)
	intro_body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	intro_scroll.add_child(intro_body)
	intro_start = _button(Copy.BUTTON_START_FLYING, _on_intro_done)
	intro_start.add_to_group("primary")
	intro_column.add_child(intro_start)
	add_child(intro_overlay)


## Keeps the card inside 90 percent of the screen, centred, and sized to its
## content: the text box is only as tall as the text, and only shrinks (and
## scrolls) when the text cannot fit. Runs every frame while the overlay is open.
func _fit_intro() -> void:
	if intro_inset == null:
		return
	## Short screens (phone landscape) get a smaller heading and tighter spacing
	## so the text still fits at 100 percent without an inner scroll.
	var short: bool = size.y < SHORT_SCREEN
	intro_title.theme_type_variation = &"SmallLabel" if short else &"TitleLabel"
	intro_column.add_theme_constant_override("separation", 6 if short else 12)
	var side: int = roundi(size.x * 0.05)
	var top: int = roundi(size.y * 0.05)
	intro_inset.add_theme_constant_override("margin_left", side)
	intro_inset.add_theme_constant_override("margin_right", side)
	intro_inset.add_theme_constant_override("margin_top", top)
	intro_inset.add_theme_constant_override("margin_bottom", top)
	var room: float = size.y * 0.9 - CARD_PADDING
	var chrome: float = intro_title.get_combined_minimum_size().y + _start_height() + float(intro_column.get_theme_constant("separation")) * 2.0
	intro_card.custom_minimum_size.x = size.x - 2.0 * side
	intro_scroll.custom_minimum_size.y = clampf(intro_body.get_combined_minimum_size().y, 0.0, maxf(room - chrome, 0.0))


func _start_height() -> float:
	return intro_start.get_combined_minimum_size().y


## Heading: one line that shrinks to fit beside the Menu button, never breaking a word.
func _fit_title() -> void:
	if header_title == null or menu_button == null:
		return
	var font: Font = header_title.get_theme_font("font")
	var avail: float = size.x - 2.0 * SIDE_MARGIN - menu_button.custom_minimum_size.x - SEPARATION
	var px: int = theme.get_font_size("font_size", "TitleLabel")
	while px > MIN_TITLE_PX and font.get_string_size(Copy.APP_NAME, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > avail:
		px -= 1
	header_title.add_theme_font_size_override("font_size", px)


## Menu: back button, navigation and the course, settings and help views.
func _build_menu_layer() -> void:
	menu_layer = PanelContainer.new()
	menu_layer.set_anchors_preset(Control.PRESET_FULL_RECT)
	menu_layer.offset_left = SIDE_MARGIN
	menu_layer.offset_right = -SIDE_MARGIN
	menu_layer.offset_top = PAGE_MARGIN
	menu_layer.offset_bottom = -PAGE_MARGIN
	add_child(menu_layer)
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", SEPARATION)
	menu_layer.add_child(column)
	column.add_child(_title_label(Copy.MENU_TITLE))
	column.add_child(_button(Copy.BUTTON_BACK, _on_back_pressed))
	menu_restart = _button(Copy.BUTTON_RESTART, _ask_restart)
	column.add_child(menu_restart)
	restart_confirm = VBoxContainer.new()
	restart_confirm.visible = false
	restart_confirm.add_theme_constant_override("separation", SEPARATION)
	var question := _label(Copy.CONFIRM_RESTART)
	restart_confirm.add_child(question)
	restart_confirm.add_child(_button(Copy.BUTTON_CONFIRM_RESTART, _confirm_restart))
	restart_confirm.add_child(_button(Copy.BUTTON_KEEP_FLYING, _cancel_restart))
	column.add_child(restart_confirm)
	column.add_child(_nav_row())
	var scroll := _scroll()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	column.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 16)
	scroll.add_child(body)
	course_select = CourseSelect.new()
	course_select.course_chosen.connect(_on_course_chosen)
	settings = SettingsPanel.new()
	settings.text_scale_chosen.connect(_on_text_scale_chosen)
	settings.pace_chosen.connect(_on_pace_chosen)
	settings.motion_chosen.connect(_on_motion_chosen)
	settings.haptics_chosen.connect(_on_haptics_chosen)
	help_view = _help_view()
	for entry in [["courses", course_select], ["settings", settings], ["help", help_view]]:
		body.add_child(entry[1])
		menu_views[entry[0]] = entry[1]


func _nav_row() -> HFlowContainer:
	var row := HFlowContainer.new()
	row.add_theme_constant_override("h_separation", SEPARATION)
	row.add_theme_constant_override("v_separation", SEPARATION)
	for entry in [["courses", Copy.BUTTON_COURSES], ["settings", Copy.BUTTON_SETTINGS], ["help", Copy.BUTTON_HELP]]:
		var button := _button(entry[1], _show_view.bind(entry[0]))
		nav_buttons[entry[0]] = button
		row.add_child(button)
	return row


func _help_view() -> VBoxContainer:
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 12)
	column.add_child(_title_label(Copy.BUTTON_HELP))
	column.add_child(_label(Copy.HOW_TO_PLAY))
	return column


func _scroll() -> ScrollContainer:
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	scroll.vertical_scroll_mode = ScrollContainer.SCROLL_MODE_AUTO
	scroll.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return scroll


func _title_label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.theme_type_variation = &"TitleLabel"
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


func _label(text: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return label


## Buttons keep their whole label on one line so a flow row wraps whole buttons.
func _button(text: String, handler: Callable) -> Button:
	var button := Button.new()
	button.text = text
	button.custom_minimum_size = Vector2(0.0, 56.0)
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if handler.is_valid():
		button.pressed.connect(handler)
	return button
