extends Control
## Stillness Detective root. Two screens (the open case room and the case list),
## a menu and a how-to overlay, and the wiring between the pure rules, the save
## file and the room. Test hooks: apply_text_scale() and capture_play_state().

const Content = preload("res://scripts/case_content.gd")
const Rules = preload("res://scripts/case_rules.gd")
const Library = preload("res://scripts/case_library.gd")
const Progress = preload("res://scripts/progress.gd")
const Copy = preload("res://scripts/copy.gd")
const Palette = preload("res://scripts/palette.gd")
const ThemeBuilder = preload("res://scripts/theme_builder.gd")
const RoomView = preload("res://scripts/room_view.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const CaseFile = preload("res://scripts/case_file.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const MARGIN: int = 16
const TOUCH_HEIGHT: float = 52.0
const ROOM_SHARE: float = 0.62
const SEED_RANGE: int = 1000000
const STIR_PEAK: float = 0.1
const CARD_PAD: float = 12.0
const CARD_MAX_WIDTH: float = 560.0
const CAPTURE_SEED: int = 1000

var data: Dictionary = {}
var state: Dictionary = {}
var spec: Dictionary = {}
var eyes_closed: bool = false
var text_scale: float = 1.0
var screen: String = "room"
var _feedback: String = ""
var _last_found: int = 0

var title_label: Label
var case_title: Label
var side_column: VBoxContainer
var scroll: ScrollContainer
var room_page: VBoxContainer
var cases_page: VBoxContainer
var cases_list: VBoxContainer
var cases_header: Label
var body: BoxContainer
var room: RoomView
## Safe-area frame that holds every page (tests inset it to mimic a notch).
var content: Control
var eyes_button: Button
var status_label: Label
var progress_bar: ProgressBar
var hint_label: Label
var notebook_label: Label
var note_label: Label
var close_note_button: Button
var answer_box: VBoxContainer
var option_buttons: Array[Button] = []
var feedback_label: Label
var closing_label: Label
var next_button: Button
var case_list_button: Button
var scrim: ColorRect
var menu_panel: PanelContainer
var pace_button: Button
var pace_label: Label
var scale_button: Button
var motion_button: Button
var hc_button: Button
var sound_button: Button
var haptics_button: Button
var how_panel: PanelContainer
var how_dismiss: Button
var case_file_panel: PanelContainer
var case_file_title: Label
var case_file_body: Label
var backdrop: ColorRect


func _ready() -> void:
	anchor_right = 1.0
	anchor_bottom = 1.0
	_build_ui()
	data = Progress.load_saved()
	apply_text_scale(float(data["text_scale"]))
	_open_case(String(data["current"]))
	if not bool(data["seen_how_to"]):
		_open_overlay(how_panel)
	_refresh()
	resized.connect(_relayout)
	## On a device the safe-area inset is applied after the first layout, which
	## shrinks the scroll without resizing the root; re-fit the room whenever the
	## scroll itself changes size (on desktop the inset is zero, so this never showed).
	scroll.resized.connect(_queue_relayout)
	call_deferred("_relayout")


func _process(delta: float) -> void:
	if state.is_empty() or screen != "room" or _overlay_open():
		return
	var input: Dictionary = room.sample_input(eyes_closed)
	_advance(minf(delta, Content.MAX_DT), input)


## Scales every font and touch target. Called by the layout tests and by the menu.
func apply_text_scale(scale_value: float) -> void:
	text_scale = scale_value
	theme = ThemeBuilder.build(scale_value, bool(data.get("high_contrast", false)))
	if backdrop != null:
		backdrop.color = Palette.colors(bool(data.get("high_contrast", false)))["paper"]
	for button in find_children("*", "Button", true, false):
		(button as Button).custom_minimum_size.y = TOUCH_HEIGHT * maxf(1.0, scale_value)
	_relayout()


## Dismisses overlays and shows the first case with a few seconds of stillness
## so the settle ring is visible. Saves nothing.
func capture_play_state() -> void:
	_close_overlays()
	_show_screen("room")
	spec = Library.get_case(Content.DEFAULT_CASE)
	state = Rules.new_case(CAPTURE_SEED, "standard", Content.DEFAULT_CASE)
	room.set_case(spec)
	room.show_solved(false)
	eyes_closed = false
	var resting: Dictionary = {"touching": false, "focus": Content.SETTLE_ANCHOR, "eyes_closed": false}
	for i in range(40):
		state = Rules.step(state, 0.1, resting)["state"]
	_refresh()


func _build_ui() -> void:
	theme = ThemeBuilder.build(1.0)
	backdrop = ColorRect.new()
	backdrop.color = Palette.PAPER
	_fill(backdrop)
	add_child(backdrop)

	content = Control.new()
	_fill(content)
	add_child(content)
	SafeArea.attach(content)

	var margin := MarginContainer.new()
	_fill(margin)
	for side in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + side, MARGIN)
	content.add_child(margin)

	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	margin.add_child(column)
	var header := HBoxContainer.new()
	header.add_theme_constant_override("separation", 12)
	column.add_child(header)
	title_label = _label(Copy.APP_TITLE, "HeaderLabel")
	header.add_child(title_label)
	var menu_button := _button("Menu")
	menu_button.autowrap_mode = TextServer.AUTOWRAP_OFF
	menu_button.custom_minimum_size.x = 96.0
	menu_button.size_flags_horizontal = Control.SIZE_SHRINK_END
	menu_button.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	menu_button.pressed.connect(_open_menu)
	header.add_child(menu_button)

	## A plain Control holds the scroll so the page's height never feeds back
	## into the header and room sizes.
	var holder := Control.new()
	holder.size_flags_vertical = Control.SIZE_EXPAND_FILL
	holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	column.add_child(holder)
	scroll = ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	_fill(scroll)
	holder.add_child(scroll)
	var page := VBoxContainer.new()
	page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	page.add_theme_constant_override("separation", 12)
	scroll.add_child(page)
	_build_room_page(page)
	_build_cases_page(page)

	scrim = ColorRect.new()
	scrim.color = Palette.SCRIM
	scrim.mouse_filter = Control.MOUSE_FILTER_STOP
	scrim.visible = false
	_fill(scrim)
	add_child(scrim)
	_build_menu(self)
	_build_how_to(self)
	_build_case_file(self)


