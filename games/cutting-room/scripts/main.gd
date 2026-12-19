extends Control
## Cutting Room: a turn-based merge puzzle that cuts story beats into a film.
## All rules live in rules.gd and poster.gd; this file builds the UI and routes
## input to them.
const SafeArea = preload("res://scripts/safe_area.gd")
const Rules = preload("res://scripts/rules.gd")
const Poster = preload("res://scripts/poster.gd")
const Progress = preload("res://scripts/progress.gd")
const StarRow = preload("res://scripts/star_row.gd")
const TileLabels = preload("res://scripts/tile_labels.gd")
const QaAutoplay = preload("res://scripts/qa_autoplay.gd")
const Feel = preload("res://scripts/feel.gd")
const Telemetry = preload("res://scripts/telemetry/telemetry.gd")

const TITLE: String = "Cutting Room"
const SWIPE_MIN: float = 40.0
const NO_SWIPE: int = -99
const MOUSE_SWIPE: int = -2
const ROMAN: Array = ["I", "II", "III", "IV"]
# Latin-1 marks only: the built-in font has them on every platform (test_glyphs.gd).
const GLYPHS: Array = ["", "•", "+", "×", "÷", "*"]
const MONTAGE_GLYPH: String = "¦"
const KEY_DIRS: Dictionary = {
	KEY_LEFT: "left", KEY_A: "left", KEY_RIGHT: "right", KEY_D: "right",
	KEY_UP: "up", KEY_W: "up", KEY_DOWN: "down", KEY_S: "down",
}
const PAD_LAYOUT: Array = [["Up", "up"], ["Left", "left"], ["Right", "right"], ["Down", "down"]]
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
# Status and panel text. Plain text only; test_glyphs.gd checks every one.
const MSG_NOTHING: String = "Nothing moves %s. Try another way."
const MSG_WRAPPED_REFUSE: String = "This film is wrapped. Start a new film to play again."
const MSG_WRAPPED: String = "No swipe changes the board. The film is wrapped."
const MSG_BLACKOUT: String = "Cut to black! Two Montages leave the board. +%d points."
const MSG_MONTAGE: String = "Montage! Two identical beats cut together. +%d points."
const MSG_MERGE: String = "Cut! Two beats became a scene. +%d points."
const MSG_BIG: String = " A Tier %d scene: %s."
const MSG_BUMP: String = "Beats slid %s and bumped. No recipe matched."
const MSG_SAVE_FAILED: String = "Could not save on this device. Play continues."
const MSG_UNDO: String = "Undid the last swipe."
const MSG_HINT: String = "Try swiping %s: %s meets %s and makes a %s."
const MSG_HINT_MONTAGE: String = "Try swiping %s: two %s beats make a Montage."
const MSG_HINT_BLACKOUT: String = "Try swiping %s: two Montages cut to black."
const MSG_HINT_NONE: String = "No cut is ready. Any slide adds a beat, so try a swipe that opens space."
const MSG_NEW_FILM: String = "New film. Swipe to start cutting."
const MSG_COPIED: String = "Copied"
const MSG_TEXT_SIZE: String = "Text size set to %d%%."
const MSG_DIALOG_TITLE: String = "New film?"
const MSG_DIALOG_TEXT: String = "Start a new film? The cuts in this run will be lost."
const MSG_SAVE_RESET: String = "Your saved film could not be read, so a new film has started."
const SHELF_TITLE: String = "Film shelf"
const SHELF_EMPTY: String = "No films wrapped yet. Your posters will wait here."

