extends Control

const R = preload("res://scripts/rules.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Display = preload("res://scripts/display.gd")
const Motion = preload("res://scripts/motion.gd")
const Names = preload("res://scripts/board_names.gd")
const MILESTONES := [10, 25, 50, 100, 120]
const INK = Color("#263b3d")
const PAPER = Color("#eae3d4")
const SAVE = "user://marble_fork_v1.cfg"
const SETTINGS_PATH := "user://settings.json"
const CONFETTI := [Color("#d8b16a"), Color("#b5d0be"), Color("#fcf7eb")]
const ATTEMPT_HISTORY_CAP := 60
const BOARD_MAX := (1 << 25) - 1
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
var journey_label: Label
var targets: Array[Button] = []
var grid: GridContainer
var mode_button: Button
var next_button: Button
var undo_button: Button
var share_button: Button
var settings_button: Button
var settings_row: VBoxContainer
var reduce_check: CheckButton
var motion := Motion.new()
var message := ""
const JUMP_LAND_MS := 180
const JUMP_OVER_MS := 220
const JUMP_DIM_ALPHA := 0.35
const BRASS := Color("#d8b16a")
var _jump_tweens: Array[Tween] = []
var _jump_cells: Array[Control] = []

func _ready() -> void:
	Display.load_settings()
	Feedback.load_settings()
	motion.reduced_motion = _load_reduced_motion()
	var cfg := ConfigFile.new()
	var loaded: bool = cfg.load(SAVE) == OK and cfg.get_value("state", "version", 0) == 1
	if loaded:
		practice_index = clampi(int(cfg.get_value("state", "index", 0)), 0, R.BOARDS.size()-1)
		var saved = cfg.get_value("state", "done", {})
		if saved is Dictionary:
			done = saved
	build()
	if not (loaded and _restore_attempt(cfg)):
		open_board(practice_index)

func _load_reduced_motion() -> bool:
	if not FileAccess.file_exists(SETTINGS_PATH):
		return false
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.READ)
	if file == null:
		return false
	var parser := JSON.new()
	if parser.parse(file.get_as_text()) != OK or typeof(parser.data) != TYPE_DICTIONARY:
		return false
	var value: Variant = (parser.data as Dictionary).get("reduced_motion", false)
	return typeof(value) == TYPE_BOOL and bool(value)

func _save_reduced_motion(on: bool) -> void:
	var file := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if file == null:
		push_warning("Marble Fork could not save the reduce-motion setting.")
		return
	file.store_string(JSON.stringify({"reduced_motion": on}))
	file.close()

func _on_reduce_toggled(on: bool) -> void:
	motion.reduced_motion = on
	_save_reduced_motion(on)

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
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	(func() -> void: Feedback.attach_toggles(self)).call_deferred()
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for edge in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+edge, 14)
	scroll.add_child(margin)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 8)
	margin.add_child(body)
	body.add_child(label("MARBLE FORK  /  PEG SOLITAIRE", 17))
	title_label = label("", 27)
	body.add_child(title_label)
	journey_label = label("", 18)
	body.add_child(journey_label)
	body.add_child(label("Jump one marble over another. Leave just one on the chosen letter. Then try the other finish.", 18))
	var row := HBoxContainer.new()
	body.add_child(row)
	for i in range(2):
		var b := button("", change_target.bind(i))
		targets.append(b)
		row.add_child(b)
	grid = GridContainer.new()
	grid.columns = 5
	grid.add_theme_constant_override("h_separation", 4)
	grid.add_theme_constant_override("v_separation", 4)
	body.add_child(grid)
	for i in range(25):
		var b := button("", tap.bind(i), 57)
		b.add_theme_font_size_override("font_size", 28)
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
	settings_button = button("Settings", toggle_settings)
	body.add_child(settings_button)
	settings_row = VBoxContainer.new()
	settings_row.visible = false
	settings_row.add_theme_constant_override("separation", 8)
	body.add_child(settings_row)
	reduce_check = CheckButton.new()
	reduce_check.text = "Reduce motion"
	reduce_check.accessibility_name = "Reduce motion"
	reduce_check.custom_minimum_size = Vector2(0, 48)
	reduce_check.add_theme_font_size_override("font_size", 17)
	reduce_check.add_theme_color_override("font_color", INK)
	reduce_check.set_pressed_no_signal(motion.reduced_motion)
	reduce_check.toggled.connect(_on_reduce_toggled)
	settings_row.add_child(reduce_check)

func toggle_settings() -> void:
	settings_row.visible = not settings_row.visible
	settings_button.text = "Hide settings" if settings_row.visible else "Settings"

func key(t: int) -> String:
	return "%d:%d" % [index,t]

func persist() -> void:
	var cfg := ConfigFile.new()
	cfg.set_value("state","version",1)
	cfg.set_value("state","index",practice_index)
	cfg.set_value("state","done",done)
	# Unfinished attempt, so leaving mid-board and coming back resumes it.
	cfg.set_value("state","attempt_index",index)
	cfg.set_value("state","attempt_daily",daily)
	cfg.set_value("state","attempt_target",target)
	cfg.set_value("state","attempt_board",board)
	cfg.set_value("state","attempt_history",_capped_history())
	var tmp := SAVE + ".tmp"
	if cfg.save(tmp) != OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE)) != OK:
		message = "Progress could not be saved."

