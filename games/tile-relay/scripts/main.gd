extends Control

const Rules = preload("res://scripts/rules.gd")
const RouteTrace = preload("res://scripts/route_trace.gd")
const JourneyStrip = preload("res://scripts/journey_strip.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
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
var journey: Label
var strip
var heading: Label
var next_button: Button
var mode_button: Button
var size_button: Button
var undo_button: Button
var hint_button: Button
var share_button: Button
var resume_state: Dictionary = {}
var board: GridContainer
var trace
var stamp: Label
var stamp_tween: Tween
var reduced_motion := false
var reduce_button: Button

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
	# The scroll is the full-rect content control so the safe-area inset applies
	# to it directly (a container parent would override its offsets). The 14 px
	# gutters live inside the scroll, so the background stays full-bleed.
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	SafeArea.attach(scroll)
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for edge in ["top","bottom","left","right"]:
		margin.add_theme_constant_override("margin_"+edge,14)
	scroll.add_child(margin)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	margin.add_child(body)
	body.add_child(label("TILE RELAY  /  FOUR RIVERS",16))
	heading = label("Find the clear path.",30)
	body.add_child(heading)
	caption = label("",18)
	body.add_child(caption)
	strip = JourneyStrip.new()
	body.add_child(strip)
	journey = label("",18)
	journey.autowrap_mode = TextServer.AUTOWRAP_OFF
	body.add_child(journey)
	body.add_child(label("Tap two matching tiles. Connect through empty spaces with at most two turns. The outside counts.",19))
	var board_holder := MarginContainer.new()
	board_holder.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_child(board_holder)
	board = GridContainer.new()
	board.columns = 6
	board.add_theme_constant_override("h_separation",3)
	board.add_theme_constant_override("v_separation",3)
	board_holder.add_child(board)
	trace = RouteTrace.new()
	trace.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	board_holder.add_child(trace)
	# Plain Control, not a CenterContainer: containers reset a child's rotation and scale.
	var stamp_layer := Control.new()
	stamp_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	board_holder.add_child(stamp_layer)
	stamp = build_stamp()
	stamp_layer.add_child(stamp)
	var center_stamp := func() -> void:
		stamp.size = stamp.get_combined_minimum_size()
		stamp.pivot_offset = stamp.size / 2.0
		stamp.position = (stamp_layer.size - stamp.size) / 2.0
	stamp_layer.resized.connect(center_stamp)
	stamp.resized.connect(center_stamp)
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
	reduce_button = button("Reduce motion: On" if reduced_motion else "Reduce motion: Off",toggle_reduce)
	body.add_child(reduce_button)
	# Usage statistics switch; builds without telemetry config add nothing.
	var stats_switch := Telemetry.switch_in(body)
	if stats_switch != null:
		stats_switch.add_theme_font_size_override("font_size",20)
		for state in ["font_color","font_hover_color","font_pressed_color","font_hover_pressed_color","font_focus_color"]:
			stats_switch.add_theme_color_override(state,INK)
	share_button = button("Copy challenge",share)
	body.add_child(share_button)
	if boards.is_empty():
		status.text = "Board data missing."
		return
	if not restore_progress():
		open_board(clampi(practice_index,0,boards.size()-1))

func restore_progress() -> bool:
	var mode = resume_state.get("mode","")
	var raw_index = resume_state.get("index",-1)
	if not (mode == "daily" or mode == "practice") or not (raw_index is int or raw_index is float):
		return false
	var board_no := int(raw_index)
	if board_no < 0 or board_no >= boards.size():
		return false
	var is_daily: bool = mode == "daily"
	if is_daily and board_no != Rules.daily_index(int(Time.get_unix_time_from_system()),boards.size()):
		return false
	var tiles: Array = boards[board_no]["tiles"]
	var saved_grid = resume_state.get("grid",[])
	if not Rules.valid_resume(tiles,saved_grid):
		return false
	var saved_history = resume_state.get("history",[])
	var restored_history: Array = []
	if saved_history is Array:
		for entry in saved_history:
			if not Rules.valid_resume(tiles,entry):
				restored_history = []
				break
			restored_history.append(int_list(entry))
	daily = is_daily
	if not daily:
		practice_index = board_no
	index = board_no
	grid = int_list(saved_grid)
	history = restored_history
	selected = -1
	marked.clear()
	status.text = "Welcome back. Board %02d is as you left it." % (index+1)
	share_button.text = "Copy challenge"
	refresh()
	return true

func int_list(source: Array) -> Array:
	var out: Array = []
	for v in source:
		out.append(int(v))
	return out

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
	trace.clear_route()
	status.text = "Find a matching pair with a clear route."
	share_button.text = "Copy challenge"
	save_progress()
	refresh()

func refresh() -> void:
	var count := (36-grid.count(0))/2
	var left := "cleared" if count == 0 else ("1 pair left" if count == 1 else "%d pairs left" % count)
	caption.text = "%s · Board %02d · %s · %s" % ["Daily" if daily else "Practice",index+1,Rules.board_name(index),left]
	var cleared := Rules.cleared_count(completed,boards.size())
	var marks: Array = []
	for b in range(boards.size()):
		marks.append(bool(completed.get("practice:%d" % b,false)))
	strip.set_marks(marks)
	journey.text = "%d of %d cleared" % [cleared,boards.size()]
	journey.add_theme_font_size_override("font_size",20 if large else 18)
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
	update_stamp(not grid.is_empty() and grid.count(0) == 36)

func build_stamp() -> Label:
	var s := label("ALL CLEAR",28)
	s.autowrap_mode = TextServer.AUTOWRAP_OFF
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#FFFDF4")
	box.border_color = INK
	box.set_border_width_all(3)
	box.set_corner_radius_all(6)
	box.content_margin_left = 16
	box.content_margin_right = 16
	box.content_margin_top = 10
	box.content_margin_bottom = 10
	s.add_theme_stylebox_override("normal",box)
	s.mouse_filter = Control.MOUSE_FILTER_IGNORE
	s.rotation = deg_to_rad(-6)
	s.resized.connect(func(): s.pivot_offset = s.size / 2.0)
	s.visible = false
	return s

func update_stamp(cleared: bool) -> void:
	if cleared and stamp.visible:
		return
	settle_stamp()
	stamp.visible = cleared
	if not cleared or reduced_motion:
		return
	stamp.scale = Vector2(1.25,1.25)
	stamp_tween = create_tween()
	stamp_tween.tween_property(stamp,"scale",Vector2.ONE,0.18).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)