var data: Dictionary = {}
var game: Dictionary = {}
var text_scale: float = 1.0
var swipe_id: int = NO_SWIPE
var swipe_from: Vector2 = Vector2.INF
var pop_tweens: Dictionary = {}   # cell index -> the Tween running that cell's pop
var scroll_root: ScrollContainer
var page: VBoxContainer
var tray: PanelContainer
var board_grid: GridContainer
var cell_panels: Array = []
var name_rows: Array = []   # per cell: Array of Labels, one per name line
var mark_rows: Array = []   # per cell: Array of Labels, one per mark line
var score_label: Label
var best_label: Label
var moves_label: Label
var status_label: Label
var undo_button: Button
var hint_button: Button
var action_flow: HFlowContainer
var shelf_button: Button
var shelf_panel: PanelContainer
var shelf_list: VBoxContainer
var pad_buttons: Dictionary = {}
var scale_buttons: Dictionary = {}
var scale_group: ButtonGroup
var poster_panel: PanelContainer
var poster_title: Label
var poster_genre: Label
var poster_stars: Label
var star_row: StarRow
var poster_tagline: Label
var copied_label: Label
var howto_panel: PanelContainer
var reduce_motion_toggle: Button
var dialog: ConfirmationDialog


func _ready() -> void:
	var loaded: Dictionary = Progress.load_result(_new_seed())
	data = loaded["data"]
	game = data["game"]
	text_scale = float(data["text_scale"])
	_build_ui()
	_refresh()
	if bool(loaded["reset"]):
		# Save the fresh film at once, so the notice is shown on one launch only.
		# The unreadable file is already kept as FILE_PATH + ".bad".
		status_label.text = MSG_SAVE_RESET
		_save()
	var autoplay: int = QaAutoplay.autoplay_count()
	if autoplay > 0:
		_autoplay.call_deferred(autoplay)


func _new_seed() -> int:
	return int(Time.get_ticks_usec() ^ int(Time.get_unix_time_from_system() * 1000.0)) & 0x7FFFFFFF


# ---------------------------------------------------------------- UI building

func _build_ui() -> void:
	var background := ColorRect.new()
	background.color = PAPER
	background.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(background)
	background.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	scroll_root = ScrollContainer.new()
	add_child(scroll_root)
	scroll_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	SafeArea.attach(scroll_root)
	scroll_root.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	var margin := MarginContainer.new()
	margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin.add_theme_constant_override("margin_left", 8)
	margin.add_theme_constant_override("margin_right", 8)
	margin.add_theme_constant_override("margin_top", 8)
	margin.add_theme_constant_override("margin_bottom", 8)
	scroll_root.add_child(margin)
	page = VBoxContainer.new()
	page.add_theme_constant_override("separation", 5)
	margin.add_child(page)
	_add_header()
	_add_stats()
	_add_poster()
	_add_board()
	status_label = _label("", 16)
	status_label.custom_minimum_size = Vector2(0, 40)
	page.add_child(status_label)
	_add_pad()
	_add_actions()
	_add_hint()
	_add_shelf()
	_add_text_size()
	_add_howto()
	dialog = ConfirmationDialog.new()
	dialog.title = MSG_DIALOG_TITLE
	dialog.dialog_text = MSG_DIALOG_TEXT
	dialog.ok_button_text = "Start new film"
	dialog.cancel_button_text = "Keep this film"
	dialog.confirmed.connect(_new_run)
	add_child(dialog)
	_apply_text_scale()


func _add_header() -> void:
	page.add_child(_label("CUTTING ROOM · FILM IN FOUR ACTS", 16, ACCENT))
	page.add_child(_label("Cut story beats into a hit.", 28))
	page.add_child(_label("Swipe to slide every beat. Only recipe pairs and matching base beats merge.", 16, MUTED))


func _add_stats() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	score_label = _stat_label()
	best_label = _stat_label()
	moves_label = _stat_label()
	row.add_child(score_label)
	row.add_child(best_label)
	row.add_child(moves_label)
	page.add_child(row)


## A stat in the row keeps a 100 px minimum width, so its wrapped height is
## measured at a real width rather than one letter per line.
func _stat_label() -> Label:
	var item := _label("", 18)
	item.custom_minimum_size = Vector2(100, 0)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return item


