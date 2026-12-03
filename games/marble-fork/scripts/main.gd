extends Control

const R = preload("res://scripts/rules.gd")
const INK = Color("#263b3d")
const PAPER = Color("#eae3d4")
const SAVE = "user://marble_fork_v1.cfg"
var index := 0
var practice_index := 0
var daily := false
var target := 0
var board := 0
var selected := -1
var history: Array[int] = []
var done: Dictionary = {}
var cells: Array[Button] = []
var info: Label
var title_label: Label
var targets: Array[Button] = []
var mode_button: Button
var next_button: Button
var undo_button: Button
var share_button: Button
var message := ""

func _ready() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK and cfg.get_value("state", "version", 0) == 1:
		practice_index = clampi(int(cfg.get_value("state", "index", 0)), 0, R.BOARDS.size()-1)
		var saved = cfg.get_value("state", "done", {})
		if saved is Dictionary:
			done = saved
	build()
	open_board(practice_index)

func label(value: String, px: int) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_font_size_override("font_size", px)
	l.add_theme_color_override("font_color", INK)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func button(value: String, cb: Callable, height: int = 48) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = height
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	b.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var style := StyleBoxFlat.new()
		style.bg_color = Color("#fcf7eb") if state == "normal" else Color("#d7c9af")
		style.border_color = INK if state == "focus" else Color("#9e8e74")
		style.set_border_width_all(2)
		style.set_corner_radius_all(9)
		b.add_theme_stylebox_override(state, style)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
		b.add_theme_color_override(key, INK)
	b.pressed.connect(cb)
	return b

func build() -> void:
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge, 14)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	scroll.add_child(body)
	body.add_child(label("MARBLE FORK  /  PEG SOLITAIRE", 17))
	title_label = label("", 27)
	body.add_child(title_label)
	body.add_child(label("Jump one marble over another. Leave just one on the chosen letter. Then try the other finish.", 18))
	var row := HBoxContainer.new()
	body.add_child(row)
	for i in range(2):
		var b := button("", change_target.bind(i))
		targets.append(b)
		row.add_child(b)
	var grid := GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	body.add_child(grid)
	for i in range(25):
		var b := button("", tap.bind(i), 57)
		b.add_theme_font_size_override("font_size", 19)
		cells.append(b)
		grid.add_child(b)
	info = label("", 18)
	info.custom_minimum_size.y = 52
	body.add_child(info)
	var tools := HBoxContainer.new()
	body.add_child(tools)
	undo_button = button("Undo", undo)
	tools.add_child(undo_button)
	tools.add_child(button("Restart", restart))
	tools.add_child(button("Hint", hint))
	var nav := HBoxContainer.new()
	body.add_child(nav)
	mode_button = button("Daily", toggle_mode)
	nav.add_child(mode_button)
	next_button = button("Next board", next)
	nav.add_child(next_button)
	share_button = button("Copy challenge", share)
	body.add_child(share_button)

func key(t: int) -> String:
	return "%d:%d" % [index,t]

func persist() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state","version",1)
	cfg.set_value("state","index",practice_index)
	cfg.set_value("state","done",done)
	var tmp := SAVE + ".tmp"
	if cfg.save(tmp) != OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE)) != OK:
		message = "Progress could not be saved."

func open_board(i: int) -> void:
	index = posmod(i,R.BOARDS.size())
	if not daily:
		practice_index = index
	target = 0
	restart()
	persist()
	refresh()

func restart() -> void:
	board = R.BOARDS[index]
	selected = -1
	history.clear()
	message = ""
	refresh()

func change_target(t: int) -> void:
	if target != t:
		target = t
		restart()

func tap(i: int) -> void:
	message = ""
	if R.has_peg(board,i):
		selected = -1 if selected == i else i
	elif R.legal(board,selected,i):
		history.append(board)
		board = R.jump(board,selected,i)
		selected = -1
		if board == (1 << R.TARGETS[target]):
			done[key(target)] = true
			message = "Both finishes found!" if done.has(key(0)) and done.has(key(1)) else "Beautiful finish. Try the other letter."
			persist()
		else:
			if R.moves(board).is_empty():
				message = "No jumps left. Undo and try another route."
	refresh()

func undo() -> void:
	if not history.is_empty():
		board = history.pop_back()
		selected = -1
		message = ""
		refresh()

func hint() -> void:
	if board == (1 << R.TARGETS[target]):
		return
	var m := R.hint(board,R.TARGETS[target],{})
	if m.x < 0:
		message = "No route to this finish. Undo or restart."
	else:
		selected = m.x
		message = "Try jumping to column %d, row %d." % [m.y % 5 + 1, floori(float(m.y)/5.0)+1]
	refresh()

func toggle_mode() -> void:
	daily = not daily
	open_board(R.daily_index(int(Time.get_unix_time_from_system())) if daily else practice_index)

func next() -> void:
	if daily:
		toggle_mode()
	else:
		open_board(index+1)

func share() -> void:
	DisplayServer.clipboard_set(R.challenge(index))
	message = "Challenge copied. Paste into a chat."
	refresh()

func refresh() -> void:
	title_label.text = ("Daily · " if daily else "Practice · ") + "Board %02d / %02d" % [index+1,R.BOARDS.size()]
	for t in range(2):
		targets[t].text = ("→ " if t == target else "") + ("Finish A" if t == 0 else "Finish B") + (" ✓" if done.has(key(t)) else "")
	for i in range(25):
		var marker := " A" if i == R.TARGETS[0] else (" B" if i == R.TARGETS[1] else "")
		var token := "●" if R.has_peg(board,i) else "○"
		cells[i].text = token+marker
		cells[i].tooltip_text = "Column %d, row %d" % [i%5+1,floori(float(i)/5.0)+1]
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#d8b16a") if i == selected else (Color("#b5d0be") if R.legal(board,selected,i) else Color("#fcf7eb"))
		box.border_color = INK if i in R.TARGETS or i == selected else Color("#9e8e74")
		box.set_border_width_all(3 if i in R.TARGETS or i == selected else 1)
		box.set_corner_radius_all(10)
		cells[i].add_theme_stylebox_override("normal",box)
	info.text = "%d marbles left · %s" % [R.count(board),message if not message.is_empty() else "Tap a marble, then an empty hole."]
	undo_button.disabled = history.is_empty()
	mode_button.text = "Practice" if daily else "Daily"
	next_button.text = "Back to practice" if daily else "Next board"