func _build_room_page(page: VBoxContainer) -> void:
	room_page = VBoxContainer.new()
	room_page.add_theme_constant_override("separation", 10)
	page.add_child(room_page)
	body = BoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 14)
	case_title = _label("", "")
	room_page.add_child(case_title)
	room_page.move_child(case_title, 0)
	room_page.add_child(body)
	room = RoomView.new()
	body.add_child(room)

	var side := VBoxContainer.new()
	side.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	side.add_theme_constant_override("separation", 10)
	body.add_child(side)
	side_column = side
	eyes_button = _button("Close eyes")
	eyes_button.toggle_mode = true
	eyes_button.toggled.connect(_on_eyes_toggled)
	eyes_button.add_to_group("primary")
	side.add_child(eyes_button)
	status_label = _label("", "")
	side.add_child(status_label)
	progress_bar = ProgressBar.new()
	progress_bar.max_value = 100.0
	progress_bar.show_percentage = false
	progress_bar.custom_minimum_size = Vector2(0.0, 24.0)
	side.add_child(progress_bar)
	hint_label = _label("", "HintLabel")
	hint_label.visible = false
	side.add_child(hint_label)
	feedback_label = _label("", "HintLabel")
	side.add_child(feedback_label)
	notebook_label = _label("", "")
	side.add_child(notebook_label)
	note_label = _label("", "")
	side.add_child(note_label)
	close_note_button = _button("Close note")
	close_note_button.pressed.connect(_on_close_note_pressed)
	side.add_child(close_note_button)
	_build_answers(side)
	closing_label = _label("", "")
	closing_label.visible = false
	side.add_child(closing_label)
	next_button = _button("Next case")
	next_button.visible = false
	next_button.pressed.connect(_on_next_pressed)
	side.add_child(next_button)
	case_list_button = _button("Case list")
	case_list_button.pressed.connect(_on_case_list_pressed)
	side.add_child(case_list_button)