func _add_poster() -> void:
	poster_panel = PanelContainer.new()
	poster_panel.add_theme_stylebox_override("panel", _panel_style(SURFACE, ACCENT, 16, 14))
	poster_panel.visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 6)
	poster_panel.add_child(column)
	column.add_child(_label("THE WRAP", 16, ACCENT))
	poster_title = _label("", 28)
	column.add_child(poster_title)
	star_row = StarRow.new()
	column.add_child(star_row)
	poster_stars = _label("", 18, ACCENT)
	column.add_child(poster_stars)
	poster_genre = _label("", 18)
	column.add_child(poster_genre)
	poster_tagline = _label("", 16, MUTED)
	column.add_child(poster_tagline)
	copied_label = _label("", 16, ACCENT)
	column.add_child(copied_label)
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.add_child(_button("Share poster", _on_share, true, "Copy poster text to clipboard"))
	row.add_child(_button("New film", _on_restart, false, "Start a new film"))
	column.add_child(row)
	page.add_child(poster_panel)


func _add_board() -> void:
	tray = PanelContainer.new()
	tray.add_theme_stylebox_override("panel", _panel_style(SURFACE, EDGE, 16, 4))
	tray.mouse_filter = Control.MOUSE_FILTER_STOP
	tray.gui_input.connect(_on_board_gui_input)
	page.add_child(tray)
	board_grid = GridContainer.new()
	board_grid.columns = Rules.SIZE + 1
	board_grid.add_theme_constant_override("h_separation", 4)
	board_grid.add_theme_constant_override("v_separation", 4)
	tray.add_child(board_grid)
	board_grid.add_child(_spacer(48, 22))
	for c in range(Rules.SIZE):
		board_grid.add_child(_centered(_label("Beat %d" % (c + 1), 16, MUTED)))
	for r in range(Rules.SIZE):
		var act: Label = _label("Act " + str(ROMAN[r]), 16, MUTED)
		act.custom_minimum_size = Vector2(48, 22)
		act.mouse_filter = Control.MOUSE_FILTER_IGNORE
		board_grid.add_child(act)
		for c in range(Rules.SIZE):
			_add_cell(r * Rules.SIZE + c)


func _add_cell(index: int) -> void:
	var panel := PanelContainer.new()
	panel.custom_minimum_size = Vector2(0, 72)
	panel.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var column := VBoxContainer.new()
	column.alignment = BoxContainer.ALIGNMENT_CENTER
	column.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_child(column)
	var name_rows_here: Array = _line_stack(column, TileLabels.MAX_LINES)
	var mark_rows_here: Array = _line_stack(column, 2)
	board_grid.add_child(panel)
	cell_panels.append(panel)
	name_rows.append(name_rows_here)
	mark_rows.append(mark_rows_here)


## A stack of single-line labels, autowrap off, hidden until a line is painted.
## Each line is its own Label, so the engine never breaks a word.
func _line_stack(parent: VBoxContainer, count: int) -> Array:
	var box := VBoxContainer.new()
	box.add_theme_constant_override("separation", 0)
	box.alignment = BoxContainer.ALIGNMENT_CENTER
	box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	parent.add_child(box)
	var rows: Array = []
	for n in range(count):
		var line: Label = _label("", 16, DARK_INK)
		line.autowrap_mode = TextServer.AUTOWRAP_OFF
		line.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		line.visible = false
		box.add_child(line)
		rows.append(line)
	return rows


func _add_pad() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	page.add_child(row)
	for item in PAD_LAYOUT:
		var direction: String = str(item[1])
		var button := _button(str(item[0]), _on_direction.bind(direction), false, "Swipe " + str(item[0]).to_lower())
		button.custom_minimum_size = Vector2(80, 48)
		pad_buttons[direction] = button
		row.add_child(button)


