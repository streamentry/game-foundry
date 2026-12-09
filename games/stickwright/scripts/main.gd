extends Control

const Rules = preload("res://scripts/rules.gd")
const Board = preload("res://scripts/board.gd")
const SafeArea = preload("res://scripts/safe_area.gd")
const Feedback = preload("res://scripts/feedback.gd")
const Display = preload("res://scripts/display.gd")
const Motion = preload("res://scripts/motion.gd")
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
var completed: Dictionary = {}
var save_error := false
var motion := Motion.new()
var board: Board
var heading: Label
var caption: Label
var status: Label
var hint_button: Button
var reset_button: Button
var daily_button: Button
var next_button: Button
var reduce_button: Button
var share_button: Button
var show_squares_button: Button
var _reveal_tween: Tween
var hint_step := 0
var tried: Dictionary = {}
var shelf: GridContainer
var shelf_summary: Label

func _ready() -> void:
	motion.owner = self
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

func button(value: String, action: Callable, toggle := false) -> Button:
	var b := Button.new()
	b.text = value
	b.toggle_mode = toggle
	b.custom_minimum_size.y = 50
	b.add_theme_font_size_override("font_size", 19)
	for state in ["normal", "hover", "pressed", "hover_pressed", "disabled", "focus"]:
		var s := StyleBoxFlat.new()
		s.bg_color = Color("#FFFAEF") if state == "normal" else Color("#E5DBC4")
		s.border_color = INK
		# A switch that is on is drawn with a heavier outline as well as a darker fill,
		# so its state is not carried by colour alone.
		var heavy: bool = state == "focus" or (toggle and (state == "pressed" or state == "hover_pressed"))
		s.set_border_width_all(3 if heavy else 1)
		s.set_corner_radius_all(10)
		b.add_theme_stylebox_override(state, s)
	for key in ["font_color","font_hover_color","font_pressed_color","font_focus_color","font_disabled_color"]:
		b.add_theme_color_override(key, INK)
	if toggle:
		b.toggled.connect(action)
	else:
		b.pressed.connect(action)
	return b

func build_ui() -> void:
	var bg := ColorRect.new()
	bg.color = PAPER
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var scroll := ScrollContainer.new()
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	add_child(scroll)
	SafeArea.attach(scroll)
	(func() -> void: Feedback.attach_toggles(self)).call_deferred()
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left","right","top","bottom"]:
		margin.add_theme_constant_override("margin_"+side, 14)
	scroll.add_child(margin)
	var body := VBoxContainer.new()
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	body.add_theme_constant_override("separation", 10)
	margin.add_child(body)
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
	# Three labels at 19 px do not fit one 347 px row, so this switch gets its own full-width line.
	show_squares_button = button("Show squares", on_show_squares_toggled, true)
	show_squares_button.name = "ShowSquaresToggle"
	show_squares_button.accessibility_name = "Show squares"
	show_squares_button.accessibility_description = "Outlines every complete square on the board. Not saved."
	body.add_child(show_squares_button)
	next_button = button("Next puzzle", next_round)
	body.add_child(next_button)
	daily_button = button("Daily", toggle_daily)
	body.add_child(daily_button)
	share_button = button("Copy puzzle for a friend", share)
	body.add_child(share_button)
	shelf_summary = label("", 18)
	shelf_summary.name = "ShelfSummary"
	body.add_child(shelf_summary)
	var shelf_center := CenterContainer.new()
	body.add_child(shelf_center)
	shelf = GridContainer.new()
	shelf.name = "Shelf"
	shelf.columns = 6
	shelf.add_theme_constant_override("h_separation", 6)
	shelf.add_theme_constant_override("v_separation", 6)
	shelf_center.add_child(shelf)
	for i in puzzles.size():
		var tile := Button.new()
		tile.name = "Tile%02d" % (i+1)
		tile.text = "%02d" % (i+1)
		tile.toggle_mode = false
		tile.custom_minimum_size = Vector2(48, 48)
		tile.add_theme_font_size_override("font_size", 18)
		tile.pressed.connect(open_from_shelf.bind(i))
		shelf.add_child(tile)
	body.add_child(label("Workshop settings", 18))
	var settings := VBoxContainer.new()
	settings.name = "SettingsColumn"
	settings.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	settings.add_theme_constant_override("separation", 8)
	body.add_child(settings)
	reduce_button = button("Reduce motion", set_reduced_motion, true)
	reduce_button.name = "ReduceMotionToggle"
	reduce_button.accessibility_name = "Reduce motion"
	reduce_button.accessibility_description = "Turns off shaking, popping and confetti. Moves still happen instantly."
	reduce_button.set_pressed_no_signal(motion.reduced_motion)
	settings.add_child(reduce_button)
	body.add_child(label("Count all complete squares: small, medium and large. Tap a stick, then a dotted edge. No timer.", 16))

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
	_stop_reveal()
	mask = int(puzzles[index]["mask"])
	selected = -1
	solved = false
	hint_step = 0
	tried.clear()
	board.hint_dest = -1
	hint_button.text = "Free hint"
	share_button.text = "Copy puzzle for a friend"
	update_view("Tap any wooden stick to pick it up.")