func _build_answers(side: VBoxContainer) -> void:
	answer_box = VBoxContainer.new()
	answer_box.visible = false
	answer_box.add_theme_constant_override("separation", 8)
	side.add_child(answer_box)
	for i in range(3):
		var button := _button("")
		button.pressed.connect(_on_option_pressed.bind(i))
		option_buttons.append(button)
		answer_box.add_child(button)


func _build_cases_page(page: VBoxContainer) -> void:
	cases_page = VBoxContainer.new()
	cases_page.visible = false
	cases_page.add_theme_constant_override("separation", 10)
	page.add_child(cases_page)
	cases_header = _label("", "HeaderLabel")
	cases_page.add_child(cases_header)
	cases_page.add_child(_label("Choose a case. A locked case opens when the one before it is solved.", "SmallLabel"))
	var back := _button("Back to the room")
	back.pressed.connect(_show_screen.bind("room"))
	cases_page.add_child(back)
	cases_list = VBoxContainer.new()
	cases_list.add_theme_constant_override("separation", 10)
	cases_page.add_child(cases_list)


func _build_menu(parent: Control) -> void:
	menu_panel = PanelContainer.new()
	_inset(menu_panel)
	menu_panel.visible = false
	parent.add_child(menu_panel)
	var menu_scroll := ScrollContainer.new()
	menu_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	menu_panel.add_child(menu_scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	menu_scroll.add_child(box)
	box.add_child(_label("Menu", "TitleLabel"))
	var cases := _button("Cases")
	cases.pressed.connect(_on_case_list_pressed)
	box.add_child(cases)
	var how := _button("How to play")
	how.pressed.connect(_on_how_to_pressed)
	box.add_child(how)
	pace_button = _button("")
	pace_button.pressed.connect(_on_pace_pressed)
	box.add_child(pace_button)
	pace_label = _label("", "SmallLabel")
	box.add_child(pace_label)
	scale_button = _button("")
	scale_button.pressed.connect(_on_scale_pressed)
	box.add_child(scale_button)
	motion_button = _button("")
	motion_button.pressed.connect(_on_motion_pressed)
	box.add_child(motion_button)
	hc_button = _button("")
	hc_button.pressed.connect(_on_contrast_pressed)
	box.add_child(hc_button)
	sound_button = _button("")
	sound_button.pressed.connect(_on_sound_pressed)
	box.add_child(sound_button)
	haptics_button = _button("")
	haptics_button.pressed.connect(_on_haptics_pressed)
	box.add_child(haptics_button)
	# Usage statistics switch; builds without telemetry config add nothing.
	var share: BaseButton = Telemetry.switch_in(box)
	if share != null:
		share.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		share.add_theme_color_override("font_hover_pressed_color", share.get_theme_color("font_color"))
	var restart := _button("Restart this case")
	restart.pressed.connect(_on_restart_pressed)
	box.add_child(restart)
	var close := _button("Close menu")
	close.pressed.connect(_close_overlays)
	box.add_child(close)


func _build_how_to(parent: Control) -> void:
	how_panel = PanelContainer.new()
	how_panel.visible = false
	parent.add_child(how_panel)
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 12)
	how_panel.add_child(box)
	box.add_child(_label(Copy.HOW_TO_TITLE, "TitleLabel"))
	var text_scroll := ScrollContainer.new()
	text_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	text_scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	box.add_child(text_scroll)
	text_scroll.add_child(_label(Copy.HOW_TO_PLAY, ""))
	how_dismiss = _button("Got it")
	how_dismiss.add_to_group("primary")
	how_dismiss.pressed.connect(_on_how_dismissed)
	box.add_child(how_dismiss)