func _capped_history() -> Array:
	return history.slice(maxi(0, history.size() - ATTEMPT_HISTORY_CAP))

func _is_mask(value: Variant) -> bool:
	return typeof(value) == TYPE_INT and int(value) >= 1 and int(value) <= BOARD_MAX

func _is_one_jump(from_mask: int, to_mask: int) -> bool:
	for move: Vector2i in R.moves(from_mask):
		if R.jump(from_mask, move.x, move.y) == to_mask:
			return true
	return false

## Returns the saved unfinished attempt, or {} when any field is missing, invalid or unreachable.
func _read_attempt(cfg: ConfigFile) -> Dictionary:
	var a_index: Variant = cfg.get_value("state", "attempt_index", -1)
	var a_target: Variant = cfg.get_value("state", "attempt_target", -1)
	var a_board: Variant = cfg.get_value("state", "attempt_board", 0)
	var a_daily: Variant = cfg.get_value("state", "attempt_daily", false)
	var a_history: Variant = cfg.get_value("state", "attempt_history", [])
	if typeof(a_index) != TYPE_INT or int(a_index) < 0 or int(a_index) >= R.BOARDS.size():
		return {}
	if typeof(a_target) != TYPE_INT or (int(a_target) != 0 and int(a_target) != 1):
		return {}
	if typeof(a_daily) != TYPE_BOOL or not _is_mask(a_board) or typeof(a_history) != TYPE_ARRAY:
		return {}
	var history_in: Array[int] = []
	for entry in a_history:
		if not _is_mask(entry):
			return {}
		history_in.append(int(entry))
	var start: int = R.BOARDS[int(a_index)]
	var mask := int(a_board)
	if R.count(mask) > R.count(start):
		return {}
	# The chain starts at the board's opening position and each step is one legal jump.
	var chain: Array[int] = []
	chain.append_array(history_in)
	chain.append(mask)
	if chain[0] != start:
		return {}
	for k in range(chain.size() - 1):
		if not _is_one_jump(chain[k], chain[k + 1]):
			return {}
	if bool(a_daily) and int(a_index) != R.daily_index(int(Time.get_unix_time_from_system())):
		return {}
	return {"index": int(a_index), "target": int(a_target), "board": mask, "daily": bool(a_daily), "history": history_in}

## Restores a valid saved attempt. Returns false (and changes nothing) when there is none.
func _restore_attempt(cfg: ConfigFile) -> bool:
	var attempt := _read_attempt(cfg)
	if attempt.is_empty():
		return false
	index = int(attempt["index"])
	daily = bool(attempt["daily"])
	if not daily:
		practice_index = index
	target = int(attempt["target"])
	board = int(attempt["board"])
	history = attempt["history"]
	selected = -1
	message = ""
	refresh()
	return true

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
	persist()
	refresh()

func change_target(t: int) -> void:
	if target != t:
		target = t
		restart()

func tap(i: int) -> void:
	message = ""
	if R.has_peg(board,i):
		selected = -1 if selected == i else i
		motion.press(cells[i])
	elif R.legal(board,selected,i):
		# Settle any jump still animating before this one starts, so no cell is left off-rest.
		_snap_jump_cells()
		var origin := selected
		var over := (origin + i) >> 1
		history.append(board)
		board = R.jump(board,selected,i)
		selected = -1
		motion.pop(cells[i])
		var dead_end := false
		if board == (1 << R.TARGETS[target]):
			var newly_found := not done.has(key(target))
			done[key(target)] = true
			message = "Both finishes found!" if done.has(key(0)) and done.has(key(1)) else "Beautiful finish. Try the other letter."
			var found := finishes_found()
			if newly_found and found in MILESTONES:
				message = "%d finishes found. A quiet mark of progress." % found
			persist()
			motion.celebrate(self, grid.get_global_rect().get_center(), CONFETTI)
		elif R.moves(board).is_empty():
			message = "No jumps left. Undo and try another route."
			motion.shake(cells[i])
			dead_end = true
		# A shake already animates the landing cell's position, so skip the slide in that case.
		persist()
		_animate_jump(origin, i, over, dead_end)
	refresh()

## Visual-only: the landing marble slides in from the start hole and the jumped-over
## cell dips and recovers. Every effect ends at rest; state never waits for it.
func _animate_jump(origin: int, to: int, over: int, dead_end: bool) -> void:
	if motion.reduced_motion or not is_inside_tree():
		return
	var mid: Control = cells[over]
	mid.modulate = Color(1, 1, 1, 1)
	var tw_mid := create_tween()
	tw_mid.tween_property(mid, "modulate:a", JUMP_DIM_ALPHA, JUMP_OVER_MS / 2000.0)
	tw_mid.tween_property(mid, "modulate:a", 1.0, JUMP_OVER_MS / 2000.0)
	_jump_tweens.append(tw_mid)
	_jump_cells.append(mid)
	if dead_end:
		return
	var land: Control = cells[to]
	land.offset_transform_enabled = true
	land.offset_transform_position = cells[origin].global_position - land.global_position
	var tw_land := create_tween()
	tw_land.tween_property(land, "offset_transform_position", Vector2.ZERO, JUMP_LAND_MS / 1000.0) \
		.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	_jump_tweens.append(tw_land)
	_jump_cells.append(land)