## Undo, Next cut, Restart, How to play, Film shelf and the Reduce motion
## toggle share one flow that wraps by width: two rows on a phone at 100% text,
## so the page still fits a 375 x 812 or 414 x 896 screen without scrolling.
func _add_actions() -> void:
	action_flow = HFlowContainer.new()
	action_flow.add_theme_constant_override("h_separation", 8)
	action_flow.add_theme_constant_override("v_separation", 5)
	page.add_child(action_flow)
	undo_button = _button("Undo", _on_undo, false, "Undo last swipe")
	action_flow.add_child(undo_button)


func _add_hint() -> void:
	hint_button = _button("Next cut", _on_hint, false, "Suggest a swipe that makes a cut")
	action_flow.add_child(hint_button)
	action_flow.add_child(_button("Restart", _on_restart, false, "Restart film"))
	action_flow.add_child(_button("How to play", _on_toggle_howto, false, "Show or hide how to play"))
	shelf_button = _button("Film shelf", _on_toggle_shelf, false, "Show or hide your wrapped films")
	action_flow.add_child(shelf_button)


## Hidden until opened. Lists the saved posters, newest first.
func _add_shelf() -> void:
	shelf_panel = PanelContainer.new()
	shelf_panel.add_theme_stylebox_override("panel", _panel_style(SURFACE, EDGE, 16, 14))
	shelf_panel.visible = false
	var column := VBoxContainer.new()
	column.add_theme_constant_override("separation", 8)
	shelf_panel.add_child(column)
	column.add_child(_label(SHELF_TITLE, 20))
	shelf_list = VBoxContainer.new()
	shelf_list.add_theme_constant_override("separation", 4)
	column.add_child(shelf_list)
	page.add_child(shelf_panel)


func _fill_shelf() -> void:
	for child in shelf_list.get_children():
		shelf_list.remove_child(child)
		child.free()
	var posters: Array = data["posters"]
	if posters.is_empty():
		shelf_list.add_child(_label(SHELF_EMPTY, 16, MUTED))
		return
	for i in range(posters.size() - 1, -1, -1):
		var poster: Dictionary = posters[i]
		shelf_list.add_child(_label(str(poster["title"]), 18))
		shelf_list.add_child(_label("%s, %s, score %d" % [
			str(poster["genre"]), Poster.star_text(int(poster["stars"])), int(poster["score"]),
		], 16, MUTED))


func _add_text_size() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	row.alignment = BoxContainer.ALIGNMENT_CENTER
	var caption: Label = _label("Text size", 16, MUTED)
	caption.custom_minimum_size = Vector2(88, 0)
	row.add_child(caption)
	scale_group = ButtonGroup.new()
	for choice in Progress.TEXT_SCALES:
		var percent: int = roundi(float(choice) * 100.0)
		var item := _button("%d%%" % percent, Callable(), false, "Text size %d percent" % percent)
		item.toggle_mode = true
		item.button_group = scale_group
		item.add_theme_stylebox_override("pressed", _panel_style(ACCENT, EDGE, 12, 6))
		item.add_theme_stylebox_override("hover_pressed", _panel_style(ACCENT, EDGE, 12, 6))
		item.add_theme_color_override("font_pressed_color", DARK_INK)
		item.add_theme_color_override("font_hover_pressed_color", DARK_INK)
		item.toggled.connect(_on_scale_toggled.bind(float(choice)))
		scale_buttons[float(choice)] = item
		row.add_child(item)
	_sync_text_size_buttons()
	page.add_child(row)
	# A toggle button whose text states the setting, so it never relies on a colour or a dot.
	reduce_motion_toggle = _button("", Callable(), false, "Reduce motion")
	reduce_motion_toggle.toggle_mode = true
	reduce_motion_toggle.add_theme_stylebox_override("pressed", _panel_style(ACCENT, EDGE, 12, 6))
	reduce_motion_toggle.add_theme_stylebox_override("hover_pressed", _panel_style(ACCENT, EDGE, 12, 6))
	reduce_motion_toggle.add_theme_color_override("font_pressed_color", DARK_INK)
	reduce_motion_toggle.add_theme_color_override("font_hover_pressed_color", DARK_INK)
	reduce_motion_toggle.set_pressed_no_signal(bool(data["reduce_motion"]))
	_sync_reduce_motion_text()
	reduce_motion_toggle.toggled.connect(_on_reduce_toggled)
	action_flow.add_child(reduce_motion_toggle)
	# The usage switch wraps a long label, so it takes its own line under the settings.
	var share: BaseButton = Telemetry.switch_after(reduce_motion_toggle)
	if share != null:
		share.reparent(page)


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
	column.add_child(_label("No timer, no account, no ads. Progress stays on this device. Sends anonymous usage statistics (you can switch this off).", 16, MUTED))
	page.add_child(howto_panel)