## The how-to card is centred, as wide as 560 px allows and as tall as its text
## needs, never more than 90% of the screen in either direction. At large text
## the text area scrolls inside the card; the dismiss button never scrolls.
func _place_how_card() -> void:
	if how_panel == null:
		return
	var width: float = minf(size.x * 0.9, CARD_MAX_WIDTH)
	var inner: float = maxf(width - 2.0 * CARD_PAD - 16.0, 80.0)
	var per_line: float = maxf(inner / (10.5 * text_scale), 1.0)
	var lines: float = ceilf(float(Copy.HOW_TO_PLAY.length()) / per_line)
	var button: float = TOUCH_HEIGHT * maxf(1.0, text_scale)
	var wanted: float = 2.0 * CARD_PAD + 40.0 * text_scale + 12.0 + lines * 34.0 * text_scale + 12.0 + button + 12.0
	var height: float = minf(size.y * 0.9, wanted)
	how_panel.anchor_left = 0.5
	how_panel.anchor_right = 0.5
	how_panel.anchor_top = 0.5
	how_panel.anchor_bottom = 0.5
	how_panel.offset_left = -width * 0.5
	how_panel.offset_right = width * 0.5
	how_panel.offset_top = -height * 0.5
	how_panel.offset_bottom = height * 0.5


## The case file is a modal panel like the menu: the case title, then the
## evidence and finding as plain text. Closing it returns to the case list.
func _build_case_file(parent: Control) -> void:
	case_file_panel = PanelContainer.new()
	_inset(case_file_panel)
	case_file_panel.visible = false
	parent.add_child(case_file_panel)
	var file_scroll := ScrollContainer.new()
	file_scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	case_file_panel.add_child(file_scroll)
	var box := VBoxContainer.new()
	box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	box.add_theme_constant_override("separation", 10)
	file_scroll.add_child(box)
	case_file_title = _label("", "TitleLabel")
	box.add_child(case_file_title)
	case_file_body = _label("", "")
	box.add_child(case_file_body)
	var close := _button(Copy.CASE_FILE_CLOSE)
	close.pressed.connect(_close_overlays)
	box.add_child(close)


func _open_case_file(case_id: String) -> void:
	var file_spec: Dictionary = Library.get_case(case_id)
	if file_spec.is_empty():
		return
	var title: String = String(file_spec["title"])
	case_file_title.text = title
	## The title is already the panel heading, so the body starts after it.
	case_file_body.text = CaseFile.as_text(file_spec).substr(title.length()).strip_edges()
	_open_overlay(case_file_panel)


## Menu overlays cover 90% of the screen in each direction, centred.
func _inset(panel: Control) -> void:
	panel.anchor_left = 0.05
	panel.anchor_right = 0.95
	panel.anchor_top = 0.05
	panel.anchor_bottom = 0.95


var _relayout_queued: bool = false


func _queue_relayout() -> void:
	if _relayout_queued:
		return
	_relayout_queued = true
	call_deferred("_run_queued_relayout")


func _run_queued_relayout() -> void:
	_relayout_queued = false
	_relayout()


func _relayout() -> void:
	if scroll == null or body == null:
		return
	var landscape: bool = size.x > size.y
	body.vertical = not landscape
	## The case name sits above the room in portrait and heads the side column in
	## landscape, so the room gets the full height it needs.
	var home: Node = side_column if landscape else room_page
	if case_title.get_parent() != home:
		case_title.get_parent().remove_child(case_title)
		home.add_child(case_title)
		home.move_child(case_title, 0)
	var avail_w: float = maxf(scroll.size.x, 1.0)
	var avail_h: float = maxf(scroll.size.y, 1.0)
	var ratio: float = Content.ROOM_SIZE.y / Content.ROOM_SIZE.x
	if landscape:
		var room_h: float = maxf(avail_h - 8.0, 120.0)
		room.custom_minimum_size = Vector2(room_h / ratio, room_h)
		room.size_flags_horizontal = Control.SIZE_FILL
	else:
		room.custom_minimum_size = Vector2(0.0, minf(avail_w * ratio, avail_h * ROOM_SHARE))
		room.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	room.size_flags_vertical = Control.SIZE_SHRINK_BEGIN
	room.queue_redraw()
	_place_how_card()