func update_view(message: String) -> void:
	var p: Dictionary = puzzles[index]
	heading.text = "Make %d squares." % int(p["target"])
	caption.text = ("%s · Now %d squares" % ["Daily" if daily else "Practice %02d/%02d" % [index+1,puzzles.size()], Rules.count_squares(mask)]) + (" · Solved before" if completed.has(key()) and not solved else "")
	board.tried_from = _tried_from_selected()
	board.display(mask, selected, solved)
	_sync_squares()
	status.text = message + ("\nProgress could not be saved." if save_error else "")
	hint_button.disabled = solved
	daily_button.text = "Practice" if daily else "Daily"
	next_button.text = "Back to practice" if daily else "Next puzzle"
	refresh_shelf()

func shelf_counts() -> Vector2i:
	var solved_count := 0
	for p in puzzles:
		if completed.has("practice:%d" % int(p["id"])):
			solved_count += 1
	return Vector2i(solved_count, puzzles.size())

func daily_done_today() -> bool:
	if puzzles.is_empty():
		return false
	var now := int(Time.get_unix_time_from_system())
	var today := floori(float(now)/86400.0)
	var pid := int(puzzles[Rules.daily_index(now, puzzles.size())]["id"])
	return completed.has("daily:%d:%d" % [today, pid])