# ---------------------------------------------------------------- small builders

func _label(text_value: String, px: int, color: Color = INK) -> Label:
	var item := Label.new()
	item.text = text_value
	item.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_sized(item, px)
	item.add_theme_color_override("font_color", color)
	return item


## Records the design size on the node and applies the current text scale.
func _sized(item: Control, px: int) -> void:
	item.set_meta("base_px", px)
	item.add_theme_font_size_override("font_size", _scaled(px))


func _scaled(px: int) -> int:
	return roundi(float(px) * text_scale)


## Re-applies the text scale to every sized control in the scene.
func _apply_text_scale() -> void:
	_resize_fonts(self)
	_dialog_fonts()


func _resize_fonts(node: Node) -> void:
	for child in node.get_children():
		if child.has_meta("base_px"):
			(child as Control).add_theme_font_size_override("font_size", _scaled(int(child.get_meta("base_px"))))
		_resize_fonts(child)


func _dialog_fonts() -> void:
	if dialog != null:
		dialog.add_theme_font_size_override("font_size", _scaled(16))
		dialog.add_theme_font_size_override("title_font_size", _scaled(20))


func _centered(child: Control, min_width: float = 0.0) -> Control:
	child.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	child.custom_minimum_size = Vector2(min_width, 22)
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


## A 48 px button (the minimum touch target). An empty callback is allowed for toggle buttons that connect
## their own signal. spoken is the screen-reader name (defaults to the title).
func _button(title: String, cb: Callable, primary: bool = false, spoken: String = "") -> Button:
	var item := Button.new()
	item.text = title
	item.accessibility_name = spoken if spoken != "" else title
	item.custom_minimum_size = Vector2(0, 48)
	item.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	_sized(item, 17)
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
	if cb.is_valid():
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
	_fit_cells()
	undo_button.disabled = (game["history"] as Array).is_empty()
	poster_panel.visible = bool(game["over"])
	copied_label.text = ""
	if poster_panel.visible:
		_show_poster()
	if shelf_panel.visible:
		_fill_shelf()


func _paint_cell(index: int, id: String) -> void:
	var panel: PanelContainer = cell_panels[index]
	var where: String = "Act %s, Beat %d" % [ROMAN[index / Rules.SIZE], index % Rules.SIZE + 1]
	if id == "":
		panel.add_theme_stylebox_override("panel", _panel_style(SURFACE_LOW, SURFACE_RAISED, 10, 2))
		_show_lines(name_rows[index], TileLabels.lines_for("", _large_text()), MUTED)
		_show_lines(mark_rows[index], [], MUTED)
		panel.accessibility_name = where + ": empty"
		return
	var tier: int = Rules.tier_of(id)
	var is_montage: bool = id == Rules.MONTAGE
	var fill: Color = MONTAGE_FILL if is_montage else TIER_FILL[tier]
	var glyph: String = MONTAGE_GLYPH if is_montage else GLYPHS[tier]
	panel.add_theme_stylebox_override("panel", _panel_style(fill, TIER_EDGE, 10, 2))
	_show_lines(name_rows[index], TileLabels.lines_for(id, _large_text()), DARK_INK)
	_show_lines(mark_rows[index], TileLabels.mark_lines(glyph, tier, _large_text()), DARK_INK)
	var special: String = ", montage, cuts with another montage" if is_montage else ""
	panel.accessibility_name = "%s: %s, tier %d%s" % [where, Rules.NAMES[id], tier, special]


