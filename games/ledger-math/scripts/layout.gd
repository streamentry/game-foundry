extends RefCounted
## Page layout for Ledger: the paper, ruling, header, tray, coach card and keys. Reads
## and writes state through `g` (main.gd); owns only the nodes it builds.
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Chrome = preload("res://scripts/chrome.gd")
const GridView = preload("res://scripts/grid.gd")
const SheetsView = preload("res://scripts/sheets.gd")

const SIDE_MARGIN := 18
const SHEET_PAD := 8
const CELL_MAX := 92.0
const TILE_PX := 60.0

var g: Control


func _init(owner: Control) -> void:
	g = owner


func build() -> void:
	var paper := ColorRect.new()
	paper.color = P.PAPER
	paper.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	paper.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(paper)
	var ruled := Control.new()
	ruled.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	ruled.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ruled.draw.connect(draw_ruling.bind(ruled))
	ruled.resized.connect(ruled.queue_redraw)
	g.add_child(ruled)
	Look.texture_layer(g, Look.grain(P.NAVY, 0.035, 128, 11))
	g.scroll = ScrollContainer.new()
	g.scroll.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	g.add_child(g.scroll)
	var margin_box := MarginContainer.new()
	margin_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	margin_box.add_theme_constant_override("margin_left", SIDE_MARGIN)
	margin_box.add_theme_constant_override("margin_right", SIDE_MARGIN)
	margin_box.add_theme_constant_override("margin_top", 12)
	margin_box.add_theme_constant_override("margin_bottom", 16)
	g.scroll.add_child(margin_box)
	g.page = VBoxContainer.new()
	g.page.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.page.add_theme_constant_override("separation", 12)
	margin_box.add_child(g.page)
	build_header()
	g.grid = GridView.new()
	g.grid.setup(g, g.f_serif_bold, g.f_serif, g.f_serif)
	g.grid.size_flags_horizontal = Control.SIZE_SHRINK_CENTER
	g.page.add_child(g.grid)
	build_tray()
	build_coach()
	build_actions()
	g.status = Look.label(g.page, "", g.f_ui_bold, 17, P.NAVY)
	g.fx_layer = Control.new()
	g.fx_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.fx_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(g.fx_layer)
	g.sheet_layer = Control.new()
	g.sheet_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	g.sheet_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	g.add_child(g.sheet_layer)
	g.sheets = SheetsView.new(g)
	g.sheets.sheet_layer = g.sheet_layer


func draw_ruling(ruled: Control) -> void:
	var y := 40.0
	while y < ruled.size.y:
		ruled.draw_line(Vector2(0, y), Vector2(ruled.size.x, y), P.RULE_FAINT, 1.0)
		y += 28.0


func build_header() -> void:
	var head := HBoxContainer.new()
	head.add_theme_constant_override("separation", 8)
	g.page.add_child(head)
	var titles := VBoxContainer.new()
	titles.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	head.add_child(titles)
	var title := Look.label(titles, "Ledger", g.f_serif_bold, 30, P.NAVY)
	title.accessibility_name = "Ledger, Math Crossword"
	g.date_label = Look.label(titles, "", g.f_ui_bold, 16, P.GREY_INK)
	g.help_btn = btn(head, "?", g._open_help, "chip", false, 22)
	g.help_btn.name = "HelpButton"
	g.help_btn.accessibility_name = "Help"
	g.help_btn.custom_minimum_size = Vector2(52, 52)
	g.help_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	var menu_btn := btn(head, "Menu", g._open_menu, "plain", false, 18)
	menu_btn.custom_minimum_size = Vector2(96, 52)
	menu_btn.size_flags_horizontal = Control.SIZE_SHRINK_END
	g.chip = Button.new()
	g.chip.alignment = HORIZONTAL_ALIGNMENT_LEFT
	g.chip.size_flags_horizontal = Control.SIZE_SHRINK_BEGIN
	g.chip.custom_minimum_size = Vector2(0, 48)
	g.chip.accessibility_name = "Choose a page"
	g.chip.pressed.connect(pressed.bind(g.chip, g._open_pages))
	Chrome.dress(g.chip, "chip", 17, g.f_ui_bold)
	g.page.add_child(g.chip)


