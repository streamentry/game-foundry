extends Control

const Rules = preload("res://scripts/rules.gd")
const INK = Color("#19383E")
const PAPER = Color("#E9F2EF")
const ACCENT = Color("#A64A29")
const SAVE = "user://tile_relay_v1.cfg"
var boards: Array = []
var grid: Array = []
var history: Array = []
var cells: Array[Button] = []
var selected := -1
var marked: Array = []
var index := 0
var practice_index := 0
var daily := false
var large := false
var completed: Dictionary = {}
var status: Label
var caption: Label
var heading: Label
var next_button: Button
var mode_button: Button
var size_button: Button
var undo_button: Button
var hint_button: Button
var share_button: Button

func label(value: String, size: int) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_color_override("font_color",INK)
	l.add_theme_font_size_override("font_size",size)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func button(value: String, action: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 50
	b.add_theme_font_size_override("font_size",20)
	b.add_theme_color_override("font_color",INK)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	b.add_theme_color_override("font_disabled_color",INK)
	for state in ["normal","hover","pressed","disabled","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#FFFDF4") if state == "normal" else Color("#D1E2DB")
		box.border_color = INK
		box.set_border_width_all(2 if state == "focus" else 1)
		box.set_corner_radius_all(9)
		b.add_theme_stylebox_override(state,box)
	b.pressed.connect(action)
	return b

func _ready() -> void:
	boards = Rules.load_boards()
	load_progress()
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(bg)
	var margin := MarginContainer.new()
	margin.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	for edge in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+edge,14)
	add_child(margin)
	var scroll := ScrollContainer.new()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	margin.add_child(scroll)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	scroll.add_child(body)
	body.add_child(label("TILE RELAY  /  FOUR RIVERS",16))
	heading = label("Find the clear path.",30)
	body.add_child(heading)
	caption = label("",18)
	body.add_child(caption)
	body.add_child(label("Tap two matching tiles. Connect through empty spaces with at most two turns. The outside counts.",19))
	var board := GridContainer.new()
	board.columns = 6
	board.add_theme_constant_override("h_separation",3)
	board.add_theme_constant_override("v_separation",3)
	body.add_child(board)
	for i in range(36):
		var b := button("",tap.bind(i))
		b.custom_minimum_size = Vector2(48,48)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		board.add_child(b)
		cells.append(b)
	status = label("",20)
	status.custom_minimum_size.y = 55
	body.add_child(status)
	var row := HBoxContainer.new()
	body.add_child(row)
	undo_button = button("Undo",undo)
	hint_button = button("Hint",hint)
	for b in [undo_button,hint_button,button("Restart",restart)]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	next_button = button("Next board",next_board)
	body.add_child(next_button)
	mode_button = button("Daily board",toggle_daily)
	body.add_child(mode_button)
	size_button = button("Larger text",toggle_size)
	body.add_child(size_button)
	share_button = button("Copy challenge",share)
	body.add_child(share_button)
	if boards.is_empty():
		status.text = "Board data missing."
		return
	open_board(clampi(practice_index,0,boards.size()-1))

func open_board(i: int) -> void:
	if boards.is_empty():
		return
	index = posmod(i,boards.size())
	if not daily:
		practice_index = index
	grid = Rules.padded(boards[index]["tiles"])
	history.clear()
	selected = -1
	marked.clear()
	status.text = "Find a matching pair with a clear route."
	share_button.text = "Copy challenge"
	save_progress()
	refresh()

func refresh() -> void:
	var count := (36-grid.count(0))/2
	caption.text = "%s · Board %02d · %d pairs left" % ["Daily" if daily else "Practice",index+1,count]
	heading.add_theme_font_size_override("font_size",34 if large else 30)
	status.add_theme_font_size_override("font_size",24 if large else 20)
	for i in range(36):
		var b := cells[i]
		var occupied: bool = grid[i] != 0
		b.disabled = not occupied
		b.text = str(grid[i]) if occupied else ("·" if marked.has(i) else "")
		if i == selected and occupied:
			b.text = "["+b.text+"]"
		b.add_theme_font_size_override("font_size",26 if large else 23)
		b.modulate = Color("#F3C99A") if marked.has(i) or i == selected else (Color.WHITE if occupied else Color("#B4C9C2"))
	undo_button.disabled = history.is_empty()
	hint_button.disabled = count == 0
	mode_button.text = "Back to practice" if daily else "Daily board"
	next_button.text = "Back to practice" if daily else "Next board"
	size_button.text = "Standard text" if large else "Larger text"

func tap(i: int) -> void:
	if grid.is_empty() or grid[i] == 0:
		return
	marked.clear()
	if selected == i:
		selected = -1
		status.text = "Selection cleared."
	elif selected < 0:
		selected = i
		status.text = "Now choose another tile with the same number."
	else:
		var path := Rules.route(grid,selected,i)
		if path.is_empty():
			selected = i
			status.text = "No clear route. Try a different pair."
		else:
			history.append(grid.duplicate())
			grid[selected] = 0
			grid[i] = 0
			selected = -1
			marked = path
			status.text = "Connected! Follow the dotted path."
			if grid.count(0) == 36:
				status.text = "All clear. Eight pairs, one peaceful board."
				completed[("%s:%d" % ["daily" if daily else "practice",index])] = true
				save_progress()
			elif Rules.solve(grid,{}) == null:
				status.text = "This route leaves a dead end. Undo to try another."
	refresh()

func undo() -> void:
	if history.is_empty():
		return
	grid = history.pop_back()
	selected = -1
	marked.clear()
	status.text = "Last pair restored."
	refresh()

func hint() -> void:
	if grid.is_empty():
		return
	var solution = Rules.solve(grid,{})
	if solution == null:
		status.text = "No complete route from here. Undo or restart."
	elif not solution.is_empty():
		var pair: Array = solution[0]
		marked = Rules.route(grid,pair[0],pair[1])
		selected = pair[0]
		status.text = "Hint: match the two marked tiles."
	refresh()

func restart() -> void:
	open_board(index)

func next_board() -> void:
	if daily:
		toggle_daily()
	else:
		open_board(index+1)

func toggle_daily() -> void:
	if boards.is_empty():
		return
	daily = not daily
	open_board(Rules.daily_index(int(Time.get_unix_time_from_system()),boards.size()) if daily else practice_index)

func toggle_size() -> void:
	large = not large
	save_progress()
	if not grid.is_empty():
		refresh()

func share() -> void:
	if not boards.is_empty():
		DisplayServer.clipboard_set(Rules.challenge(boards[index]))
		share_button.text = "Copied — paste into a chat"

func load_progress() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) == OK and cfg.get_value("state","version",0) == 1:
		practice_index = int(cfg.get_value("state","practice",0))
		large = bool(cfg.get_value("state","large",false))
		var saved = cfg.get_value("state","completed",{})
		if saved is Dictionary:
			completed = saved

func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state","version",1)
	cfg.set_value("state","practice",practice_index)
	cfg.set_value("state","large",large)
	cfg.set_value("state","completed",completed)
	var tmp := SAVE+".tmp"
	if cfg.save(tmp) == OK:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE))