func settle_stamp() -> void:
	if stamp_tween != null and stamp_tween.is_valid():
		stamp_tween.kill()
	stamp_tween = null
	stamp.scale = Vector2.ONE

func route_points(path: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in path:
		var c: Button = cells[int(i)]
		out.append(c.position + c.size / 2.0)
	return out

func toggle_reduce() -> void:
	reduced_motion = not reduced_motion
	reduce_button.text = "Reduce motion: On" if reduced_motion else "Reduce motion: Off"
	save_progress()
	if reduced_motion:
		settle_stamp()
		if trace.points.size() >= 2:
			trace.show_route(trace.points,true)
	refresh()

func tap(i: int) -> void:
	if grid.is_empty() or grid[i] == 0:
		return
	marked.clear()
	trace.clear_route()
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
			save_progress()
			trace.show_route(route_points(path),reduced_motion)
			status.text = "Connected! Follow the drawn route."
			if grid.count(0) == 36:
				status.text = "All clear. Eight pairs, one peaceful board."
				var before := Rules.cleared_count(completed,boards.size())
				completed[("%s:%d" % ["daily" if daily else "practice",index])] = true
				var after := Rules.cleared_count(completed,boards.size())
				var milestone := Rules.milestone_line(after) if after > before else ""
				if not milestone.is_empty():
					status.text += " " + milestone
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
	trace.clear_route()
	status.text = "Last pair restored."
	save_progress()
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
		reduced_motion = bool(cfg.get_value("state","reduced_motion",false))
		var saved = cfg.get_value("state","completed",{})
		if saved is Dictionary:
			completed = saved
		resume_state = {
			"mode": cfg.get_value("state","board_mode",""),
			"index": cfg.get_value("state","board_index",-1),
			"grid": cfg.get_value("state","grid",[]),
			"history": cfg.get_value("state","history",[]),
		}

func save_progress() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state","version",1)
	cfg.set_value("state","practice",practice_index)
	cfg.set_value("state","large",large)
	cfg.set_value("state","reduced_motion",reduced_motion)
	cfg.set_value("state","completed",completed)
	# A cleared board is not resumed: store an empty grid and history instead.
	var cleared := grid.is_empty() or grid.count(0) == 36
	cfg.set_value("state","board_mode","daily" if daily else "practice")
	cfg.set_value("state","board_index",index)
	cfg.set_value("state","grid",[] if cleared else grid.duplicate())
	cfg.set_value("state","history",[] if cleared else history.duplicate(true))
	var tmp := SAVE+".tmp"
	if cfg.save(tmp) == OK:
		DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE))