func build_tray() -> void:
	if g.tray_box != null and g.tray_box.get_parent() != null:
		g.tray_box.get_parent().remove_child(g.tray_box)
		g.tray_box.queue_free()
	g.tiles = []
	g.strikes = []
	g.tray_box = HFlowContainer.new()
	g.tray_box.alignment = FlowContainer.ALIGNMENT_CENTER
	g.tray_box.add_theme_constant_override("h_separation", 8)
	g.tray_box.add_theme_constant_override("v_separation", 8)
	g.tray_box.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	g.page.add_child(g.tray_box)
	if g.puzzle.is_empty():
		return
	g.page.move_child(g.tray_box, g.grid.get_index() + 1)
	for t in g.puzzle["tray"].size():
		var b := Button.new()
		b.text = str(int(g.puzzle["tray"][t]))
		b.custom_minimum_size = Vector2(TILE_PX, TILE_PX)
		b.alignment = HORIZONTAL_ALIGNMENT_CENTER
		b.pressed.connect(pressed.bind(b, g.tap_tile.bind(t)))
		var strike := Control.new()
		strike.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		strike.mouse_filter = Control.MOUSE_FILTER_IGNORE
		strike.visible = false
		strike.draw.connect(draw_strike.bind(strike))
		b.add_child(strike)
		g.tray_box.add_child(b)
		g.tiles.append(b)
		g.strikes.append(strike)
	render_tray()


func draw_strike(strike: Control) -> void:
	var y := strike.size.y * 0.5
	strike.draw_line(Vector2(10, y), Vector2(strike.size.x - 10, y), P.STRIKE, 3.0)


func build_coach() -> void:
	g.coach_panel = PanelContainer.new()
	g.coach_panel.add_theme_stylebox_override("panel", Look.box(P.SHEET, 12, P.LEDGER, 2, P.SHADOW, 8, Vector2(0, 3), Vector4(14, 10, 14, 10)))
	g.page.add_child(g.coach_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 6)
	g.coach_panel.add_child(v)
	g.coach_count = Look.label(v, "", g.f_ui_bold, 16, P.GREY_INK)
	g.coach_label = Look.label(v, "", g.f_ui_bold, 18, P.NAVY)
	var got := btn(v, "Got it", g._got_it, "plain", false, 17)
	got.size_flags_horizontal = Control.SIZE_SHRINK_END


func build_actions() -> void:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 8)
	g.page.add_child(row)
	g.undo_btn = btn(row, "Undo", g.undo, "plain", false, 18)
	g.check_btn = btn(row, "Check", g.check_page, "primary", true, 18)
	g.hint_btn = btn(row, "Hint", g.hint_page, "plain", false, 18)


## A rounded key. kind: primary (LEDGER fill), plain (SHEET), chip (pill label).
func btn(parent: Node, text: String, cb: Callable, kind: String = "plain", marked: bool = false, pt: int = 18) -> Button:
	var b := Button.new()
	b.text = text
	b.custom_minimum_size = Vector2(48, 52)
	b.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	Chrome.dress(b, "primary" if marked or kind == "primary" else kind, pt, g.f_ui_bold)
	b.pressed.connect(pressed.bind(b, cb))
	parent.add_child(b)
	return b


func pressed(b: Button, cb: Callable) -> void:
	g.motion.press(b)
	cb.call()


## Re-sizes the sheet to the phone width (canvas points).
func fit() -> void:
	if g.grid == null or g.puzzle.is_empty():
		return
	var vw := g.get_viewport_rect().size.x
	var avail := minf(vw, 480.0) - SIDE_MARGIN * 2 - SHEET_PAD * 2
	var n: int = g.puzzle["n"]
	g.grid.set_cell(minf(floorf(avail / float(n)), CELL_MAX))


func render_tray() -> void:
	for t in g.tiles.size():
		var used: bool = g.assign.has(t)
		var b: Button = g.tiles[t]
		var value := str(int(g.puzzle["tray"][t]))
		b.accessibility_name = "Tile %s, %s" % [value, "written in" if used else "in the tray"]
		g.strikes[t].visible = used
		Chrome.dress_tile(b, used, g.f_serif_bold, clampi(int(TILE_PX * 0.46), 26, 30))