## Every cell is as tall as the largest stack of lines at this text size. Equal
## rows never depend on which names are showing, so no row can grow a stale
## height and spill text into its neighbour.
func _fit_cells() -> void:
	var large: bool = _large_text()
	var rows: int = TileLabels.max_name_lines(large) + (2 if large else 1)
	var line: Label = name_rows[0][0]
	var size: int = line.get_theme_font_size("font_size")
	var needed: float = float(line.get_theme_font("font").get_height(size)) * float(rows) + 6.0
	for panel in cell_panels:
		(panel as PanelContainer).custom_minimum_size.y = maxf(72.0, needed)


## Shows one text line per label in rows and hides the rest.
func _show_lines(rows: Array, lines: Array, color: Color) -> void:
	for n in range(rows.size()):
		var row: Label = rows[n]
		row.add_theme_color_override("font_color", color)
		row.visible = n < lines.size()
		row.text = str(lines[n]) if n < lines.size() else ""


## Large text (125% and 150%) uses the taller line breaks in TileLabels.
func _large_text() -> bool:
	return text_scale > 1.0


func _show_poster() -> void:
	var poster: Dictionary = Poster.make(game)
	var stars: int = int(poster["stars"])
	poster_title.text = str(poster["title"])
	poster_genre.text = str(poster["genre"])
	star_row.stars = stars
	star_row.accessibility_name = "Rating: %d of 5 stars" % stars
	poster_stars.text = Poster.star_text(stars)
	poster_tagline.text = str(poster["tagline"])


## Fades every changed cell in and pops each cell where a recipe or Montage was
## made. Reduce motion draws nothing and clears any pop still running.
func _flash_changes(before: Array, made: Array) -> void:
	if bool(data["reduce_motion"]):
		_stop_pops()
		return
	var board: Array = game["board"]
	for i in range(Rules.CELLS):
		if str(before[i]) != str(board[i]) and str(board[i]) != "":
			var panel: PanelContainer = cell_panels[i]
			panel.modulate = Color(1, 1, 1, 0.35)
			var tween: Tween = panel.create_tween()
			tween.set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
			tween.tween_property(panel, "modulate", Color.WHITE, 0.18)
	for index in made:
		_pop_cell(int(index))


## A press-and-settle on one cell: grows to the tier's peak, then springs back
## to exactly Vector2.ONE. Runs on its own tween and never blocks input.
func _pop_cell(index: int) -> void:
	var panel: PanelContainer = cell_panels[index]
	var previous: Tween = pop_tweens.get(index, null)
	if previous != null and previous.is_valid():
		previous.kill()
	panel.scale = Vector2.ONE
	panel.pivot_offset = panel.size / 2.0
	var peak: float = Feel.pop_scale(Rules.tier_of(str(game["board"][index])))
	var tween: Tween = panel.create_tween()
	tween.tween_property(panel, "scale", Vector2(peak, peak), 0.09).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	tween.tween_property(panel, "scale", Vector2.ONE, 0.13).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
	pop_tweens[index] = tween


## Kills every running pop and puts each cell back at exactly Vector2.ONE.
func _stop_pops() -> void:
	for index in pop_tweens.keys():
		var tween: Tween = pop_tweens[index]
		if tween != null and tween.is_valid():
			tween.kill()
	pop_tweens.clear()
	for panel in cell_panels:
		(panel as Control).scale = Vector2.ONE


