extends Control

const Rules = preload("res://scripts/rules.gd")
const Board = preload("res://scripts/board.gd")
const PAPER = Color("#F5F0E1")
const INK = Color("#233F40")
const ACCENT = Color("#985125")
const SAVE = "user://stickwright_v1.cfg"

var puzzles: Array = []
var index := 0
var practice := 0
var daily := false
var day := 0
var mask := 0
var selected := -1
var solved := false
var large := false
var completed: Dictionary = {}
var save_error := false
var board: Board
var heading: Label
var caption: Label
var status: Label
var hint_button: Button
var reset_button: Button
var daily_button: Button
var next_button: Button
var text_button: Button
var share_button: Button

func _ready() -> void:
	puzzles = Rules.load_puzzles()
	load_progress()
	build_ui()
	if puzzles.is_empty():
		status.text = "Content could not be loaded."
		return
	load_round(clampi(practice, 0, puzzles.size()-1))

func label(value: String, font_size: int) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", font_size)
	l.add_theme_color_override("font_color", INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func button(value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 50
	b.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#FFFAEF") if state == "normal" else Color("#E5DBC4")
		s.border_color = INK
		s.set_border_width_all(3 if state == "focus" else 1)
		s.set_corner_radius_all(10)
		b.add_theme_stylebox_override(state, s)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
		b.add_theme_color_override(key, INK)
	b.pressed.connect(action)
	return b

func build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side, 14)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	scroll.add_child(body)
	var brand := label("STICKWRIGHT   /   THE SQUARE WORKSHOP", 16)
	brand.add_theme_color_override("font_color", ACCENT)
	body.add_child(brand)
	heading = label("Move one stick.", 29)
	body.add_child(heading)
	caption = label("", 18)
	body.add_child(caption)
	var center := CenterContainer.new()
	body.add_child(center)
	board = Board.new()
	center.add_child(board)
	board.edge_pressed.connect(tap_edge)
	status = label("", 20)
	status.custom_minimum_size.y = 65
	body.add_child(status)
	var row := HBoxContainer.new()
	body.add_child(row)
	hint_button = button("Free hint", hint)
	reset_button = button("Reset", reset)
	for b in [hint_button, reset_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	next_button = button("Next puzzle", next_round)
	body.add_child(next_button)
	var row2 := HBoxContainer.new()
	body.add_child(row2)
	daily_button = button("Daily", toggle_daily)
	text_button = button("Larger text", toggle_text)
	for b in [daily_button, text_button]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row2.add_child(b)
	share_button = button("Copy puzzle for a friend", share)
	body.add_child(share_button)
	body.add_child(label("Count all complete squares: small, medium and large. Tap a stick, then a dotted edge. No timer.", 16))
	apply_text_size()

func key() -> String:
	return ("daily:%d:" % day if daily else "practice:") + str(int(puzzles[index]["id"]))

func load_round(i: int) -> void:
	if puzzles.is_empty():
		return
	index = posmod(i,puzzles.size())
	if not daily:
		practice = index
		save_progress()
	reset()
	
func reset() -> void:
	if puzzles.is_empty():
		return
	mask = int(puzzles[index]["mask"])
	selected = -1
	solved = false
	share_button.text = "Copy puzzle for a friend"
	update_view("Tap any wooden stick to pick it up.")

func update_view(message: String) -> void:
	var p: Dictionary = puzzles[index]
	heading.text = "Make %d squares." % int(p["target"])
	caption.text = ("%s · Now %d squares" % ["Daily" if daily else "Practice %02d/%02d" % [index+1,puzzles.size()], Rules.count_squares(mask)]) + (" · Solved before" if completed.has(key()) and not solved else "")
	board.display(mask, selected, solved)
	status.text = message + ("\nProgress could not be saved." if save_error else "")
	hint_button.disabled = solved
	daily_button.text = "Practice" if daily else "Daily"
	next_button.text = "Back to practice" if daily else "Next puzzle"

func tap_edge(id: int) -> void:
	if puzzles.is_empty() or solved or id < 0 or id >= 24:
		return
	if (mask & (1 << id)) != 0:
		selected = -1 if selected == id else id
		update_view("Tap a dotted edge to place it." if selected >= 0 else "Pick a wooden stick.")
		return
	if selected < 0:
		update_view("Pick up a wooden stick first.")
		return
	var next := Rules.move(mask, selected, id)
	if next < 0:
		return
	var found := Rules.count_squares(next)
	if found == int(puzzles[index]["target"]):
		mask = next
		selected = -1
		solved = true
		completed[key()] = true
		save_progress()
		update_view("Exactly %d squares. One beautiful move!" % found)
	else:
		selected = -1
		update_view("That move makes %d squares. Try another; the board is restored." % found)

func hint() -> void:
	if puzzles.is_empty() or solved:
		return
	var moves := Rules.solutions(mask, int(puzzles[index]["target"]))
	if moves.is_empty():
		return
	selected = moves[0].x
	update_view("Hint: this highlighted stick is the one to move.")

func next_round() -> void:
	if puzzles.is_empty():
		return
	if daily:
		toggle_daily()
	else:
		load_round(index+1)

func toggle_daily() -> void:
	if puzzles.is_empty():
		return
	daily = not daily
	if daily:
		var now := int(Time.get_unix_time_from_system())
		day = floori(float(now)/86400.0)
		load_round(Rules.daily_index(now,puzzles.size()))
	else:
		load_round(practice)

func apply_text_size() -> void:
	heading.add_theme_font_size_override("font_size", 34 if large else 29)
	caption.add_theme_font_size_override("font_size", 22 if large else 18)
	status.add_theme_font_size_override("font_size", 24 if large else 20)
	text_button.text = "Standard text" if large else "Larger text"

func toggle_text() -> void:
	large = not large
	apply_text_size()
	save_progress()

func share() -> void:
	if puzzles.is_empty():
		return
	DisplayServer.clipboard_set(Rules.challenge(puzzles[index]))
	share_button.text = "Copied. Paste into a chat."

func load_progress() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE) != OK or c.get_value("state","version",0) != 1:
		return
	var data = c.get_value("state","completed",{})
	if data is Dictionary:
		completed = data
	practice = int(c.get_value("state","practice",0))
	large = bool(c.get_value("state","large",false))

func save_progress() -> void:
	var c := ConfigFile.new()
	c.set_value("state","version",1)
	c.set_value("state","completed",completed)
	c.set_value("state","practice",practice)
	c.set_value("state","large",large)
	var tmp := SAVE+".tmp"
	save_error = c.save(tmp) != OK
	if not save_error:
		save_error = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE)) != OK
