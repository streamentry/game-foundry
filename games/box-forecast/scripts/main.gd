extends Control

const Rules = preload("res://scripts/rules.gd")
const SAVE = "user://box_forecast_v1.cfg"
const PAPER = Color("#fff2d8")
const INK = Color("#183f40")
var puzzles: Array = []
var index := 0
var practice := 0
var daily := false
var day := 0
var mask := Rules.FULL
var selected := 0
var step := 0
var history: Array[int] = []
var solved := {}
var large := false
var note := ""
var tiles: Array[Button] = []
var roll_label: Label
var status: Label
var subtitle: Label
var confirm: Button
var next: Button
var toggle: Button
var text_size: Button
var hint_button: Button
var undo_button: Button

func label(value: String, size: int) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", PAPER)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func button(value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 52
	b.add_theme_font_size_override("font_size", 20)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = PAPER if state == "normal" else Color("#e8ca95")
		if state == "disabled":
			s.bg_color = Color("#476561")
		s.set_corner_radius_all(9)
		s.border_color = Color("#b47b3e")
		s.set_border_width_all(2 if state == "focus" else 1)
		b.add_theme_stylebox_override(state, s)
	for state in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		b.add_theme_color_override(state, INK)
	b.add_theme_color_override("font_disabled_color", PAPER)
	b.pressed.connect(action)
	return b

func _ready() -> void:
	puzzles = Rules.load_puzzles()
	load_progress()
	var background := ColorRect.new()
	background.color = INK
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left", "right", "top", "bottom"]:
		margin.add_theme_constant_override("margin_" + edge, 18)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 9)
	scroll.add_child(body)
	body.add_child(label("BOX FORECAST", 30))
	subtitle = label("", 18)
	body.add_child(subtitle)
	body.add_child(label("Close tiles that add to the current roll. See every future roll before choosing.", 19))
	roll_label = label("", 25)
	body.add_child(roll_label)
	var grid := GridContainer.new()
	grid.columns = 3
	grid.add_theme_constant_override("h_separation", 8)
	grid.add_theme_constant_override("v_separation", 8)
	body.add_child(grid)
	for i in range(9):
		var b := button(str(i + 1), tap_tile.bind(i))
		b.custom_minimum_size.y = 64
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		grid.add_child(b)
		tiles.append(b)
	status = label("", 20)
	body.add_child(status)
	confirm = button("Close selected tiles", close_tiles)
	body.add_child(confirm)
	var row := HBoxContainer.new()
	body.add_child(row)
	undo_button = button("Undo", undo)
	hint_button = button("Hint", show_hint)
	var reset := button("Restart", restart)
	for b in [undo_button, hint_button, reset]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	next = button("Next puzzle", next_puzzle)
	body.add_child(next)
	toggle = button("Daily puzzle", toggle_daily)
	body.add_child(toggle)
	text_size = button("Larger text", toggle_text)
	body.add_child(text_size)
	body.add_child(button("Copy challenge for a friend", share))
	if puzzles.is_empty():
		status.text = "No puzzles found."
		return
	index = clampi(practice, 0, puzzles.size() - 1)
	restart()

func rolls() -> Array:
	return puzzles[index]["rolls"]

func restart() -> void:
	if puzzles.is_empty():
		return
	mask = Rules.FULL
	selected = 0
	step = 0
	history.clear()
	note = ""
	refresh()

func tap_tile(i: int) -> void:
	var bit := 1 << i
	if mask & bit and step < rolls().size():
		selected ^= bit
		note = ""
		refresh()

func close_tiles() -> void:
	if puzzles.is_empty() or step >= rolls().size() or selected == 0:
		return
	if Rules.tile_sum(selected) != int(rolls()[step]) or (selected & mask) != selected:
		return
	history.append(selected)
	mask ^= selected
	selected = 0
	step += 1
	note = ""
	if mask == 0 and step == rolls().size():
		solved[progress_key()] = true
		save_progress()
	refresh()

func progress_key() -> String:
	return ("daily:%d:" % day if daily else "practice:") + str(int(puzzles[index]["id"]))

func undo() -> void:
	if history.is_empty():
		return
	mask |= int(history.pop_back())
	step -= 1
	selected = 0
	note = ""
	refresh()

func show_hint() -> void:
	if step >= rolls().size():
		return
	var move := Rules.hint(mask, rolls(), step)
	if move == 0:
		note = "No perfect ending from here. Undo a move or restart."
	else:
		selected = move
		note = "This selection leaves a route to zero. Close it when ready."
	refresh()

func refresh() -> void:
	if puzzles.is_empty():
		return
	var r := rolls()
	var ended := step >= r.size()
	var dead := not ended and Rules.legal(mask, int(r[step])).is_empty()
	var forecast := PackedStringArray()
	for i in range(step, r.size()):
		forecast.append(str(int(r[i])))
	roll_label.text = "Rolls: " + (" / ".join(forecast) if not ended else "Done")
	subtitle.text = ("Daily puzzle" if daily else "Practice") + " · %02d / %02d" % [index + 1, puzzles.size()]
	if solved.has(progress_key()):
		subtitle.text += " · solved before"
	for i in range(9):
		var bit := 1 << i
		var b := tiles[i]
		b.disabled = not (mask & bit) or ended
		b.text = ("%d ✓" % (i+1)) if selected & bit else (str(i+1) if mask & bit else "—")
		b.add_theme_font_size_override("font_size", 32 if large else 27)
	status.text = "BOX CLOSED · Perfect zero!" if ended and mask == 0 else ("No legal move. Undo or restart." if dead else ("Selected %d of %d. Remaining score %d." % [Rules.tile_sum(selected), int(r[step]), Rules.tile_sum(mask)] if not ended else "Round ended."))
	if not note.is_empty():
		status.text += "\n" + note
	status.add_theme_font_size_override("font_size", 24 if large else 20)
	roll_label.add_theme_font_size_override("font_size", 28 if large else 25)
	confirm.disabled = ended or dead or selected == 0 or (not ended and Rules.tile_sum(selected) != int(r[step]))
	undo_button.disabled = history.is_empty()
	hint_button.disabled = ended
	toggle.text = "Back to practice" if daily else "Daily puzzle"
	next.disabled = daily
	text_size.text = "Standard text" if large else "Larger text"

func next_puzzle() -> void:
	if daily or puzzles.is_empty():
		return
	index = (index + 1) % puzzles.size()
	practice = index
	save_progress()
	restart()

func toggle_daily() -> void:
	if puzzles.is_empty():
		return
	daily = not daily
	day = floori(Time.get_unix_time_from_system() / 86400.0)
	index = Rules.daily_index(day, puzzles.size()) if daily else practice
	restart()

func toggle_text() -> void:
	large = not large
	save_progress()
	refresh()

func share() -> void:
	if puzzles.is_empty():
		return
	DisplayServer.clipboard_set(Rules.challenge(puzzles[index]))
	note = "Challenge copied. Paste into a chat."
	refresh()

func load_progress() -> void:
	var c := ConfigFile.new()
	if c.load(SAVE) != OK or int(c.get_value("state","version",0)) != 1:
		return
	var stored = c.get_value("state","solved",{})
	if stored is Dictionary:
		solved = stored
	practice = int(c.get_value("state","practice",0))
	large = bool(c.get_value("state","large",false))

func save_progress() -> void:
	var c := ConfigFile.new()
	c.set_value("state","version",1)
	c.set_value("state","solved",solved)
	c.set_value("state","practice",practice)
	c.set_value("state","large",large)
	if c.save(SAVE + ".tmp") != OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) != OK:
		note = "Progress could not be saved."