func _open_case(case_id: String) -> void:
	spec = Library.get_case(case_id)
	if spec.is_empty():
		spec = Library.get_case(Content.DEFAULT_CASE)
	var id: String = String(spec["id"])
	data["current"] = id
	state = Progress.restore_state(data, id)
	room.set_case(spec)
	room.show_solved(bool(state["solved"]))
	eyes_closed = false
	eyes_button.set_pressed_no_signal(false)
	_feedback = ""
	_last_found = Rules.revealed_clues(state).size()
	case_title.text = "Case %d: %s" % [Library.index_of(id) + 1, String(spec["title"])]
	_sync_options()
	_show_screen("room")
	_save()
	_refresh()


func _show_screen(name: String) -> void:
	screen = name
	room_page.visible = name == "room"
	cases_page.visible = name == "cases"
	if name == "cases":
		_build_case_list()


func _build_case_list() -> void:
	for child in cases_list.get_children():
		cases_list.remove_child(child)
		child.free()
	cases_header.text = Copy.CASES_CLOSED % [CaseFile.closed_count(data), Library.all().size()]
	for case_data in Library.all():
		var id: String = String(case_data["id"])
		var entry: Dictionary = data["cases"][id]
		var unlocked: bool = (data["unlocked"] as Array).has(id)
		var found: int = (entry["revealed"] as Array).size()
		var total: int = (case_data["clues"] as Array).size()
		var label: String = "Case %d: %s. " % [Library.index_of(id) + 1, String(case_data["title"])]
		if not unlocked:
			label += Copy.LOCKED_TEXT
		elif bool(entry["solved"]):
			label += "Solved."
		else:
			label += "%d of %d clues found." % [found, total]
		var button := _button(label)
		button.disabled = not unlocked
		button.pressed.connect(_open_case.bind(id))
		cases_list.add_child(button)
		if unlocked and bool(entry["solved"]):
			var file_button := _button(Copy.CASE_FILE_BUTTON)
			file_button.pressed.connect(_open_case_file.bind(id))
			cases_list.add_child(file_button)


## Moves the rules forward by dt seconds with the given input. Shows the stir
## message when a hold that was building is knocked back to zero.
func _advance(dt: float, input: Dictionary) -> void:
	var active: String = Rules.active_clue(state)
	var peak: float = Rules.progress_ratio(state, active) if active != "" else 0.0
	var before: int = Rules.revealed_clues(state).size()
	var result: Dictionary = Rules.step(state, dt, input)
	if not bool(result["ok"]):
		return
	state = result["state"]
	if Rules.revealed_clues(state).size() != before:
		_feedback = ""
		_save()
		_play_feedback("clue")
	elif active != "" and peak >= STIR_PEAK and Rules.progress_ratio(state, active) == 0.0:
		_feedback = Copy.STIRRED_TEXT
	elif _feedback == Copy.STIRRED_TEXT and active != "":
		_feedback = ""
	_refresh()


func _refresh() -> void:
	if spec.is_empty() or state.is_empty():
		return
	var solved: bool = bool(state["solved"])
	var active: String = Rules.active_clue(state)
	var peak: float = Rules.progress_ratio(state, active) if active != "" else 0.0
	var found: int = Rules.revealed_clues(state).size()
	var total: int = (spec["clues"] as Array).size()
	room.state = state
	room.eyes_closed = eyes_closed
	room.reduce_motion = bool(data["reduce_motion"])
	room.high_contrast = bool(data.get("high_contrast", false))
	room.accessibility_name = "%s. %d of %d clues found.%s" % [String(spec["title"]), found, total,
		" Eyes closed." if eyes_closed else ""]
	progress_bar.value = peak * 100.0
	status_label.text = _status_text(active, peak)
	var level: int = Rules.hint_level(state)
	hint_label.visible = level > 0 and not solved
	if hint_label.visible:
		hint_label.text = String(Copy.HINTS[level - 1])
	feedback_label.text = _feedback
	notebook_label.text = _notebook_text()
	note_label.text = _note_text()
	close_note_button.disabled = String(state["open_note"]) == ""
	for button in option_buttons:
		button.disabled = solved
	closing_label.visible = solved
	closing_label.text = String(spec["closing"])
	## While an overlay is open the page's own buttons are hidden, so the modal
	## panel never sits on top of a live button. The board stays visible.
	var modal: bool = _overlay_open()
	eyes_button.visible = not modal
	close_note_button.visible = not modal
	case_list_button.visible = not modal
	answer_box.visible = not modal and Rules.is_complete(state)
	next_button.visible = not modal and solved and Library.next_id(String(spec["id"])) != ""
	eyes_button.text = "Open eyes" if eyes_closed else "Close eyes"
	_refresh_menu()
	room.queue_redraw()