## The named sentence for the best tile made this swipe, or "" below Tier 4.
func _big_moment_text(made: Array, board: Array) -> String:
	var best: String = ""
	for index in made:
		var id: String = str(board[int(index)])
		if best == "" or Rules.tier_of(id) > Rules.tier_of(best):
			best = id
	if best == "" or not Feel.big_moment(Rules.tier_of(best)):
		return ""
	return MSG_BIG % [Rules.tier_of(best), Rules.NAMES[best]]


func _save() -> void:
	data["game"] = game
	if not Progress.save(data):
		status_label.text = MSG_SAVE_FAILED


func _sync_text_size_buttons() -> void:
	for choice in scale_buttons.keys():
		(scale_buttons[choice] as Button).set_pressed_no_signal(is_equal_approx(float(choice), text_scale))


# ---------------------------------------------------------------- actions

## Returns true when the swipe changed the board.
func _on_direction(direction: String) -> bool:
	if bool(game["over"]):
		status_label.text = MSG_WRAPPED_REFUSE
		return false
	var before: Array = (game["board"] as Array).duplicate()
	var slid: Dictionary = Rules.slide_board(before, direction)
	var merges: int = int(slid["merges"])
	var next: Dictionary = Rules.apply_move(game, direction)
	if not bool(next["changed"]):
		status_label.text = MSG_NOTHING % direction
		return false
	var gained: int = int(next["score"]) - int(game["score"])
	game = next
	data = Progress.with_best(data, int(game["score"]))
	if bool(game["over"]):
		data = Progress.record_poster(data, Poster.make(game))
		status_label.text = MSG_WRAPPED
	elif int(slid["blackouts"]) > 0:
		status_label.text = MSG_BLACKOUT % gained
	elif int(slid["montages"]) > 0:
		status_label.text = MSG_MONTAGE % gained
	elif merges > 0:
		status_label.text = MSG_MERGE % gained
	else:
		status_label.text = MSG_BUMP % direction
	if not bool(game["over"]):
		status_label.text += _big_moment_text(slid["made"], game["board"])
	_save()
	_refresh()
	_flash_changes(before, slid["made"])
	return true


func _on_undo() -> void:
	if (game["history"] as Array).is_empty():
		return
	game = Rules.undo(game)
	_save()
	_refresh()
	status_label.text = MSG_UNDO


func _on_restart() -> void:
	dialog.popup_centered()


## Names the best swipe for the current board. Read-only: it never changes the
## game, the score, the moves, the history or the save.
func _on_hint() -> void:
	if bool(game["over"]):
		status_label.text = MSG_WRAPPED_REFUSE
		return
	var hint: Dictionary = Rules.hint(game["board"])
	if hint.is_empty():
		status_label.text = MSG_HINT_NONE
		return
	var direction: String = str(hint["direction"])
	var result: String = str(hint["result"])
	if result == "":
		status_label.text = MSG_HINT_BLACKOUT % direction
	elif result == Rules.MONTAGE:
		status_label.text = MSG_HINT_MONTAGE % [direction, Rules.NAMES[str(hint["a"])]]
	else:
		status_label.text = MSG_HINT % [direction, Rules.NAMES[str(hint["a"])], Rules.NAMES[str(hint["b"])], Rules.NAMES[result]]


func _new_run() -> void:
	_start_run(_new_seed())


## A fresh run from a seed. Best score and settings are kept, as in any new run.
func _start_run(seed_value: int) -> void:
	game = Rules.new_game(seed_value)
	_save()
	_refresh()
	status_label.text = MSG_NEW_FILM


func _on_share() -> void:
	DisplayServer.clipboard_set(Poster.share_text(Poster.make(game)))
	copied_label.text = MSG_COPIED


func _on_toggle_howto() -> void:
	howto_panel.visible = not howto_panel.visible


func _on_toggle_shelf() -> void:
	shelf_panel.visible = not shelf_panel.visible
	if shelf_panel.visible:
		_fill_shelf()


func _on_reduce_toggled(on: bool) -> void:
	data["reduce_motion"] = on
	_sync_reduce_motion_text()
	_save()