## Kills running jump tweens and puts their cells exactly at rest.
func _snap_jump_cells() -> void:
	for tw in _jump_tweens:
		if tw.is_valid():
			tw.kill()
	for c in _jump_cells:
		c.offset_transform_position = Vector2.ZERO
		c.modulate = Color(1, 1, 1, 1)
	_jump_tweens.clear()
	_jump_cells.clear()

## True while a jump slide or dim is still animating (for tests).
func jump_tweens_running() -> bool:
	for tw in _jump_tweens:
		if tw.is_valid() and tw.is_running():
			return true
	return false

func _cell_state(i: int) -> String:
	if i == selected:
		return "marble, selected"
	if R.has_peg(board,i):
		return "marble"
	if R.legal(board,selected,i):
		return "empty, you can land here"
	return "empty"

func undo() -> void:
	if not history.is_empty():
		board = history.pop_back()
		selected = -1
		message = ""
		persist()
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
	motion.slide_swap(grid, 1)

func next() -> void:
	if daily:
		toggle_mode()
	else:
		open_board(index+1)
		motion.slide_swap(grid, 1)

## Count of distinct valid "index:target" keys in done (junk and out-of-range keys are ignored).
func finishes_found() -> int:
	var seen := {}
	for k in done.keys():
		var parts := str(k).split(":")
		if parts.size() != 2 or not parts[0].is_valid_int() or not parts[1].is_valid_int():
			continue
		var board_index := parts[0].to_int()
		var goal := parts[1].to_int()
		if board_index >= 0 and board_index < R.BOARDS.size() and (goal == 0 or goal == 1):
			seen["%d:%d" % [board_index, goal]] = true
	return seen.size()

## Calm next-step line for the finish count.
func milestone_text(found: int) -> String:
	for m in MILESTONES:
		if found < m:
			return "Next mark at %d finishes." % m
	return "Every finish found."

func _journey_text() -> String:
	var found := finishes_found()
	return "%s set · Finishes found %d / %d · %s" % [Names.set_for(index), found, R.BOARDS.size() * 2, milestone_text(found)]

func share() -> void:
	DisplayServer.clipboard_set(R.challenge(index))
	message = "Challenge copied. Paste into a chat."
	refresh()

func refresh() -> void:
	title_label.text = ("Daily · " if daily else "Practice · ") + "%02d %s" % [index+1, Names.name_for(index)]
	journey_label.text = _journey_text()
	for t in range(2):
		targets[t].text = ("→ " if t == target else "") + ("Finish A" if t == 0 else "Finish B") + (" ✓" if done.has(key(t)) else "")
	var finished: bool = board == (1 << R.TARGETS[target])
	for i in range(25):
		var marker := " A" if i == R.TARGETS[0] else (" B" if i == R.TARGETS[1] else "")
		var token := "●"
		if i == selected:
			token = "◉"
		elif not R.has_peg(board,i):
			token = "◌" if R.legal(board,selected,i) else "○"
		cells[i].text = token+marker
		var col := i % 5 + 1
		var row := floori(float(i)/5.0) + 1
		cells[i].tooltip_text = "Column %d, row %d" % [col,row]
		cells[i].accessibility_name = "Column %d, row %d, %s" % [col,row,_cell_state(i)]
		var ring: bool = finished and i == R.TARGETS[target]
		var box := StyleBoxFlat.new()
		box.bg_color = BRASS if i == selected else (Color("#b5d0be") if R.legal(board,selected,i) else Color("#fcf7eb"))
		box.border_color = BRASS if ring else (INK if i in R.TARGETS or i == selected else Color("#9e8e74"))
		box.set_border_width_all(5 if ring else (3 if i in R.TARGETS or i == selected else 1))
		box.set_corner_radius_all(10)
		# Same look in every state, so a selected or legal cell stays visible under hover and press.
		for state in ["normal", "hover", "pressed", "hover_pressed"]:
			cells[i].add_theme_stylebox_override(state, box)
		var focus := box.duplicate() as StyleBoxFlat
		focus.border_color = INK
		focus.set_border_width_all(3)
		cells[i].add_theme_stylebox_override("focus", focus)
	info.text = "%d marbles left · %s" % [R.count(board),message if not message.is_empty() else "Tap a marble, then an empty hole."]
	undo_button.disabled = history.is_empty()
	mode_button.text = "Practice" if daily else "Daily"
	next_button.text = "Back to practice" if daily else "Next board"

## QA/store capture states for tools/qa_shot.gd: "mid" shows a selected marble with its landings.
func qa_mode(mode: String) -> void:
	if mode == "mid":
		open_board(29)
		var first: Array = R.moves(board)
		if not first.is_empty():
			tap((first[0] as Vector2i).x)
