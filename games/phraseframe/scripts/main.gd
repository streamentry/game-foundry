extends Control

const Rules = preload("res://scripts/rules.gd")
const INK = Color("#253d46")
const PAPER = Color("#f8f0df")
const BRICK = Color("#9a452b")
const GREEN = Color("#286047")
const SAVE_PATH = "user://phraseframe_v1.cfg"

var puzzles: Array = []
var index := 0
var practice_index := 0
var daily := false
var day := 0
var completed: Dictionary = {}
var large := false
var choice_visible := false
var outcome := ""
var hint_visible := false
var locked := false
var save_warning := false
var body: VBoxContainer
var heading: Label
var caption: Label
var clue: Label
var status: Label
var choices: VBoxContainer
var reveal: Button
var hint_button: Button
var daily_button: Button
var next_button: Button
var text_button: Button
var share_button: Button
var answer_buttons: Array[Button] = []

func _ready() -> void:
	puzzles = Rules.load_puzzles()
	load_progress()
	build_ui()
	if puzzles.is_empty():
		status.text = "Puzzle content is unavailable."
		return
	open_puzzle(clampi(practice_index, 0, puzzles.size() - 1))

func make_label(value: String, size: int) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_color_override("font_color", INK)
	l.add_theme_font_size_override("font_size", size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func make_button(value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 54
	b.add_theme_font_size_override("font_size", 21)
	b.add_theme_color_override("font_color", INK)
	b.add_theme_color_override("font_hover_color", INK)
	b.add_theme_color_override("font_pressed_color", INK)
	b.add_theme_color_override("font_disabled_color", Color("#62747b"))
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#fffaf0") if state == "normal" else Color("#eadbc4")
		box.border_color = INK if state == "focus" else Color("#baa98d")
		box.set_border_width_all(3 if state == "focus" else 1)
		box.set_corner_radius_all(12)
		box.content_margin_left = 12
		box.content_margin_right = 12
		b.add_theme_stylebox_override(state, box)
	b.pressed.connect(action)
	return b

func build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 18)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	body = VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	var masthead := make_label("PHRASEFRAME   /   WORD PICTURES", 16)
	masthead.add_theme_color_override("font_color", BRICK)
	body.add_child(masthead)
	heading = make_label("What phrase do you see?", 29)
	body.add_child(heading)
	caption = make_label("", 18)
	body.add_child(caption)
	var card := PanelContainer.new()
	var frame := StyleBoxFlat.new()
	frame.bg_color = Color("#fffaf0")
	frame.border_color = INK
	frame.set_border_width_all(2)
	frame.set_corner_radius_all(18)
	frame.content_margin_left = 12
	frame.content_margin_right = 12
	frame.content_margin_top = 18
	frame.content_margin_bottom = 18
	card.add_theme_stylebox_override("panel", frame)
	card.custom_minimum_size.y = 170
	body.add_child(card)
	clue = make_label("", 28)
	clue.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	clue.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	clue.autowrap_mode = TextServer.AUTOWRAP_OFF
	var mono := SystemFont.new()
	mono.font_names = PackedStringArray(["DejaVu Sans Mono", "Menlo", "Consolas", "monospace"])
	clue.add_theme_font_override("font", mono)
	card.add_child(clue)
	reveal = make_button("Show three choices", show_choices)
	body.add_child(reveal)
	choices = VBoxContainer.new()
	choices.add_theme_constant_override("separation", 7)
	body.add_child(choices)
	for n in range(3):
		var b := make_button("", choose.bind(n))
		choices.add_child(b)
		answer_buttons.append(b)
	status = make_label("", 20)
	status.custom_minimum_size.y = 48
	body.add_child(status)
	hint_button = make_button("A little hint", show_hint)
	body.add_child(hint_button)
	next_button = make_button("Next picture  →", next_picture)
	body.add_child(next_button)
	var controls := HBoxContainer.new()
	controls.add_theme_constant_override("separation", 8)
	body.add_child(controls)
	daily_button = make_button("Daily", toggle_daily)
	daily_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(daily_button)
	text_button = make_button("Larger text", toggle_text)
	text_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	controls.add_child(text_button)
	share_button = make_button("Copy challenge for a friend", share_challenge)
	body.add_child(share_button)
	var foot := make_label("Think first. Tap when ready. No timer, no pressure.", 16)
	body.add_child(foot)
	apply_text_size()

func open_puzzle(new_index: int) -> void:
	index = posmod(new_index, puzzles.size())
	if not daily:
		practice_index = index
		save_progress()
	choice_visible = false
	hint_visible = false
	locked = completed.has(progress_key())
	outcome = "Solved earlier. " + str(puzzles[index]["explanation"]) if locked else ""
	choice_visible = locked
	refresh()

func progress_key() -> String:
	return ("daily:%d:" % day if daily else "practice:") + str(puzzles[index]["id"])

func refresh() -> void:
	var p: Dictionary = puzzles[index]
	caption.text = ("Daily picture · UTC day %d" % day) if daily else ("Practice · Picture %02d / %02d" % [index + 1, puzzles.size()])
	clue.text = p["clue"]
	reveal.visible = not choice_visible
	choices.visible = choice_visible
	var options := Rules.ordered_options(p)
	for n in range(answer_buttons.size()):
		answer_buttons[n].text = str(options[n])
		answer_buttons[n].disabled = locked
		if locked and Rules.is_correct(p, str(options[n])):
			answer_buttons[n].text = "✓ " + str(options[n])
	status.text = outcome if not outcome.is_empty() else ("Hint: " + str(p["hint"]) if hint_visible else "Look for position, repetition, gaps or direction.")
	if save_warning:
		status.text += "\nProgress could not be saved."
	status.add_theme_color_override("font_color", GREEN if locked else INK)
	hint_button.disabled = locked or hint_visible
	next_button.text = "Back to practice" if daily else "Next picture  →"
	daily_button.text = "Practice" if daily else "Daily"

func show_choices() -> void:
	if puzzles.is_empty():
		return
	choice_visible = true
	refresh()

func choose(n: int) -> void:
	if puzzles.is_empty() or locked or not choice_visible:
		return
	var p: Dictionary = puzzles[index]
	var options := Rules.ordered_options(p)
	if n < 0 or n >= options.size():
		return
	if Rules.is_correct(p, str(options[n])):
		locked = true
		completed[progress_key()] = true
		outcome = "Aha! " + str(p["explanation"])
		save_progress()
	else:
		outcome = "Not quite. Try another angle."
	refresh()

func show_hint() -> void:
	if puzzles.is_empty() or locked:
		return
	hint_visible = true
	outcome = ""
	refresh()

func next_picture() -> void:
	if puzzles.is_empty():
		return
	if daily:
		toggle_daily()
	else:
		open_puzzle(index + 1)

func toggle_daily() -> void:
	if puzzles.is_empty():
		return
	daily = not daily
	if daily:
		day = floori(Time.get_unix_time_from_system() / 86400.0)
		open_puzzle(Rules.daily_index(int(Time.get_unix_time_from_system()), puzzles.size()))
	else:
		open_puzzle(practice_index)

func apply_text_size() -> void:
	heading.add_theme_font_size_override("font_size", 33 if large else 29)
	caption.add_theme_font_size_override("font_size", 22 if large else 18)
	status.add_theme_font_size_override("font_size", 24 if large else 20)
	# A fixed 28px clue avoids losing spatial relations at narrow widths.
	for b in answer_buttons:
		b.add_theme_font_size_override("font_size", 24 if large else 21)
	text_button.text = "Standard text" if large else "Larger text"

func toggle_text() -> void:
	large = not large
	apply_text_size()
	save_progress()

func share_challenge() -> void:
	if puzzles.is_empty():
		return
	DisplayServer.clipboard_set(Rules.challenge(puzzles[index]))
	share_button.text = "Copied! Paste into a chat."

func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE_PATH) != OK:
		return
	if cfg.get_value("state", "version", 0) != 1:
		return
	var saved = cfg.get_value("state", "completed", {})
	if saved is Dictionary:
		completed = saved
	practice_index = int(cfg.get_value("state", "practice", 0))
	large = bool(cfg.get_value("state", "large", false))

func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state", "version", 1)
	cfg.set_value("state", "completed", completed)
	cfg.set_value("state", "practice", practice_index)
	cfg.set_value("state", "large", large)
	var temporary := SAVE_PATH + ".tmp"
	if cfg.save(temporary) != OK:
		save_warning = true
		return
	save_warning = DirAccess.rename_absolute(ProjectSettings.globalize_path(temporary), ProjectSettings.globalize_path(SAVE_PATH)) != OK
