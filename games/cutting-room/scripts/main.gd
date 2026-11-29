extends Control
## Cutting Room: a turn-based merge puzzle that cuts story beats into a film.
## All rules live in rules.gd and poster.gd; this file only builds the UI and
## routes input to them.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Poster = preload("res://scripts/poster.gd")
const Progress = preload("res://scripts/progress.gd")

const TITLE: String = "Cutting Room"
const SWIPE_MIN: float = 40.0
const ROMAN: Array = ["I", "II", "III", "IV"]
# Latin-1 marks only: the default Godot font has them on every platform.
const GLYPHS: Array = ["", "•", "+", "×", "÷", "*"]
const MONTAGE_GLYPH: String = "¦"
const KEY_DIRS: Dictionary = {
	KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
	KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
}
# Projection booth palette: charcoal, film-stock cream, amber lamp.
const PAPER: Color = Color("#1B1A1F")
const SURFACE: Color = Color("#2A2830")
const SURFACE_RAISED: Color = Color("#3A3742")
const SURFACE_LOW: Color = Color("#24222A")
const INK: Color = Color("#F3EBDD")
const MUTED: Color = Color("#C9BFAE")
const ACCENT: Color = Color("#F2B233")
const DARK_INK: Color = Color("#1B1A1F")
const FOCUS: Color = Color("#FFD35C")
const EDGE: Color = Color("#5A5563")
const TIER_EDGE: Color = Color("#4A4650")
const TIER_FILL: Array = [
	Color("#2A2830"), Color("#E9DFC9"), Color("#D9C27A"),
	Color("#E08A4B"), Color("#7FB7C9"), Color("#F2B233"),
]
# Montage is tier 1 but reads apart from base beats: steel fill and a broken-bar glyph.
const MONTAGE_FILL: Color = Color("#B9C7D3")

var data: Dictionary = {}
var game: Dictionary = {}
var swipe_from: Vector2 = Vector2.INF
var page: VBoxContainer
var tray: PanelContainer
var board_grid: GridContainer
var cell_panels: Array = []
var name_labels: Array = []
var mark_labels: Array = []
var score_label: Label
var best_label: Label
var moves_label: Label
var status_label: Label
var undo_button: Button
var pad_buttons: Dictionary = {}
var poster_panel: PanelContainer
var poster_title: Label
var poster_genre: Label
var poster_stars: Label
var poster_tagline: Label
var copied_label: Label
var howto_panel: PanelContainer
var reduce_motion_toggle: CheckButton
var dialog: ConfirmationDialog


func _ready() -> void:
	data = Progress.load_saved(_new_seed())
	game = data["game"]
	_build_ui()
	_refresh()


func _new_seed() -> int:
	return int(Time.get_ticks_usec() ^ int(Time.get_unix_time_from_system() * 1000.0)) & 0x7FFFFFFF


# ---------------------------------------------------------------- UI building

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = PAPER
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	var scroll := ScrollContainer.new()
	add_child(scroll)
	scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll)
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 12)
	margin.add_theme_constant_override("margin_right", 12)
	margin.add_theme_constant_override("margin_top", 16)
	margin.add_theme_constant_override("margin_bottom", 24)
	scroll.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 12)
	margin.add_child(page)
	_add_header()
	_add_stats()
	_add_poster()
	_add_board()
	status_label = _label("", 16)
	page.add_child(status_label)
	_add_pad()
	_add_actions()
	_add_howto()
	page.add_child(_label("No timer, no account, no ads, no network. Progress stays on this device.", 16, MUTED))
	dialog = ConfirmationDialog.new()
	dialog.title = "New film?"
	dialog.dialog_text = "Start a new film? The cuts in this run will be lost."
	dialog.confirmed.connect(_new_run)
	add_child(dialog)


func _add_header() -> void:
	page.add_child(_label("CUTTING ROOM · FILM IN FOUR ACTS", 16, ACCENT))
	page.add_child(_label("Cut story beats into a hit.", 28))
	page.add_child(_label("Swipe, or use the arrows, to slide every beat toward one edge. Two beats merge only when the recipe book says they make a scene, or when they are two identical base beats.", 16, MUTED))


func _add_stats() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	score_label = _label("", 18)
	best_label = _label("", 18)
	moves_label = _label("", 18)
	row.add_child(score_label)
	row.add_child(best_label)
	row.add_child(moves_label)
	page.add_child(row)


