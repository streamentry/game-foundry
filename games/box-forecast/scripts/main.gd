extends Control

const Rules = preload("res://scripts/rules.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")
const SAVE = "user://box_forecast_v1.cfg"
const PAPER = Color("#fff2d8")
const INK = Color("#183f40")
const BRASS = Color("#b47b3e")
const PLAQUE = Color("#d9a566")
var puzzles: Array = []
var index := 0
var practice := 0
var daily := false
var day := 0
var mask := Rules.FULL
var selected := 0
var hint_stage := 0
var step := 0
var history: Array[int] = []
var solved := {}
var large := false
var reduce_motion := false
var board_key := ""
var board_history: Array = []
var note := ""
var tiles: Array[Button] = []
var roll_label: Label
var ledger_label: Label
var status: Label
var subtitle: Label
var confirm: Button
var next: Button
var toggle: Button
var text_size: Button
var hint_button: Button
var undo_button: Button
var reduce_button: Button
var plaque: PanelContainer
var plaque_label: Label
var plaque_tween: Tween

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
		b.add_theme_stylebox_override("disabled", lid_style())
		grid.add_child(b)
		tiles.append(b)
	ledger_label = label("", 19)
	body.add_child(ledger_label)
	status = label("", 20)
	body.add_child(status)
	plaque = PanelContainer.new()
	var plaque_style := StyleBoxFlat.new()
	plaque_style.bg_color = PLAQUE
	plaque_style.set_corner_radius_all(12)
	for edge in ["left", "right", "top", "bottom"]:
		plaque_style.set("content_margin_" + edge, 14.0)
	plaque.add_theme_stylebox_override("panel", plaque_style)
	plaque_label = label("BOX CLOSED\nperfect zero", 26)
	plaque_label.add_theme_color_override("font_color", INK)
	plaque_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	plaque.add_child(plaque_label)
	plaque.visible = false
	plaque.resized.connect(func() -> void: plaque.pivot_offset = plaque.size / 2.0)
	body.add_child(plaque)
	body.move_child(plaque, roll_label.get_index() + 1)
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
	reduce_button = button("Reduce motion: off", toggle_motion)
	body.add_child(reduce_button)
	Telemetry.switch_after(reduce_button)
	body.add_child(button("Copy challenge for a friend", share))
	if puzzles.is_empty():
		status.text = "No puzzles found."
		return
	index = clampi(practice, 0, puzzles.size() - 1)
	restart_and_resume()

func lid_style() -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = Color("#476561")
	s.set_corner_radius_all(9)
	s.border_color = BRASS
	s.set_border_width_all(2)
	return s

func show_plaque() -> void:
	plaque.visible = true
	if plaque_tween != null and plaque_tween.is_valid():
		plaque_tween.kill()
	plaque.pivot_offset = plaque.size / 2.0
	if reduce_motion:
		plaque_tween = null
		plaque.scale = Vector2.ONE
		plaque.modulate.a = 1.0
		return
	plaque.scale = Vector2(0.92, 0.92)
	plaque.modulate.a = 0.0
	plaque_tween = create_tween()
	plaque_tween.set_parallel(true)
	plaque_tween.tween_property(plaque, "scale", Vector2.ONE, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)
	plaque_tween.tween_property(plaque, "modulate:a", 1.0, 0.35).set_trans(Tween.TRANS_QUAD).set_ease(Tween.EASE_OUT)

func hide_plaque() -> void:
	if plaque_tween != null and plaque_tween.is_valid():
		plaque_tween.kill()
	plaque_tween = null
	plaque.visible = false
	plaque.scale = Vector2.ONE
	plaque.modulate.a = 1.0

func toggle_motion() -> void:
	reduce_motion = not reduce_motion
	save_progress()
	if reduce_motion and plaque.visible:
		show_plaque()
	refresh()

func rolls() -> Array:
	return puzzles[index]["rolls"]

func tiles_text(group: int) -> String:
	var parts := PackedStringArray()
	for i in range(9):
		if group & (1 << i):
			parts.append(str(i + 1))
	return " + ".join(parts)

func restart_and_resume() -> void:
	var stored_key := board_key
	var stored_history := board_history.duplicate()
	restart()
	board_key = stored_key
	board_history = stored_history
	try_resume()

func restart() -> void:
	if puzzles.is_empty():
		return
	mask = Rules.FULL
	selected = 0
	step = 0
	hint_stage = 0
	history.clear()
	note = ""
	hide_plaque()
	store_board()
	refresh()

func tap_tile(i: int) -> void:
	var bit := 1 << i
	hint_stage = 0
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
	hint_stage = 0
	note = ""
	if mask == 0 and step == rolls().size():
		solved[progress_key()] = true
		save_progress()
		show_plaque()
	store_board()
	refresh()

func practice_solved_count() -> int:
	var count := 0
	for puzzle in puzzles:
		if solved.has("practice:%d" % int(puzzle["id"])):
			count += 1
	return count

func progress_key() -> String:
	return ("daily:%d:" % day if daily else "practice:") + str(int(puzzles[index]["id"]))

func undo() -> void:
	if history.is_empty():
		return
	mask |= int(history.pop_back())
	step -= 1
	selected = 0
	hint_stage = 0
	note = ""
	hide_plaque()
	store_board()
	refresh()