func _tile_box(bg: Color, border: Color, width: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(width)
	s.set_corner_radius_all(8)
	return s

func refresh_shelf() -> void:
	if shelf == null or shelf_summary == null or puzzles.is_empty():
		return
	for i in mini(puzzles.size(), shelf.get_child_count()):
		_style_tile(shelf.get_child(i) as Button, i)
	var counts := shelf_counts()
	shelf_summary.text = "Workshop shelf: %d of %d squared\nToday's daily: %s" % [
		counts.x, counts.y, "solved" if daily_done_today() else "not yet solved"]

func _style_tile(tile: Button, i: int) -> void:
	var solved_here := completed.has("practice:%d" % int(puzzles[i]["id"]))
	var current := not daily and i == index
	# Solved = filled dark tile; unsolved = outlined light tile. The fill, not colour alone, carries the state.
	var fill := INK if solved_here else Color("#FFFAEF")
	var hover_fill := Color("#34504F") if solved_here else Color("#E5DBC4")
	var ink := PAPER if solved_here else INK
	var edge := ACCENT if current else INK
	var width := 4 if current else (3 if solved_here else 1)
	var ring := PAPER if solved_here else ACCENT
	var normal := _tile_box(fill, edge, width)
	tile.add_theme_stylebox_override("normal", normal)
	tile.add_theme_stylebox_override("disabled", normal)
	tile.add_theme_stylebox_override("hover", _tile_box(hover_fill, edge, width))
	tile.add_theme_stylebox_override("pressed", _tile_box(hover_fill, edge, width))
	tile.add_theme_stylebox_override("hover_pressed", _tile_box(hover_fill, edge, width))
	tile.add_theme_stylebox_override("focus", _tile_box(fill, ring, 3))
	for item in ["font_color", "font_hover_color", "font_pressed_color", "font_hover_pressed_color", "font_focus_color", "font_disabled_color"]:
		tile.add_theme_color_override(item, ink)
	var number := i + 1
	tile.accessibility_name = "Puzzle %d, %s" % [number, "solved" if solved_here else "not solved yet"]
	tile.tooltip_text = tile.accessibility_name

func open_from_shelf(i: int) -> void:
	if puzzles.is_empty():
		return
	Feedback.play("page", self)
	daily = false
	load_round(i)

func tap_edge(id: int) -> void:
	if puzzles.is_empty() or solved or id < 0 or id >= 24:
		return
	Feedback.play("tap", self)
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
		board.hint_dest = -1
		hint_button.text = "Free hint"
		completed[key()] = true
		save_progress()
		# celebrate() owns the solve sound and the confetti, so the solve plays once.
		motion.celebrate(self, board.get_global_rect().get_center(), [ACCENT, INK, PAPER])
		update_view("Exactly %d squares. One beautiful move!" % found)
		_light_squares(found)
	else:
		tried[Vector2i(selected, id)] = found
		selected = -1
		motion.shake(board)
		update_view("That makes %d squares, not %d. Board restored; that spot is marked with an x." % [found, int(puzzles[index]["target"])])

func _tried_from_selected() -> Array:
	var result: Array = []
	if selected < 0:
		return result
	for key_pair in tried.keys():
		if key_pair.x == selected:
			result.append(key_pair.y)
	return result

func on_show_squares_toggled(_on: bool) -> void:
	_sync_squares()

# Squares are lit on every board state: the switch decides while playing, and a solve always lights them.
func _sync_squares() -> void:
	if _reveal_tween and _reveal_tween.is_running():
		return
	board.set_squares(solved or show_squares_button.button_pressed, Rules.count_squares(mask))

func _light_squares(total: int) -> void:
	_stop_reveal()
	if motion.reduced_motion or total <= 0:
		board.set_squares(true, total)
		return
	board.set_squares(true, 0)
	_reveal_tween = create_tween()
	_reveal_tween.tween_method(board.reveal_to, 0.0, float(total), 0.09 * total)

func _stop_reveal() -> void:
	if _reveal_tween and _reveal_tween.is_valid():
		_reveal_tween.kill()
	_reveal_tween = null

func hint() -> void:
	if puzzles.is_empty() or solved:
		return
	var moves := Rules.solutions(mask, int(puzzles[index]["target"]))
	if moves.is_empty():
		return
	selected = moves[0].x
	Feedback.play("place", self)
	if hint_step == 0:
		hint_step = 1
		hint_button.text = "Show where it goes"
		update_view("Hint: this highlighted stick is the one to move.")
		return
	hint_step = 2
	board.hint_dest = moves[0].y
	hint_button.text = "Show the hint again"
	update_view("Hint: move the lifted stick to the ringed dotted edge.")

func next_round() -> void:
	if puzzles.is_empty():
		return
	if daily:
		toggle_daily()
	else:
		Feedback.play("page", self)
		load_round(index+1)

func toggle_daily() -> void:
	if puzzles.is_empty():
		return
	Feedback.play("page", self)
	daily = not daily
	if daily:
		var now := int(Time.get_unix_time_from_system())
		day = floori(float(now)/86400.0)
		load_round(Rules.daily_index(now,puzzles.size()))
	else:
		load_round(practice)

func set_reduced_motion(on: bool) -> void:
	motion.reduced_motion = on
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
	# Saves from before the shared display kit kept Larger text here; carry it over once.
	if bool(c.get_value("state","large",false)) and not FileAccess.file_exists(Display.PATH):
		Display.set_large_text(true)
	motion.reduced_motion = bool(c.get_value("state","reduced_motion",false))

func save_progress() -> void:
	var c := ConfigFile.new()
	c.set_value("state","version",1)
	c.set_value("state","completed",completed)
	c.set_value("state","practice",practice)
	c.set_value("state","reduced_motion",motion.reduced_motion)
	var tmp := SAVE+".tmp"
	save_error = c.save(tmp) != OK
	if not save_error:
		save_error = DirAccess.rename_absolute(ProjectSettings.globalize_path(tmp),ProjectSettings.globalize_path(SAVE)) != OK