func _add_poster() -> void:
	poster_panel = PanelContainer.new()
	poster_panel.add_theme_stylebox_override("panel", _panel_style(SURFACE, ACCENT, 16, 14))
	poster_panel.visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	poster_panel.add_child(column)
	column.add_child(_label("THE WRAP", 16, ACCENT))
	poster_title = _label("", 28)
	column.add_child(poster_title)
	poster_genre = _label("", 18)
	column.add_child(poster_genre)
	poster_stars = _label("", 24, ACCENT)
	column.add_child(poster_stars)
	poster_tagline = _label("", 16, MUTED)
	column.add_child(poster_tagline)
	copied_label = _label("", 16, ACCENT)
	column.add_child(copied_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_button("Share poster", _on_share, true))
	row.add_child(_button("New film", _new_run))
	column.add_child(row)
	page.add_child(poster_panel)


func _add_board() -> void:
	tray = PanelContainer.new()
	tray.add_theme_stylebox_override("panel", _panel_style(SURFACE, EDGE, 16, 8))
	tray.mouse_filter = Control.MOUSE_FILTER_STOP
	tray.gui_input.connect(_on_board_input)
	page.add_child(tray)
	board_grid = GridContainer.new()
	board_grid.columns = Rules.SIZE + 1
	board_grid.add_theme_constant_override("h_separation", 4)
	board_grid.add_theme_constant_override("v_separation", 4)
	tray.add_child(board_grid)
	board_grid.add_child(_spacer(48, 24))
	for c in range(Rules.SIZE):
		board_grid.add_child(_centered(_label("Beat %d" % (c + 1), 16, MUTED)))
	for r in range(Rules.SIZE):
		board_grid.add_child(_centered(_label("Act " + str(ROMAN[r]), 16, MUTED), 48))
		for c in range(Rules.SIZE):
			_add_cell(r * Rules.SIZE + c)


func _add_cell(index: int) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 96)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var name_label := _label("", 16, DARK_INK)
	name_label.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	name_label.autowrap_mode = TextServer.AUTOWRAP_ARBITRARY
	column.add_child(name_label)
	var mark := _label("", 16, DARK_INK)
	mark.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	column.add_child(mark)
	board_grid.add_child(panel)
	cell_panels.append(panel)
	name_labels.append(name_label)
	mark_labels.append(mark)


func _add_pad() -> void:
	var center := CenterContainer.new()
	page.add_child(center)
	var pad := GridContainer.new()
	pad.columns = 3
	pad.add_theme_constant_override("h_separation", 8)
	pad.add_theme_constant_override("v_separation", 8)
	center.add_child(pad)
	var layout: Array = [["", ""], ["Up", "up"], ["", ""], ["Left", "left"], ["", ""], ["Right", "right"],
		["", ""], ["Down", "down"], ["", ""]]
	for item in layout:
		if str(item[1]) == "":
			pad.add_child(_spacer(96, 56))
		else:
			var button := _button(str(item[0]), _on_direction.bind(str(item[1])))
			button.custom_minimum_size = Vector2(96, 56)
			button.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
			button.accessibility_name = "Swipe " + str(item[0])
			pad_buttons[str(item[1])] = button
			pad.add_child(button)


func _add_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	undo_button = _button("Undo", _on_undo)
	row.add_child(undo_button)
	row.add_child(_button("Restart", _on_restart))
	row.add_child(_button("How to play", _on_toggle_howto))
	reduce_motion_toggle = CheckButton.new()
	reduce_motion_toggle.text = "Reduce motion"
	reduce_motion_toggle.accessibility_name = "Reduce motion"
	reduce_motion_toggle.custom_minimum_size = Vector2(0, 48)
	reduce_motion_toggle.add_theme_font_size_override("font_size", 17)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		reduce_motion_toggle.add_theme_color_override(mode, INK)
	reduce_motion_toggle.button_pressed = bool(data["reduce_motion"])
	reduce_motion_toggle.toggled.connect(_on_reduce_toggled)
	page.add_child(reduce_motion_toggle)