func _status_text(active: String, peak: float) -> String:
	if state["solved"]:
		return Copy.SOLVED_STATUS
	if active == "":
		return Copy.IDLE_TEXT
	var clue: Dictionary = spec["clue_index"][active]
	return "Progress %d%%. %s" % [roundi(peak * 100.0), String(clue["cue"])]


func _notebook_text() -> String:
	var found: Array = Rules.revealed_clues(state)
	if found.is_empty():
		return Copy.NOTEBOOK_EMPTY
	var titles: PackedStringArray = []
	for id in found:
		titles.append(String(spec["clue_index"][String(id)]["title"]))
	return "Notebook, %d of %d: %s" % [found.size(), (spec["clues"] as Array).size(), "; ".join(titles)]


func _note_text() -> String:
	var open: String = String(state["open_note"])
	if open == "":
		return Copy.NOTE_EMPTY
	var clue: Dictionary = spec["clue_index"][open]
	return "%s\n%s" % [String(clue["title"]), String(clue["note"])]


func _sync_options() -> void:
	var order: Array = state["options"]
	for i in range(option_buttons.size()):
		var text: String = ""
		for option in spec["options"]:
			if String(option["id"]) == String(order[i]):
				text = String(option["text"])
		option_buttons[i].text = text


func _refresh_menu() -> void:
	if pace_button == null:
		return
	var gentle: bool = String(data["pace"]) == "gentle"
	pace_button.text = "Setting: " + ("Gentle" if gentle else "Standard")
	pace_label.text = _pace_text(gentle)
	scale_button.text = "Text size: %d%%" % roundi(text_scale * 100.0)
	motion_button.text = "Reduce motion: " + ("on" if bool(data["reduce_motion"]) else "off")
	hc_button.text = "High contrast: " + ("on" if bool(data.get("high_contrast", false)) else "off")
	sound_button.text = "Sound: " + ("on" if _sound_on() else "off")
	haptics_button.text = "Vibration: " + ("on" if _haptics_on() else "off")


func _pace_text(gentle: bool) -> String:
	var rules: Dictionary = Rules.PACE_RULES["gentle" if gentle else "standard"]
	if gentle:
		var shorter: int = roundi((1.0 - float(rules["time_scale"])) * 100.0)
		return "Gentle: holds are %d%% shorter. Movement under %d px is fine. A lift under %.2f s keeps watch and lean progress. A single stray halves progress; strays close together restart it." % [shorter, roundi(float(rules["jitter"])), float(rules["lift_grace"])]
	return "Standard: holds as written. Movement over %d px, or a lift over %.2f s on watch or lean, restarts a hold." % [roundi(float(rules["jitter"])), float(rules["lift_grace"])]


func _save() -> void:
	if state.is_empty():
		return
	data["cases"][String(state["case_id"])] = Progress.case_entry(state)
	Progress.save(data)


func _clue_title(id: String) -> String:
	return String(spec["clue_index"][id]["title"])


func _on_eyes_toggled(on: bool) -> void:
	eyes_closed = on
	_refresh()


func _on_close_note_pressed() -> void:
	var result: Dictionary = Rules.close_note(state)
	if result["ok"]:
		state = result["state"]
		_refresh()


