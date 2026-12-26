extends RefCounted
## Builds the play screen once per language or look: ground, header, board edge to edge, the
## tray with its bowls, the action row and the "Play Nell" row. Nothing here changes the game.
## main.gd keeps the state; fit.gd sizes the page.

const Board = preload("res://scripts/board.gd")
const Tray = preload("res://scripts/tray.gd")
const Look = preload("res://scripts/kit/skin.gd")
const SafeArea = preload("res://scripts/kit/safe_area.gd")
const Motion = preload("res://scripts/kit/motion.gd")
const I18n = preload("res://scripts/i18n.gd")

const INSET := 14  # the side room of the header, tray and action row; the board takes the full width


## Builds the whole screen into `host` (main.gd), and stores each part on it.
static func build(host) -> void:
	var pal: Dictionary = host.pal
	var bg := ColorRect.new()
	bg.color = pal["ground"]
	bg.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	bg.mouse_filter = Control.MOUSE_FILTER_IGNORE
	host.add_child(bg)
	host.scroll = ScrollContainer.new()
	host.scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	host.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	host.add_child(host.scroll)
	host.margin = MarginContainer.new()
	host.margin.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	for side in ["left", "right", "top", "bottom"]:
		host.margin.add_theme_constant_override("margin_" + side, 0)
	host.scroll.add_child(host.margin)
	host.page = VBoxContainer.new()
	host.page.add_theme_constant_override("separation", 8)
	host.page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	host.margin.add_child(host.page)
	# A size change of the window or of the page re-fits the board to what is left.
	host.scroll.resized.connect(host._fit_page)
	host.page.add_child(_header(host))
	host.board = Board.new()
	host.board.setup(host)
	host.board.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	host.board.tapped.connect(host.tap_point)
	host.board.dragged.connect(host.drag_point)
	host.page.add_child(host.board)
	host.tray = Tray.new()
	host.tray.setup(host, host.f_num, host.f_ui, host.f_ui_bold, pal)
	host.page.add_child(_inset(host.tray))
	host.page.add_child(_actions(host))
	host.fx_layer = _layer(host, 90)
	host.sheet_layer = _layer(host, 100)


static func _inset(c: Control) -> MarginContainer:
	var m := MarginContainer.new()
	m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	m.add_theme_constant_override("margin_left", INSET)
	m.add_theme_constant_override("margin_right", INSET)
	m.add_child(c)
	return m


static func _header(host) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	titles.alignment = BoxContainer.ALIGNMENT_CENTER
	titles.add_theme_constant_override("separation", -4)
	row.add_child(titles)
	host.title_label = Look.label(titles, "Persimmon Go", host.f_title, 28, host.pal["ink"], HORIZONTAL_ALIGNMENT_LEFT, false)
	host.title_label.clip_text = true
	host.help_btn = button(host, "?", I18n.t("Help"), 52)
	host.help_btn.add_theme_font_override("font", host.f_title)
	host.help_btn.add_theme_font_size_override("font_size", 24)
	host.help_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	on(host, host.help_btn, func() -> void: host.sheets.open_help())
	row.add_child(host.help_btn)
	host.menu_btn = button(host, I18n.t("Menu"), I18n.t("Menu"), 76)
	host.menu_btn.size_flags_vertical = Control.SIZE_SHRINK_CENTER
	on(host, host.menu_btn, func() -> void: host.sheets.open_menu())
	row.add_child(host.menu_btn)
	return _inset(row)


static func _actions(host) -> Control:
	var page := VBoxContainer.new()
	page.add_theme_constant_override("separation", 8)
	var row := HFlowContainer.new()  # a long word in Larger text wraps to a second row
	row.add_theme_constant_override("h_separation", 8)
	row.add_theme_constant_override("v_separation", 8)
	host.undo_btn = button(host, I18n.t("Undo"), I18n.t("Undo"), 60)
	host.mid_btn = button(host, I18n.t("Hint"), I18n.t("Hint"), 60)
	host.last_btn = button(host, I18n.t("Pass"), I18n.t("Pass"), 60)
	on(host, host.undo_btn, func() -> void: host.on_undo())
	on(host, host.mid_btn, func() -> void: host.on_mid())
	on(host, host.last_btn, func() -> void: host.on_last())
	for b in [host.undo_btn, host.mid_btn, host.last_btn]:
		b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		row.add_child(b)
	page.add_child(row)
	host.nell_btn = button(host, I18n.t("Play Nell"), I18n.t("Play Nell"), 60)
	set_primary(host, host.nell_btn, true)
	host.nell_btn.visible = false
	host.nell_btn.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	on(host, host.nell_btn, func() -> void: host.play_nell())
	page.add_child(host.nell_btn)
	return _inset(page)


static func _layer(host, z: int) -> Control:
	var c := Control.new()
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	c.z_index = z
	host.add_child(c)
	return c


## A key-like button in the house style. Its colours follow the palette of the host.
static func button(host, text: String, spoken: String, w: float) -> Button:
	var b := Button.new()
	b.text = text
	b.accessibility_name = spoken
	b.custom_minimum_size = Vector2(w, 52)
	dress(host, b, false)
	return b


## The one action of the moment (Count, Next, Play Nell) is a filled leaf button; the others stay quiet.
static func set_primary(host, b: Button, on: bool) -> void:
	dress(host, b, on)


static func dress(host, b: Button, primary: bool) -> void:
	var pal: Dictionary = host.pal
	var pad := Vector4(12, 6, 12, 6)
	var none := Color(0, 0, 0, 0)
	if primary:
		Look.dress(b, {"normal": Look.box(pal["leaf"], 26, pal["leaf"], 2, none, 0, Vector2.ZERO, pad),
			"hover": Look.box(pal["leaf"].lightened(0.08), 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"pressed": Look.box(pal["leaf"].darkened(0.12), 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"disabled": Look.box(pal["panel"], 26, pal["guide"], 2, none, 0, Vector2.ZERO, pad),
			"focus": Look.focus_ring(pal["ink"], 26), "ink": pal["on_leaf"], "ink_disabled": Color(pal["soft"], 0.75)}, host.f_ui_bold, 18)
	else:
		Look.dress(b, {"normal": Look.box(pal["panel"], 26, pal["soft"], 2, none, 0, Vector2.ZERO, pad),
			"hover": Look.box(pal["ground"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"pressed": Look.box(pal["leaf"], 26, pal["ink"], 2, none, 0, Vector2.ZERO, pad),
			"disabled": Look.box(pal["ground"], 26, pal["guide"], 2, none, 0, Vector2.ZERO, pad),
			"focus": Look.focus_ring(pal["ink"], 26), "ink": pal["ink"], "ink_disabled": Color(pal["soft"], 0.75)}, host.f_ui_bold, 18)
	b.add_theme_color_override("font_pressed_color", pal["on_leaf"])
	b.add_theme_color_override("font_hover_pressed_color", pal["on_leaf"])


static func on(host, b: Button, action: Callable) -> void:
	b.pressed.connect(func() -> void:
		host.motion.press(b)
		action.call())