func _add_howto() -> void:
	howto_panel = PanelContainer.new()
	howto_panel.add_theme_stylebox_override("panel", _panel_style(SURFACE, EDGE, 16, 14))
	howto_panel.visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	howto_panel.add_child(column)
	column.add_child(_label("How a cut works", 20))
	column.add_child(_label("Beats slide toward the edge you swipe. Two neighbouring beats merge only if the recipe book pairs them, or if they are two identical base beats, which make a Montage. Each beat merges at most once per swipe. Two Montages cut to black and both leave the board. Anything else bumps and stops. Each swipe that moves something adds one beat: half the time it is the partner of an unpaired beat already on the board.", 16, MUTED))
	column.add_child(_label("Merge points: Tier 2 = 10, Tier 3 = 40, Tier 4 = 160, Tier 5 = 640. Montage and cut to black = 5.", 16, MUTED))
	column.add_child(_label("Recipe book", 20))
	var book := GridContainer.new()
	book.columns = 2
	book.add_theme_constant_override("h_separation", 12)
	book.add_theme_constant_override("v_separation", 6)
	for row in Rules.recipe_rows():
		var pair: String = "%s + %s" % [Rules.NAMES[row["a"]], Rules.NAMES[row["b"]]]
		var result: String = str(row["result"])
		book.add_child(_label(pair, 16))
		book.add_child(_label("= %s (Tier %d)" % [Rules.NAMES[result], Rules.tier_of(result)], 16, ACCENT))
	book.add_child(_label("Two same base beats", 16))
	book.add_child(_label("= Montage (+5)", 16, ACCENT))
	book.add_child(_label("Montage + Montage", 16))
	book.add_child(_label("= Cut to black (+5)", 16, ACCENT))
	column.add_child(book)
	column.add_child(_label("The wrap comes when no swipe changes the board. Then the film gets a genre, a title and a star rating. Share copies the plain text.", 16, MUTED))
	page.add_child(howto_panel)


# ---------------------------------------------------------------- small builders

func _label(text_value: String, px: int, color: Color = INK) -> Label:
	var item := Label.new()
	item.text = text_value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	item.add_theme_font_size_override("font_size", px)
	item.add_theme_color_override("font_color", color)
	return item


func _centered(child: Control, min_width: float = 0.0) -> Control:
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.custom_minimum_size = Vector2(min_width, 24)
	child.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return child


func _spacer(width: float, height: float) -> Control:
	var item := Control.new()
	item.custom_minimum_size = Vector2(width, height)
	item.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return item


func _panel_style(bg: Color, border: Color, radius: int, pad: int = 0) -> StyleBoxFlat:
	var shape := StyleBoxFlat.new()
	shape.bg_color = bg
	shape.border_color = border
	shape.set_border_width_all(1)
	shape.set_corner_radius_all(radius)
	shape.set_content_margin_all(pad)
	return shape


func _button(title: String, cb: Callable, primary: bool = false) -> Button:
	var item := Button.new()
	item.text = title
	item.accessibility_name = title
	item.custom_minimum_size = Vector2(0, 56)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	item.add_theme_font_size_override("font_size", 17)
	var bg: Color = ACCENT if primary else SURFACE_RAISED
	var ink: Color = DARK_INK if primary else INK
	item.add_theme_stylebox_override("normal", _panel_style(bg, EDGE, 12, 6))
	item.add_theme_stylebox_override("hover", _panel_style(bg.lightened(0.08), EDGE, 12, 6))
	item.add_theme_stylebox_override("pressed", _panel_style(bg.darkened(0.1), EDGE, 12, 6))
	item.add_theme_stylebox_override("disabled", _panel_style(SURFACE, EDGE, 12, 6))
	var focus := _panel_style(Color(0, 0, 0, 0), FOCUS, 12, 6)
	focus.set_border_width_all(3)
	item.add_theme_stylebox_override("focus", focus)
	for mode in ["font_color", "font_hover_color", "font_pressed_color", "font_focus_color"]:
		item.add_theme_color_override(mode, ink)
	item.add_theme_color_override("font_disabled_color", MUTED)
	item.pressed.connect(cb)
	return item


# ---------------------------------------------------------------- refresh

func _refresh() -> void:
	score_label.text = "Score %d" % int(game["score"])
	best_label.text = "Best %d" % int(data["best"])
	moves_label.text = "Moves %d" % int(game["moves"])
	var board: Array = game["board"]
	for i in range(Rules.CELLS):
		_paint_cell(i, str(board[i]))
	undo_button.disabled = (game["history"] as Array).is_empty()
	poster_panel.visible = bool(game["over"])
	copied_label.text = ""
	if poster_panel.visible:
		_show_poster()


func _paint_cell(index: int, id: String) -> void:
	var panel: PanelContainer = cell_panels[index]
	var name_label: Label = name_labels[index]
	var mark: Label = mark_labels[index]
	var where: String = "Row %d, Beat %d" % [index / Rules.SIZE + 1, index % Rules.SIZE + 1]
	if id == "":
		panel.add_theme_stylebox_override("panel", _panel_style(SURFACE_LOW, SURFACE_RAISED, 10, 6))
		name_label.text = "Empty"
		name_label.add_theme_color_override("font_color", MUTED)
		mark.text = ""
		panel.accessibility_name = where + ": empty"
		return
	var tier: int = Rules.tier_of(id)
	var is_montage: bool = id == Rules.MONTAGE
	var fill: Color = MONTAGE_FILL if is_montage else TIER_FILL[tier]
	var glyph: String = MONTAGE_GLYPH if is_montage else GLYPHS[tier]
	panel.add_theme_stylebox_override("panel", _panel_style(fill, TIER_EDGE, 10, 6))
	name_label.text = str(Rules.NAMES[id])
	name_label.add_theme_color_override("font_color", DARK_INK)
	mark.text = "%s Tier %d" % [glyph, tier]
	panel.accessibility_name = "%s: %s, tier %d" % [where, Rules.NAMES[id], tier]


