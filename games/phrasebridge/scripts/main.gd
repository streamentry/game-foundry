extends Control

const Rules = preload("res://scripts/rules.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const SAVE = "user://phrasebridge-progress-v1.json"
const INK = Color("#202E36")
const PAPER = Color("#F6F0E4")
const NAVY = Color("#193A48")
const TEAL = Color("#17665D")
const PALE = Color("#D6E8DE")
const EDGE = Color("#A5B4A7")
const OCHRE = Color("#B76A24")
var puzzles: Array = []
var records: Dictionary = {}
var mode := "daily"
var day := 0
var practice := 0
var index := 0
var active := 0
var slots: Array = ["", "", ""]
var history: Array = []
var attempts := 0
var hints := 0
var complete := false
var marks_shown := false
var reduced_motion := false
var larger_text := false
var light_tween: Tween
var links_ui: Array[Label] = []
var title: Label
var intro: Label
var status: Label
var explanation: Label
var start_label: Label
var end_label: Label
var daily_button: Button
var practice_button: Button
var check_button: Button
var hint_button: Button
var undo_button: Button
var reset_button: Button
var next_button: Button
var result_button: Button
var motion_button: Button
var text_button: Button
var slots_ui: Array[Button] = []
var bank_ui: Array[Button] = []

func _ready() -> void:
	puzzles = Rules.load_puzzles()
	if puzzles.is_empty():
		var error := Label.new()
		error.text = "Puzzle content could not be loaded."
		add_child(error)
		return
	day = int(floor(Time.get_unix_time_from_system() / 86400.0))
	_load()
	_build()
	_open("daily")

func _load() -> void:
	var file := FileAccess.open(SAVE, FileAccess.READ)
	if file == null:
		return
	var parsed = JSON.parse_string(file.get_as_text())
	if not (parsed is Dictionary):
		return
	if parsed.get("records") is Dictionary:
		records = parsed.records
		practice = clampi(int(parsed.get("practice", 0)), 0, puzzles.size() - 1)
	var settings = parsed.get("settings")
	if settings is Dictionary:
		reduced_motion = settings.get("reduced_motion") == true
		larger_text = settings.get("larger_text") == true

func _key() -> String:
	return "daily:%d" % day if mode == "daily" else "practice:%d" % index

func _save() -> void:
	records[_key()] = {"slots": slots.duplicate(), "attempts": attempts, "hints": hints}
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	if file != null:
		var settings := {"reduced_motion": reduced_motion, "larger_text": larger_text}
		file.store_string(JSON.stringify({"records": records, "practice": practice, "settings": settings}))

func _p() -> Dictionary:
	return puzzles[index]

func _open(which: String) -> void:
	mode = which
	day = int(floor(Time.get_unix_time_from_system() / 86400.0))
	index = Rules.daily_index(day, puzzles.size()) if mode == "daily" else practice
	history.clear()
	slots = ["", "", ""]
	attempts = 0
	hints = 0
	marks_shown = false
	if light_tween != null and light_tween.is_valid():
		light_tween.kill()
	for l in links_ui:
		l.modulate = Color(1, 1, 1, 1)
	var rec = records.get(_key(), {})
	if rec is Dictionary and rec.get("slots") is Array and Rules.valid_slots(_p(), rec.slots):
		slots = rec.slots.duplicate()
		attempts = maxi(0, int(rec.get("attempts", 0)))
		hints = maxi(0, int(rec.get("hints", 0)))
	complete = Rules.solved(_p(), slots)
	active = _first_empty()
	_refresh("Bridge complete." if complete else "Tap a word to fill a space. You can start from either end.")

func _first_empty() -> int:
	for i in range(3):
		if slots[i] == "":
			return i
	return 0

func _style(bg: Color, border: Color, width: int = 1) -> StyleBoxFlat:
	var box := StyleBoxFlat.new()
	box.bg_color = bg
	box.border_color = border
	box.set_border_width_all(width)
	box.set_corner_radius_all(10)
	box.content_margin_left = 12
	box.content_margin_right = 12
	box.content_margin_top = 6
	box.content_margin_bottom = 6
	return box

func _paint(b: Button, bg: Color, fg: Color, border: Color) -> void:
	b.add_theme_stylebox_override("normal", _style(bg, border))
	b.add_theme_stylebox_override("hover", _style(bg.lightened(0.05), border))
	b.add_theme_stylebox_override("pressed", _style(bg.darkened(0.09), border, 2))
	b.add_theme_stylebox_override("disabled", _style(PAPER, EDGE))
	b.add_theme_stylebox_override("focus", _style(Color.TRANSPARENT, OCHRE, 3))
	for n in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(n, fg)
	b.add_theme_color_override("font_disabled_color", Color("#52645F"))

func _button(parent: Container, copy: String, action: Callable, height: int = 48) -> Button:
	var b := Button.new()
	b.text = copy
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 18)
	b.set_meta("base_font", 18)
	b.pressed.connect(action)
	_paint(b, PAPER, INK, EDGE)
	parent.add_child(b)
	return b