func _on_option_pressed(index: int) -> void:
	var result: Dictionary = Rules.answer(state, index)
	if not bool(result["ok"]):
		_feedback = Copy.EARLY_TEXT
	elif bool(result["correct"]):
		state = result["state"]
		_feedback = Copy.CORRECT_TEXT
		room.play_solve(bool(data["reduce_motion"]))
		_unlock_next()
		_save()
		_play_feedback("solve")
	else:
		_feedback = Copy.WRONG_TEXT
		_play_feedback("wrong")
	_refresh()


func _play_feedback(event: String) -> void:
	Feedback.play(event, self, _sound_on(), _haptics_on())


func _sound_on() -> bool:
	return bool(data.get("sound", true))


func _haptics_on() -> bool:
	return bool(data.get("haptics", true))


func _on_sound_pressed() -> void:
	data["sound"] = not _sound_on()
	_save()
	_refresh()


func _on_haptics_pressed() -> void:
	data["haptics"] = not _haptics_on()
	_save()
	_refresh()


func _unlock_next() -> void:
	var next: String = Library.next_id(String(spec["id"]))
	if next != "" and not (data["unlocked"] as Array).has(next):
		(data["unlocked"] as Array).append(next)


func _on_next_pressed() -> void:
	var next: String = Library.next_id(String(spec["id"]))
	if next != "" and (data["unlocked"] as Array).has(next):
		_open_case(next)
		_play_feedback("next")


func _on_case_list_pressed() -> void:
	_close_overlays()
	_show_screen("cases")


func _on_restart_pressed() -> void:
	_close_overlays()
	var id: String = String(spec["id"])
	state = Rules.new_case(randi_range(0, SEED_RANGE), String(data["pace"]), id)
	room.show_solved(false)
	_sync_options()
	eyes_closed = false
	eyes_button.set_pressed_no_signal(false)
	_last_found = 0
	_feedback = Copy.RESTART_TEXT
	_show_screen("room")
	_save()
	_refresh()


func _on_pace_pressed() -> void:
	var next_pace: String = "standard" if String(data["pace"]) == "gentle" else "gentle"
	var result: Dictionary = Rules.set_pace(state, next_pace)
	if result["ok"]:
		state = result["state"]
		data["pace"] = next_pace
		_save()
		_refresh()


func _on_scale_pressed() -> void:
	var steps: Array = Progress.TEXT_SCALES
	var next_scale: float = float(steps[(steps.find(text_scale) + 1) % steps.size()])
	apply_text_scale(next_scale)
	data["text_scale"] = next_scale
	_save()
	_refresh()


func _on_motion_pressed() -> void:
	data["reduce_motion"] = not bool(data["reduce_motion"])
	_save()
	_refresh()


func _on_contrast_pressed() -> void:
	data["high_contrast"] = not bool(data.get("high_contrast", false))
	apply_text_scale(text_scale)
	_save()
	_refresh()


func _on_how_to_pressed() -> void:
	_open_overlay(how_panel)


func _on_how_dismissed() -> void:
	data["seen_how_to"] = true
	_close_overlays()
	_save()


func _open_menu() -> void:
	_refresh_menu()
	_open_overlay(menu_panel)


func _open_overlay(panel: Control) -> void:
	room.release_touch()
	_place_how_card()
	scrim.visible = true
	panel.visible = true
	_refresh()


func _close_overlays() -> void:
	scrim.visible = false
	menu_panel.visible = false
	how_panel.visible = false
	case_file_panel.visible = false
	if not spec.is_empty():
		_refresh()


func _overlay_open() -> bool:
	return menu_panel.visible or how_panel.visible or case_file_panel.visible


func _label(text: String, variation: String) -> Label:
	var label := Label.new()
	label.text = text
	label.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	label.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if variation != "":
		label.theme_type_variation = variation
	return label


func _button(text: String) -> Button:
	var button := Button.new()
	button.text = text
	button.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	button.custom_minimum_size = Vector2(0.0, TOUCH_HEIGHT * maxf(1.0, text_scale))
	button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return button


func _fill(control: Control) -> void:
	control.set_anchors_preset(Control.PRESET_FULL_RECT)
