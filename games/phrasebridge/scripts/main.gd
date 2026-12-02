extends Control

const Rules = preload("res://scripts/rules.gd")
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
	if parsed is Dictionary and parsed.get("records") is Dictionary:
		records = parsed.records
		practice = clampi(int(parsed.get("practice", 0)), 0, puzzles.size() - 1)

func _key() -> String:
	return "daily:%d" % day if mode == "daily" else "practice:%d" % index

func _save() -> void:
	records[_key()] = {"slots": slots.duplicate(), "attempts": attempts, "hints": hints}
	var file := FileAccess.open(SAVE, FileAccess.WRITE)
	if file != null:
		file.store_string(JSON.stringify({"records": records, "practice": practice}))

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
	b.pressed.connect(action)
	_paint(b, PAPER, INK, EDGE)
	parent.add_child(b)
	return b

func _label(parent: Container, copy: String, size_px: int, color: Color = INK) -> Label:
	var l := Label.new()
	l.text = copy
	l.add_theme_font_size_override("font_size", size_px)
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
	for i in range(3):
		var b := _button(body, "", func(): _tap_slot(i), 48)
		slots_ui.append(b)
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

func _refresh(message: String) -> void:
	var p := _p()
	title.text = "Today's bridge" if mode == "daily" else "Practice bridge %d/%d" % [index + 1, puzzles.size()]
	intro.text = "%s · %s" % [p.id, Time.get_date_string_from_unix_time(day * 86400)] if mode == "daily" else "%s · Four links, three choices" % p.id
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

func _remember() -> void:
	history.append(slots.duplicate())

func _tap_slot(i: int) -> void:
	if complete or i < 0 or i >= 3:
		return
	if slots[i] != "":
		_remember()
		slots[i] = ""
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
	_save()
	_refresh("Check your four links." if Rules.full(slots) else "One link at a time.")

func _check() -> void:
	if complete or not Rules.full(slots):
		return
	attempts += 1
	complete = Rules.solved(_p(), slots)
	_save()
	_refresh("Four links. Beautifully connected." if complete else "%d of 4 links match. Rearrange your words and try again." % Rules.score(_p(), slots))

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
			_save()
			_refresh("One word placed. Look at its neighboring links.")
			return
	_refresh("Your words are in place. Check the bridge.")

func _undo() -> void:
	if complete or history.is_empty():
		return
	slots = history.pop_back()
	active = _first_empty()
	_save()
	_refresh("Last placement undone.")

func _reset() -> void:
	if complete:
		return
	_remember()
	slots = ["", "", ""]
	active = 0
	_save()
	_refresh("Bridge cleared. Your checks and hints are kept.")

func _next() -> void:
	practice = (practice + 1) % puzzles.size()
	_open("practice")
	_save()

func _share() -> void:
	DisplayServer.clipboard_set(Rules.challenge_text(_p()))
	_refresh("Puzzle copied. Paste it into a chat; no app required.")

func _share_result() -> void:
	if complete:
		DisplayServer.clipboard_set(Rules.result_text(_p(), attempts, hints))
		_refresh("Result copied. No solution spoilers.")