func show_hint() -> void:
	if step >= rolls().size():
		return
	if hint_stage == 0:
		var counts := Rules.safe_count(mask, rolls(), step)
		if counts[0] == 0:
			note = "No perfect ending from here. Undo a move or restart."
		else:
			note = "%d of %d %s to close %d %s a perfect zero. Press Hint again to see one." % [
				counts[0],
				counts[1],
				"way" if counts[1] == 1 else "ways",
				int(rolls()[step]),
				"keeps" if counts[0] == 1 else "keep",
			]
			hint_stage = 1
	else:
		var move := Rules.hint(mask, rolls(), step)
		if move == 0:
			note = "No perfect ending from here. Undo a move or restart."
		else:
			selected = move
			note = "This selection leaves a route to zero. Close it when ready."
		hint_stage = 0
	refresh()

func store_board() -> void:
	if daily:
		return
	if not history.is_empty() and step < rolls().size():
		board_key = progress_key()
		board_history = history.duplicate()
	else:
		board_key = ""
		board_history = []
	save_progress()

func clear_board() -> void:
	mask = Rules.FULL
	selected = 0
	step = 0
	hint_stage = 0
	history.clear()
	board_key = ""
	board_history = []

func replay_board(saved: Array) -> bool:
	var r := rolls()
	if saved.size() >= r.size():
		return false
	for i in range(saved.size()):
		var raw = saved[i]
		if typeof(raw) != TYPE_INT and typeof(raw) != TYPE_FLOAT:
			return false
		if float(raw) != floor(float(raw)):
			return false
		var group := int(raw)
		if group <= 0 or (group & mask) != group or Rules.tile_sum(group) != int(r[i]):
			return false
		mask ^= group
		history.append(group)
		step += 1
	return true

func try_resume() -> bool:
	if daily:
		return false
	if board_key == progress_key() and not board_history.is_empty() and replay_board(board_history):
		hide_plaque()
		store_board()
		refresh()
		return true
	clear_board()
	save_progress()
	return false

func refresh() -> void:
	if puzzles.is_empty():
		return
	var r := rolls()
	var ended := step >= r.size()
	var dead := not ended and Rules.legal(mask, int(r[step])).is_empty()
	var forecast := PackedStringArray()
	for i in range(r.size()):
		var value := str(int(r[i]))
		if ended or i < step:
			forecast.append("✓")
		elif i == step:
			forecast.append("[%s]" % value)
		else:
			forecast.append(value)
	roll_label.text = "Rolls: " + " · ".join(forecast) + (" — done" if ended else "")
	var entries := PackedStringArray()
	for i in range(history.size()):
		entries.append("%d → %s" % [int(r[i]), tiles_text(history[i])])
	ledger_label.text = "Closed: " + (" · ".join(entries) if not entries.is_empty() else "nothing yet")
	ledger_label.add_theme_font_size_override("font_size", 22 if large else 19)
	var title := str(puzzles[index].get("name", ""))
	if daily:
		subtitle.text = "Daily puzzle · " + title
	else:
		subtitle.text = "Practice · %02d / %02d · %s · %d of %d solved" % [index + 1, puzzles.size(), title, practice_solved_count(), puzzles.size()]
	if solved.has(progress_key()):
		subtitle.text += " · solved before"
	subtitle.add_theme_font_size_override("font_size", 20 if large else 18)
	for i in range(9):
		var bit := 1 << i
		var b := tiles[i]
		b.disabled = not (mask & bit) or ended
		b.text = ("%d ✓" % (i+1)) if selected & bit else (str(i+1) if mask & bit else "—")
		b.add_theme_font_size_override("font_size", 32 if large else 27)
	status.text = "Every tile closed on its roll. Next puzzle when you are ready." if ended and mask == 0 else ("No legal move. Undo or restart." if dead else ("Selected %d of %d. Remaining score %d." % [Rules.tile_sum(selected), int(r[step]), Rules.tile_sum(mask)] if not ended else "Round ended."))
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
	reduce_button.text = "Reduce motion: on" if reduce_motion else "Reduce motion: off"
	plaque_label.add_theme_font_size_override("font_size", 30 if large else 26)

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
	if daily:
		restart()
	else:
		restart_and_resume()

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
	var stored_key = c.get_value("state","board_key","")
	if stored_key is String:
		board_key = stored_key
	var stored_history = c.get_value("state","board_history",[])
	if stored_history is Array:
		board_history = stored_history.duplicate()
	reduce_motion = bool(c.get_value("state","reduce_motion",false))

func save_progress() -> void:
	var c := ConfigFile.new()
	c.set_value("state","version",1)
	c.set_value("state","solved",solved)
	c.set_value("state","practice",practice)
	c.set_value("state","large",large)
	c.set_value("state","board_key",board_key)
	c.set_value("state","board_history",board_history)
	c.set_value("state","reduce_motion",reduce_motion)
	if c.save(SAVE + ".tmp") != OK or DirAccess.rename_absolute(ProjectSettings.globalize_path(SAVE + ".tmp"), ProjectSettings.globalize_path(SAVE)) != OK:
		note = "Progress could not be saved."