func _show_poster() -> void:
	var poster: Dictionary = Poster.make(game)
	poster_title.text = str(poster["title"])
	poster_genre.text = str(poster["genre"])
	poster_stars.text = Poster.star_text(int(poster["stars"]))
	poster_tagline.text = str(poster["tagline"])


func _flash_changes(before: Array) -> void:
	if bool(data["reduce_motion"]):
		return
	var board: Array = game["board"]
	for i in range(Rules.CELLS):
		if str(before[i]) != str(board[i]) and str(board[i]) != "":
			var panel: PanelContainer = cell_panels[i]
			panel.modulate = Color(1, 1, 1, 0.35)
			var tween: Tween = panel.create_tween()
			tween.tween_property(panel, "modulate", Color.WHITE, 0.18)


func _save() -> void:
	data["game"] = game
	if not Progress.save(data):
		status_label.text = "Could not save on this device. Play continues."


# ---------------------------------------------------------------- actions

func _on_direction(direction: String) -> void:
	if bool(game["over"]):
		status_label.text = "This film is wrapped. Start a new film to play again."
		return
	var before: Array = (game["board"] as Array).duplicate()
	var slid: Dictionary = Rules.slide_board(before, direction)
	var merges: int = int(slid["merges"])
	var next: Dictionary = Rules.apply_move(game, direction)
	if not bool(next["changed"]):
		status_label.text = "Nothing moves %s. Try another way." % direction
		return
	var gained: int = int(next["score"]) - int(game["score"])
	game = next
	data = Progress.with_best(data, int(game["score"]))
	if bool(game["over"]):
		data = Progress.record_poster(data, Poster.make(game))
		status_label.text = "No swipe changes the board. The film is wrapped."
	elif int(slid["blackouts"]) > 0:
		status_label.text = "Cut to black! Two Montages leave the board. +%d points." % gained
	elif int(slid["montages"]) > 0:
		status_label.text = "Montage! Two identical beats cut together. +%d points." % gained
	elif merges > 0:
		status_label.text = "Cut! Two beats became a scene. +%d points." % gained
	else:
		status_label.text = "Beats slid %s and bumped. No recipe matched." % direction
	_save()
	_refresh()
	_flash_changes(before)


func _on_undo() -> void:
	if (game["history"] as Array).is_empty():
		return
	game = Rules.undo(game)
	_save()
	_refresh()
	status_label.text = "Undid the last swipe."


func _on_restart() -> void:
	dialog.popup_centered()


func _new_run() -> void:
	game = Rules.new_game(_new_seed())
	_save()
	_refresh()
	status_label.text = "New film. Swipe to start cutting."


func _on_share() -> void:
	DisplayServer.clipboard_set(Poster.share_text(Poster.make(game)))
	copied_label.text = "Copied"


func _on_toggle_howto() -> void:
	howto_panel.visible = not howto_panel.visible


func _on_reduce_toggled(on: bool) -> void:
	data["reduce_motion"] = on
	_save()


func _on_board_input(event: InputEvent) -> void:
	if not (event is InputEventMouseButton):
		return
	var press := event as InputEventMouseButton
	if press.button_index != MOUSE_BUTTON_LEFT:
		return
	if press.pressed:
		swipe_from = press.position
	elif swipe_from != Vector2.INF:
		var direction: String = _swipe_direction(press.position - swipe_from)
		swipe_from = Vector2.INF
		if direction != "":
			_on_direction(direction)


static func _swipe_direction(delta: Vector2) -> String:
	if delta.length() < SWIPE_MIN:
		return ""
	if absf(delta.x) > absf(delta.y):
		return "right" if delta.x > 0.0 else "left"
	return "down" if delta.y > 0.0 else "up"


func _unhandled_input(event: InputEvent) -> void:
	if not (event is InputEventKey):
		return
	var key := event as InputEventKey
	if not key.pressed or key.echo or dialog.visible:
		return
	if KEY_DIRS.has(key.keycode):
		_on_direction(str(KEY_DIRS[key.keycode]))
		get_viewport().set_input_as_handled()