func _sync_reduce_motion_text() -> void:
	reduce_motion_toggle.text = "Reduce motion: on" if bool(data["reduce_motion"]) else "Reduce motion: off"


func _on_scale_toggled(on: bool, choice: float) -> void:
	if on:
		_set_text_scale(choice)


## The one path for the Text size control and the QA hook.
func _set_text_scale(value: float) -> void:
	text_scale = Progress.valid_text_scale(value)
	data["text_scale"] = text_scale
	_apply_text_scale()
	_sync_text_size_buttons()
	_refresh()
	_save()
	status_label.text = MSG_TEXT_SIZE % roundi(text_scale * 100.0)


# ---------------------------------------------------------------- touch and keys

## Board swipes are read by the board tray itself. A gesture that starts on the
## board is marked handled there, so the page ScrollContainer never receives it
## and never scrolls from a board swipe. Gestures outside the board are untouched.
func _on_board_gui_input(event: InputEvent) -> void:
	if dialog.visible:
		return
	if _on_board_input(event):
		get_viewport().set_input_as_handled()


## Reads one touch or mouse event in board-local pixels. Returns true when the
## event belongs to a board swipe. A finger or the left mouse button starts a
## swipe inside the board; its drags and its release belong to that swipe until
## it ends. Emulated mouse events that follow a touch are idempotent, so a single
## finger never makes two moves.
func _on_board_input(event: InputEvent) -> bool:
	var id: int = NO_SWIPE
	var pressed: bool = false
	var release: bool = false
	var position: Vector2 = Vector2.INF
	if event is InputEventScreenTouch:
		var touch := event as InputEventScreenTouch
		id = touch.index
		pressed = touch.pressed
		release = not touch.pressed
		position = touch.position
	elif event is InputEventScreenDrag:
		var move := event as InputEventScreenDrag
		id = move.index
		position = move.position
	elif event is InputEventMouseButton:
		var press := event as InputEventMouseButton
		if press.button_index != MOUSE_BUTTON_LEFT:
			return false
		id = MOUSE_SWIPE
		pressed = press.pressed
		release = not press.pressed
		position = press.position
	elif event is InputEventMouseMotion:
		var motion := event as InputEventMouseMotion
		if swipe_id != MOUSE_SWIPE or (motion.button_mask & MOUSE_BUTTON_MASK_LEFT) == 0:
			return false
		id = MOUSE_SWIPE
		position = motion.position
	else:
		return false
	if swipe_id == NO_SWIPE:
		if pressed and Rect2(Vector2.ZERO, tray.size).has_point(position):
			swipe_id = id
			swipe_from = position
			return true
		return false
	if id != swipe_id:
		return false
	if release:
		var direction: String = _swipe_direction(position - swipe_from)
		swipe_id = NO_SWIPE
		swipe_from = Vector2.INF
		if direction != "":
			_on_direction(direction)
	return true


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


# ---------------------------------------------------------------- QA hooks

## Fresh deterministic run. Used by tools/qa_capture.gd and the QA autoplay.
func qa_reset(seed_value: int) -> void:
	_start_run(seed_value)


## Same path as the Text size control (100, 125 or 150 percent).
func qa_set_text_scale(scale: float) -> void:
	_set_text_scale(scale)


## Makes n changing moves through the normal move path. Stops early at game over.
func qa_play_moves(n: int) -> void:
	var cursor: int = 0
	var made: int = 0
	while made < n and not bool(game["over"]):
		var pick: Array = QaAutoplay.next_changing(game, cursor)
		if pick.is_empty():
			break
		cursor = int(pick[1])
		if not _on_direction(str(pick[0])):
			break
		made += 1


## Debug builds only, QA_AUTOPLAY=N: plays N changing moves by real touch swipes.
func _autoplay(total: int) -> void:
	await QaAutoplay.run(self, total)
