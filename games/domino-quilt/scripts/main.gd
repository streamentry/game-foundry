extends Control
const R = preload("res://scripts/rules.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Motion = preload("res://scripts/motion.gd")
const Display = preload("res://scripts/display.gd")
const INK = Color("#203b48")
const PAPER = Color("#f6e6c5")
const ACCENT = Color("#8c4a24")
const SAVE = "user://domino_quilt_v1.cfg"
const FABRIC_A = Color("#a6cbbb")
const FABRIC_B = Color("#e9b9a0")
const SELECT = Color("#f0c37c")
const IVORY = Color("#fff8e9")
var puzzles: Array = []
var p: Dictionary = {}
var index := 0
var practice := 0
var daily := false
var day := 0
var reduced_motion := false
var motion := Motion.new()
var shown_solved := false
var pairs: Array = []
var history: Array = []
var states: Dictionary = {}
var selected := -1
var cells: Array[Button] = []
var grid: GridContainer
var caption: Label
var tally: Label
var banner: Label
var finished_label: Label
var finished := {}
var message: Label
var next_button: Button
var daily_button: Button
var reduce_motion_button: CheckButton
var save_failed := false

func _ready() -> void:
	puzzles = R.load_puzzles()
	load_state()
	build()
	if puzzles.is_empty():
		message.text = "Puzzle data is unavailable."
		return
	open_board(clampi(practice,0,puzzles.size()-1))

func label(value: String, font: int) -> Label:
	var l := Label.new()
	l.text = value
	l.add_theme_color_override("font_color",INK)
	l.add_theme_font_size_override("font_size",font)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	return l

func button(value: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = value
	b.custom_minimum_size.y = 50
	b.add_theme_font_size_override("font_size",19)
	b.add_theme_color_override("font_color",INK)
	b.add_theme_color_override("font_hover_color",INK)
	b.add_theme_color_override("font_pressed_color",INK)
	for state in ["normal","hover","pressed","focus"]:
		var box := StyleBoxFlat.new()
		box.bg_color = Color("#fff8e9")
		box.border_color = INK
		box.set_border_width_all(3 if state == "focus" else 1)
		box.set_corner_radius_all(8)
		b.add_theme_stylebox_override(state,box)
	b.pressed.connect(cb)
	return b

func build() -> void:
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
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge,16)
	scroll.add_child(margin)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation",10)
	margin.add_child(body)
	(func() -> void: Feedback.attach_toggles(self)).call_deferred()
	var title := label("DOMINO QUILT",30)
	title.add_theme_color_override("font_color",ACCENT)
	body.add_child(title)
	body.add_child(label("Find every hidden domino.",24))
	caption = label("",18)
	body.add_child(caption)
	body.add_child(label("Tap two neighboring numbers. Each pair can appear only once. Tap a placed cell to lift its domino.",18))
	banner = label("",24)
	banner.add_theme_color_override("font_color",ACCENT)
	banner.visible = false
	body.add_child(banner)
	grid = GridContainer.new()
	grid.add_theme_constant_override("h_separation",4)
	grid.add_theme_constant_override("v_separation",4)
	body.add_child(grid)
	tally = label("",18)
	body.add_child(tally)
	finished_label = label("",18)
	body.add_child(finished_label)
	message = label("",20)
	message.custom_minimum_size.y = 50
	body.add_child(message)
	var row := HBoxContainer.new()
	body.add_child(row)
	for action in [["Undo",undo],["Reset",reset_board],["Hint",hint]]:
		var b := button(action[0],action[1])
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	next_button = button("Next board",next_board)
	body.add_child(next_button)
	var modes := HBoxContainer.new()
	body.add_child(modes)
	daily_button = button("Daily board",toggle_daily)
	daily_button.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	modes.add_child(daily_button)
	reduce_motion_button = CheckButton.new()
	reduce_motion_button.text = "Reduce motion"
	reduce_motion_button.toggle_mode = true
	reduce_motion_button.custom_minimum_size = Vector2(0,50)
	reduce_motion_button.add_theme_font_size_override("font_size",19)
	for item in ["font_color","font_hover_color","font_pressed_color","font_focus_color"]:
		reduce_motion_button.add_theme_color_override(item,INK)
	reduce_motion_button.button_pressed = reduced_motion
	reduce_motion_button.toggled.connect(set_reduced_motion)
	body.add_child(reduce_motion_button)
	body.add_child(button("Copy challenge for a friend",share))
	body.add_child(label("No timer. No account. Take your time.",16))

func key() -> String:
	return ("d%d-" % day if daily else "p-") + str(index)

func open_board(i: int) -> void:
	if puzzles.is_empty():
		return
	index = posmod(i,puzzles.size())
	p = puzzles[index]
	if not daily:
		practice = index
	selected = -1
	history.clear()
	var saved = states.get(key(),[])
	pairs = saved.duplicate(true) if saved is Array and R.valid(p,saved) else []
	for c in cells:
		grid.remove_child(c)
		c.queue_free()
	cells.clear()
	grid.columns = int(p.w)
	for j in range(p.values.size()):
		var b := button("",tap.bind(j))
		b.custom_minimum_size = Vector2(48,64)
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		b.add_theme_font_size_override("font_size",21)
		grid.add_child(b)
		cells.append(b)
	var solved_now := R.solved(p,pairs)
	shown_solved = solved_now
	if solved_now:
		finished[key()] = true
	refresh()
	message.text = "Quilt complete!" if solved_now else "Choose your first pair."
	motion.stagger_in(cells)
	save_state()

func tap(i: int) -> void:
	if p.is_empty() or i < 0 or i >= p.values.size():
		return
	for k in range(pairs.size()):
		if i in pairs[k]:
			history.append(pairs.duplicate(true))
			pairs.remove_at(k)
			selected = -1
			changed("Domino lifted.")
			motion.press(cells[i])
			return
	if selected == i:
		selected = -1
		refresh()
		return
	if selected == -1:
		selected = i
		refresh()
		motion.press(cells[i])
		message.text = "Now tap a neighboring number."
		return
	if not R.can_add(selected,i,p,pairs):
		selected = i
		refresh()
		motion.shake(cells[i])
		message.text = "Choose adjacent cells and an unused pair."
		return
	var first := selected
	history.append(pairs.duplicate(true))
	pairs.append([first,i])
	selected = -1
	changed("A new domino fits.")
	motion.pop(cells[first])
	motion.pop(cells[i])

func changed(note: String) -> void:
	states[key()] = pairs.duplicate(true)
	var solved := R.solved(p,pairs)
	var newly_solved := solved and not shown_solved
	shown_solved = solved
	if solved:
		finished[key()] = true
	save_state()
	refresh()
	message.text = "Quilt complete! Every pair is present." if solved else note
	if save_failed:
		message.text += " Progress could not be saved."
	if newly_solved:
		motion.sweep(cells, SELECT)
		motion.celebrate(self, grid.get_global_rect().get_center(), [ACCENT, FABRIC_A, FABRIC_B])

func refresh() -> void:
	if p.is_empty():
		return
	caption.text = ("%s  |  %d x %d  |  %02d/%02d" % ["Daily" if daily else "Practice",int(p.w),int(p.h),index+1,puzzles.size()])
	var solved := R.solved(p,pairs)
	var used: Array[String] = []
	for i in range(cells.size()):
		var b := cells[i]
		var tag := ""
		for pair in pairs:
			if i in pair:
				tag = R.kind(int(pair[0]),int(pair[1]),p)
				if not tag in used:
					used.append(tag)
				break
		b.text = str(int(p.values[i])) + ("\n"+tag if not tag.is_empty() else "")
		var style := tile_style(i,R.partner(i,pairs),solved)
		for state in ["normal","hover","pressed"]:
			b.add_theme_stylebox_override(state,style)
	banner.text = "QUILT COMPLETE · Board %02d" % int(p.id)
	banner.visible = solved
	finished_label.text = "Quilts finished: %d of %d" % [R.finished_count(finished),puzzles.size()]
	var left := PackedStringArray()
	for a in range(int(p.m)+1):
		for b in range(a,int(p.m)+1):
			var tag := "%d-%d" % [a,b]
			if not tag in used:
				left.append(tag)
	tally.text = "%d/%d dominoes placed\nStill needed: %s" % [pairs.size(),p.values.size()/2,", ".join(left) if not left.is_empty() else "none"]
	daily_button.text = "Practice" if daily else "Daily board"
	next_button.text = "Back to practice" if daily else "Next board"

func tile_fill(i: int, solved_now: bool) -> Color:
	var k := R.pair_index(i,pairs)
	if k >= 0:
		return FABRIC_B if solved_now and k % 2 == 1 else FABRIC_A
	return SELECT if selected == i else IVORY

func tile_style(i: int, partner: int, solved_now: bool) -> StyleBoxFlat:
	var style := StyleBoxFlat.new()
	style.bg_color = tile_fill(i,solved_now)
	style.border_color = INK
	style.set_border_width_all(3 if selected == i else 1)
	style.set_corner_radius_all(8)
	if partner == i + 1 and partner >= 0:
		open_side(style,"right")
	elif partner == i - 1 and partner >= 0:
		open_side(style,"left")
	elif partner == i + int(p.w) and partner >= 0:
		open_side(style,"down")
	elif partner == i - int(p.w) and partner >= 0:
		open_side(style,"up")
	return style

# Square the partner-facing corners, drop that border, and extend the
# tile 2 px into the 4 px grid gap so the two halves meet.
func open_side(style: StyleBoxFlat, side: String) -> void:
	match side:
		"right":
			style.corner_radius_top_right = 0
			style.corner_radius_bottom_right = 0
			style.border_width_right = 0
			style.expand_margin_right = 2.0
		"left":
			style.corner_radius_top_left = 0
			style.corner_radius_bottom_left = 0
			style.border_width_left = 0
			style.expand_margin_left = 2.0
		"down":
			style.corner_radius_bottom_left = 0
			style.corner_radius_bottom_right = 0
			style.border_width_bottom = 0
			style.expand_margin_bottom = 2.0
		"up":
			style.corner_radius_top_left = 0
			style.corner_radius_top_right = 0
			style.border_width_top = 0
			style.expand_margin_top = 2.0

func undo() -> void:
	if p.is_empty() or history.is_empty():
		return
	pairs = history.pop_back()
	selected = -1
	changed("One move undone.")

func reset_board() -> void:
	if p.is_empty():
		return
	history.append(pairs.duplicate(true))
	pairs.clear()
	selected = -1
	changed("A fresh board.")

func hint() -> void:
	if p.is_empty() or R.solved(p,pairs):
		return
	var wrong := R.wrong_pairs(p,pairs)
	if not wrong.is_empty():
		var bad: Array = wrong[0]
		var bad_tag := R.kind(int(bad[0]),int(bad[1]),p)
		history.append(pairs.duplicate(true))
		pairs.erase(bad)
		selected = -1
		changed("That %s pair does not belong there. Lifted it; Undo puts it back." % bad_tag)
		return
	var step: Dictionary = R.forced_move(p,pairs)
	if not step.is_empty():
		var step_pair: Array = step["pair"]
		history.append(pairs.duplicate(true))
		pairs.append(step_pair.duplicate())
		selected = -1
		var reason := "Hint: this cell has only one open neighbor, so the %s pair goes here." % step["label"] if step["kind"] == "lonely" else "Hint: the %s pair fits in only one place." % step["label"]
		changed(reason)
		return
	var answer := R.hint(p,pairs)
	if answer.is_empty():
		message.text = "One placed domino blocks the unique solution. Lift a pair or undo."
		return
	history.append(pairs.duplicate(true))
	pairs.append(answer.duplicate())
	selected = -1
	changed("Hint: this pair belongs to the only solution.")

func next_board() -> void:
	if daily:
		toggle_daily()
	else:
		open_board(index+1)
		motion.slide_swap(grid, 1)

func toggle_daily() -> void:
	if puzzles.is_empty():
		return
	daily = not daily
	day = floori(Time.get_unix_time_from_system()/86400.0)
	open_board(posmod(day,puzzles.size()) if daily else practice)

func set_reduced_motion(on: bool) -> void:
	reduced_motion = on
	motion.reduced_motion = on
	save_state()

func share() -> void:
	if p.is_empty():
		return
	DisplayServer.clipboard_set(R.share_text(p))
	message.text = "Challenge copied. Paste into a chat."

func load_state() -> void:
	var cfg := ConfigFile.new()
	if cfg.load(SAVE) != OK or cfg.get_value("state","version",0) != 1:
		return
	var saved = cfg.get_value("state","boards",{})
	if saved is Dictionary:
		states = saved
	practice = int(cfg.get_value("state","practice",0))
	reduced_motion = bool(cfg.get_value("state","reduced_motion",false))
	motion.reduced_motion = reduced_motion
	# Older saves kept their own Larger text switch; move it once into the shared display settings.
	if bool(cfg.get_value("state","large",false)) and not FileAccess.file_exists(Display.PATH):
		Display.set_large_text(true)
	var done = cfg.get_value("state","finished",{})
	if done is Dictionary:
		finished = done

func save_state() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state","version",1)
	cfg.set_value("state","boards",states)
	cfg.set_value("state","practice",practice)
	cfg.set_value("state","reduced_motion",reduced_motion)
	cfg.set_value("state","finished",finished)
	var temp := SAVE+".tmp"
	if cfg.save(temp) != OK:
		save_failed = true
		return
	save_failed = DirAccess.rename_absolute(ProjectSettings.globalize_path(temp),ProjectSettings.globalize_path(SAVE)) != OK