func _label(parent: Container, copy: String, size_px: int, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = copy
	l.add_theme_font_size_override("font_size", size_px)
	l.set_meta("base_font", size_px)
	l.add_theme_color_override("font_color", color)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	parent.add_child(l)
	return l

func _row(parent: Container) -> HBoxContainer:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	parent.add_child(row)
	return row

func _build() -> void:
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	SafeArea.attach(scroll)
	var margins := MarginContainer.new()
	margins.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right"]:
		margins.add_theme_constant_override("margin_" + side, 18)
	for side in ["top", "bottom"]:
		margins.add_theme_constant_override("margin_" + side, 18)
	scroll.add_child(margins)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	margins.add_child(body)
	_label(body, "P H R A S E B R I D G E", 18, TEAL)
	title = _label(body, "", 30, NAVY)
	intro = _label(body, "Make four familiar phrases from five words.", 17)
	var tabs := _row(body)
	daily_button = _button(tabs, "Daily", func(): _open("daily"))
	practice_button = _button(tabs, "Practice", func(): _open("practice"))
	start_label = _label(body, "", 25, NAVY)
	start_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	links_ui.append(_link_label(body))
	for i in range(3):
		var b := _button(body, "", func(): _tap_slot(i), 48)
		slots_ui.append(b)
		links_ui.append(_link_label(body))
	end_label = _label(body, "", 25, NAVY)
	end_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_label(body, "CHOOSE THREE WORDS", 16, TEAL)
	var bank := GridContainer.new()
	bank.columns = 3
	bank.add_theme_constant_override("h_separation", 8)
	bank.add_theme_constant_override("v_separation", 8)
	body.add_child(bank)
	for i in range(6):
		var b := _button(bank, "", func(): _tap_bank(i), 54)
		bank_ui.append(b)
	status = _label(body, "", 18, NAVY)
	var moves := _row(body)
	undo_button = _button(moves, "Undo", _undo)
	hint_button = _button(moves, "Hint", _hint)
	reset_button = _button(moves, "Clear", _reset)
	check_button = _button(body, "Check bridge", _check, 54)
	_paint(check_button, TEAL, Color.WHITE, TEAL)
	explanation = _label(body, "", 18, TEAL)
	var shares := _row(body)
	_button(shares, "Copy puzzle", _share)
	result_button = _button(shares, "Copy result", _share_result)
	next_button = _button(body, "Next practice", _next)
	_label(body, "No timer • no lives • take your time", 16, TEAL)
	var settings := _row(body)
	motion_button = _button(settings, "", _toggle_motion)
	text_button = _button(settings, "", _toggle_text)
	_share_switch(body)
	_apply_text_size()

## The usage statistics switch, under the motion and text buttons (only with telemetry config).
func _share_switch(parent: Container) -> void:
	var b := Telemetry.switch_in(parent) as Button
	if b == null:
		return
	b.add_theme_font_size_override("font_size", 18)
	b.set_meta("base_font", 18)
	_paint(b, PAPER, INK, EDGE)
	b.add_theme_color_override("font_hover_pressed_color", INK)

func _link_label(parent: Container) -> Label:
	var l := _label(parent, "│", 16, TEAL)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	return l

func _light_bridge() -> void:
	if light_tween != null and light_tween.is_valid():
		light_tween.kill()
	if reduced_motion:
		for l in links_ui:
			l.modulate = Color(1, 1, 1, 1)
		return
	for l in links_ui:
		l.modulate = Color(1, 1, 1, 0)
	light_tween = create_tween()
	for i in range(links_ui.size()):
		light_tween.parallel().tween_property(links_ui[i], "modulate", Color(1, 1, 1, 1), 0.16).set_delay(i * 0.11)

func _refresh_links() -> void:
	var names := Rules.link_names(_p(), slots)
	var holds := Rules.link_status(_p(), slots)
	for i in range(links_ui.size()):
		if complete and names.size() == 4:
			links_ui[i].text = "✓  " + str(names[i])
		elif marks_shown:
			links_ui[i].text = "✓  holds" if holds[i] else "○  open"
		else:
			links_ui[i].text = "│"

func _refresh(message: String) -> void:
	var p := _p()
	if mode == "daily":
		title.text = "Today's bridge"
		intro.text = "%s · %s" % [p.id, Time.get_date_string_from_unix_time(day * 86400)]
	else:
		var done: bool = Rules.built(puzzles, records)[index]
		title.text = "Practice bridge %d/%d%s" % [index + 1, puzzles.size(), " ✓" if done else ""]
		intro.text = "%s · Bridges built: %d of %d" % [p.id, Rules.built_count(puzzles, records), puzzles.size()]
	_paint(motion_button, TEAL if reduced_motion else PAPER, Color.WHITE if reduced_motion else INK, TEAL)
	motion_button.text = "Calm motion: On" if reduced_motion else "Calm motion: Off"
	_paint(text_button, TEAL if larger_text else PAPER, Color.WHITE if larger_text else INK, TEAL)
	text_button.text = "Larger text: On" if larger_text else "Larger text: Off"
	start_label.text = "START   " + p.start
	end_label.text = p.end + "   FINISH"
	_paint(daily_button, TEAL if mode == "daily" else PAPER, Color.WHITE if mode == "daily" else INK, TEAL)
	_paint(practice_button, TEAL if mode == "practice" else PAPER, Color.WHITE if mode == "practice" else INK, TEAL)
	for i in range(3):
		var b := slots_ui[i]
		b.text = "%d   %s" % [i + 1, slots[i] if slots[i] != "" else "Choose a word"]
		b.disabled = complete
		_paint(b, PALE if i == active or complete else PAPER, INK, TEAL if i == active else EDGE)
	for i in range(6):
		var b := bank_ui[i]
		var word: String = p.bank[i]
		b.text = word
		b.disabled = complete or slots.has(word)
		_paint(b, Color.WHITE, INK, EDGE)
	status.text = message
	check_button.disabled = complete or not Rules.full(slots)
	hint_button.disabled = complete
	undo_button.disabled = complete or history.is_empty()
	reset_button.disabled = complete or slots == ["", "", ""]
	next_button.visible = mode == "practice"
	result_button.disabled = not complete
	explanation.text = ""
	if complete:
		var links := PackedStringArray(Rules.link_names(p, slots))
		explanation.text = "BRIDGE COMPLETE\n" + "  ·  ".join(links)
	_refresh_links()

func _remember() -> void:
	history.append(slots.duplicate())

func _tap_slot(i: int) -> void:
	if complete or i < 0 or i >= 3:
		return
	if slots[i] != "":
		_remember()
		slots[i] = ""
		marks_shown = false
		_save()
	active = i
	_refresh("Choose a word for space %d." % (i + 1))

func _tap_bank(i: int) -> void:
	if complete or i < 0 or i >= 6:
		return
	var word: String = _p().bank[i]
	if slots.has(word):
		return
	_remember()
	slots[active] = word
	active = _first_empty()
	marks_shown = false
	_save()
	_refresh("Check your four links." if Rules.full(slots) else "One link at a time.")

func _check() -> void:
	if complete or not Rules.full(slots):
		return
	attempts += 1
	complete = Rules.solved(_p(), slots)
	_save()
	if complete:
		_refresh("Four links. Beautifully connected.")
		_light_bridge()
		return
	marks_shown = true
	_refresh("%d of 4 links hold. Look for the open ones." % Rules.score(_p(), slots))

func _hint() -> void:
	if complete:
		return
	var answer: Array = _p().answer
	for i in range(3):
		if slots[i] != answer[i]:
			_remember()
			var previous := slots.find(answer[i])
			if previous >= 0:
				slots[previous] = ""
			slots[i] = answer[i]
			hints += 1
			active = _first_empty()
			marks_shown = false
			_save()
			_refresh("One word placed. Look at its neighboring links.")
			return
	_refresh("Your words are in place. Check the bridge.")

func _undo() -> void:
	if complete or history.is_empty():
		return
	slots = history.pop_back()
	active = _first_empty()
	marks_shown = false
	_save()
	_refresh("Last placement undone.")

func _reset() -> void:
	if complete:
		return
	_remember()
	slots = ["", "", ""]
	active = 0
	marks_shown = false
	_save()
	_refresh("Bridge cleared. Your checks and hints are kept.")

func _next() -> void:
	practice = Rules.next_unbuilt(puzzles, records, practice)
	_open("practice")
	_save()

func _toggle_motion() -> void:
	reduced_motion = not reduced_motion
	_save()
	_refresh(status.text)

func _toggle_text() -> void:
	larger_text = not larger_text
	_save()
	_apply_text_size()
	_refresh(status.text)

func _apply_text_size() -> void:
	_scale_fonts(self)

func _scale_fonts(node: Node) -> void:
	for child in node.get_children():
		if child.has_meta("base_font"):
			var base := float(child.get_meta("base_font"))
			child.add_theme_font_size_override("font_size", int(round(base * (1.2 if larger_text else 1.0))))
		_scale_fonts(child)

func _share() -> void:
	DisplayServer.clipboard_set(Rules.challenge_text(_p()))
	_refresh("Puzzle copied. Paste it into a chat; no app required.")

func _share_result() -> void:
	if complete:
		DisplayServer.clipboard_set(Rules.result_text(_p(), attempts, hints))
		_refresh("Result copied. No solution spoilers.")
