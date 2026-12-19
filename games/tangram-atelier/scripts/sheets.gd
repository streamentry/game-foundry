## Overlay sheets: Menu, Chapters, the "?" How to play sheet, the language picker and the QA-only Gallery.
## Menu, Chapters and Gallery are built once; the help and language sheets are rebuilt each time they open.
extends RefCounted

const Rules = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")
const M = preload("res://scripts/milestones.gd")
const I18n = preload("res://scripts/i18n.gd")

var g: Control
var roots: Dictionary = {}
var chapter_list: VBoxContainer
var chapter_buttons: Dictionary = {}
var chapter_heads: Dictionary = {}
var chapter_thumbs: Dictionary = {}
var today_btn: Button
var gallery_grid: GridContainer
var help_return: Control = null
var seal_marks: Dictionary = {}
var seal_row: HBoxContainer
var seal_label: Label

## English source lines, shown through I18n.t() where they are drawn.
const STEP_TEXTS := [
	"Drag a piece onto the shape.",
	"Tap a piece to turn it. Turn back and Flip appear when you need them.",
	"Fill the shape with all seven pieces. Any arrangement that fits counts.",
]
## Key rows: the swatch kind and the label. Every mark the board can show is listed.
const KEY_ROWS := [
	["held", "Gold outline: the piece you are holding"],
	["hint", "Dashed outline: a hint, one empty place"],
	["ring", "Dashed gold ring: the piece that fits that place"],
	["guide", "Guide lines: where each piece goes (Menu › Guide lines)"],
	["ink", "Solid ink: a finished figure"],
]


## A small drawn mark from the board, on the tile it is seen on. Shape carries each meaning, not colour alone.
class Swatch extends Control:
	var kind := ""

	func _draw() -> void:
		var paper := kind == "guide" or kind == "ink"
		draw_rect(Rect2(Vector2.ZERO, size), P.CREAM if paper else P.INDIGO)
		var pts := _piece(size.x * 0.17)
		var c := size * 0.5
		match kind:
			"held":
				draw_colored_polygon(pts, P.WASHI[0])
				_closed(pts, P.GOLD, 3.0)
			"hint":
				_dashed(pts, P.GOLD, 3.0)
			"ring":
				draw_colored_polygon(pts, P.WASHI[2])
				_dashed(_grown(pts, c, 5.0), P.GOLD, 3.0)
			"guide":
				draw_colored_polygon(pts, Color(P.NIGHT, 0.13))
				_closed(pts, P.NIGHT, 1.5)
			_:
				draw_colored_polygon(pts, P.SILHOUETTE)

	func _piece(k: float) -> PackedVector2Array:
		var base: Array = Rules.PIECES["LT"]
		var mid := Vector2(2.0, 2.0 / 3.0)
		var out := PackedVector2Array()
		for v in base:
			out.append(size * 0.5 + (v - mid) * k)
		return out

	func _closed(pts: PackedVector2Array, col: Color, w: float) -> void:
		var o := pts.duplicate()
		o.append(pts[0])
		draw_polyline(o, col, w, true)

	func _dashed(pts: PackedVector2Array, col: Color, w: float) -> void:
		for k in range(pts.size()):
			draw_dashed_line(pts[k], pts[(k + 1) % pts.size()], col, w, 6.0)

	func _grown(pts: PackedVector2Array, c: Vector2, px: float) -> PackedVector2Array:
		var out := PackedVector2Array()
		for p in pts:
			out.append(p + (p - c).normalized() * px)
		return out


## A round paper seal with its step number. Shape and text carry the meaning, not colour alone.
class SealMark extends Control:
	var step := 1
	var font: Font

	func _draw() -> void:
		if font == null:
			return
		var c := size * 0.5
		var r := minf(size.x, size.y) * 0.5 - 2.0
		var pts := PackedVector2Array()
		for k in range(48):
			var a := TAU * float(k) / 48.0
			pts.append(c + Vector2(cos(a), sin(a)) * r * (1.0 + 0.03 * cos(a * 12.0)))
		draw_colored_polygon(pts, P.GOLD)
		pts.append(pts[0])
		draw_polyline(pts, P.GOLD_EDGE, 2.0, true)
		draw_arc(c, r * 0.72, 0.0, TAU, 40, P.GOLD_EDGE, 1.0, true)
		var fs := 18
		var base := c.y + (font.get_ascent(fs) - font.get_descent(fs)) * 0.5
		draw_string(font, Vector2(0.0, base), str(step), HORIZONTAL_ALIGNMENT_CENTER, size.x, fs, P.INDIGO)


## The illustration for one "How to play" step, on a 96 x 72 indigo tile.
class StepArt extends Control:
	var step := 1

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), P.INDIGO)
		if step == 1:
			_piece("LT", 0, Vector2(24, 36), 7.0, P.WASHI[0])
			_arrow(Vector2(46, 36), Vector2(62, 36))
			draw_rect(Rect2(66, 20, 26, 32), P.CREAM)
			_piece("LT", 0, Vector2(79, 36), 4.5, P.SILHOUETTE)
		elif step == 2:
			_piece("SQ", 1, Vector2(22, 36), 6.5, P.WASHI[2])
			draw_arc(Vector2(50, 36), 14.0, -PI * 0.5, PI * 0.5, 14, P.CREAM, 3.0, true)
			var tip := Vector2(50, 50)
			draw_colored_polygon(PackedVector2Array([tip, tip + Vector2(7, -5), tip + Vector2(7, 5)]), P.CREAM)
			draw_rect(Rect2(68, 22, 22, 28), P.CREAM)
			_piece("SQ", 0, Vector2(79, 36), 5.0, P.SILHOUETTE)
		else:
			draw_rect(Rect2(8, 12, 80, 48), P.CREAM)
			_piece("PG", 0, Vector2(48, 36), 9.0, P.SILHOUETTE)
			_piece("ST", 0, Vector2(44, 36), 6.0, P.WASHI[3])

	func _piece(t: String, rot: int, centre: Vector2, k: float, col: Color) -> void:
		var pl := Rules.vertices({"type": t, "rot": rot, "flip": false, "x": 0.0, "y": 0.0})
		var pts := PackedVector2Array()
		for v in pl:
			pts.append(centre + v * k)
		draw_colored_polygon(pts, col)

	func _arrow(a: Vector2, b: Vector2) -> void:
		draw_line(a, b, P.CREAM, 3.0, true)
		draw_colored_polygon(PackedVector2Array([b, b + Vector2(-8, -5), b + Vector2(-8, 5)]), P.CREAM)


## A silhouette preview of one figure: its pieces filled in ink on a cream card.
class Thumb extends Control:
	var fig: Dictionary = {}
	## Inked once the figure is made; faint before. Whoever changes this calls queue_redraw().
	var made := true

	func _draw() -> void:
		draw_rect(Rect2(Vector2.ZERO, size), P.CREAM)
		if fig.is_empty():
			return
		var lo := Vector2(INF, INF)
		var hi := Vector2(-INF, -INF)
		var all: Array = []
		for sp in fig["pieces"]:
			var pts := Rules.vertices(sp)
			all.append(pts)
			for v in pts:
				lo = lo.min(v)
				hi = hi.max(v)
		var span := hi - lo
		var k := minf((size.x - 16.0) / maxf(span.x, 0.01), (size.y - 16.0) / maxf(span.y, 0.01))
		var off := (size - span * k) * 0.5 - lo * k
		for pts in all:
			var out := PackedVector2Array()
			for v in pts:
				out.append(v * k + off)
			draw_colored_polygon(out, P.NIGHT if made else Color(P.NIGHT, 0.3))


func _init(main: Control) -> void:
	g = main


func build() -> void:
	roots["menu"] = _sheet_root(true)
	_fill_menu(_body("menu"))
	roots["chapters"] = _sheet_root()
	_fill_chapters(_body("chapters"))
	roots["gallery"] = _sheet_root()
	_fill_gallery(_body("gallery"))


func open_menu() -> void:
	_render_seals()
	_show("menu")


func open_chapters() -> void:
	_render_chapters()
	_show("chapters")


func open_gallery() -> void:
	_show("gallery")


## The "?" sheet: the rules in three illustrated steps, a key to every mark, and "Why?" for the last hint.
func open_help() -> void:
	_drop("help")
	help_return = g.help_btn
	roots["help"] = _sheet_root()
	var root: Control = roots["help"]
	root.name = "HelpSheet"
	var body := _body("help")
	Look.label(body, I18n.t("How to play"), g.f_display, 28, P.CREAM)
	for k in range(STEP_TEXTS.size()):
		body.add_child(_step_row(k + 1, I18n.t(STEP_TEXTS[k])))
	Look.label(body, I18n.t("Key"), g.f_display, 22, P.CREAM)
	for row in KEY_ROWS:
		body.add_child(_key_row(str(row[0]), I18n.t(str(row[1]))))
	Look.label(body, I18n.t("Why?"), g.f_display, 22, P.CREAM).name = "WhyTitle"
	var why := Look.label(body, g.hint_reason(), g.f_ui, 18, P.CREAM)
	why.add_to_group("help_why")
	btn(body, I18n.t("Close"), _close_help, "primary")
	_show("help")


## The language picker: "Phone setting" first, then each language with translated text, in its own name.
## Choosing one saves it, redraws the whole screen and returns to the menu.
func open_language() -> void:
	_drop("language")
	roots["language"] = _sheet_root(true)
	var body := _body("language")
	Look.label(body, I18n.t("Language"), g.f_display, 28, P.CREAM)
	for code in [""] + I18n.available():
		var choice: String = code
		var chosen: bool = g.lang == choice
		var b := btn(body, I18n.name_of(choice), func() -> void:
			g.set_language(choice)
			g.relocalize()
			g.sheets.open_menu())
		if chosen:
			b.accessibility_name = I18n.t("%s, chosen") % I18n.name_of(choice)
	btn(body, I18n.t("Back"), open_menu, "dark")
	_show("language")


func help_sheet() -> Control:
	return roots.get("help") as Control


func _close_help() -> void:
	var back := help_return
	help_return = null
	close()
	if back != null and is_instance_valid(back) and back.is_inside_tree():
		back.grab_focus()


func _step_row(n: int, text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.name = "Step%d" % n
	var art := StepArt.new()
	art.step = n
	art.custom_minimum_size = Vector2(96, 72)
	art.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(art)
	var l := Look.label(row, text, g.f_ui, 18, P.CREAM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row


func _key_row(kind: String, text: String) -> Control:
	var row := HBoxContainer.new()
	row.add_theme_constant_override("separation", 12)
	row.accessibility_name = text
	row.add_to_group("help_key")
	var sw := Swatch.new()
	sw.kind = kind
	sw.custom_minimum_size = Vector2(64, 64)
	sw.mouse_filter = Control.MOUSE_FILTER_IGNORE
	row.add_child(sw)
	var l := Look.label(row, text, g.f_ui, 18, P.CREAM)
	l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	return row


func close() -> void:
	for r in roots.values():
		(r as Control).visible = false


func _show(which: String) -> void:
	close()
	(roots[which] as Control).visible = true


## Removes a sheet that is rebuilt on each open.
func _drop(which: String) -> void:
	if roots.has(which):
		var old: Control = roots[which]
		g.sheet_layer.remove_child(old)
		old.queue_free()
		roots.erase(which)


## A full-screen shade with a panel. A scrollable panel holds its body in a ScrollContainer (the Menu, which can be taller than a phone).
func _sheet_root(scrollable: bool = false) -> Control:
	var root := Control.new()
	root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	root.mouse_filter = Control.MOUSE_FILTER_STOP
	root.visible = false
	g.sheet_layer.add_child(root)
	var shade := ColorRect.new()
	shade.color = Color(P.NIGHT, 0.8)
	shade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	shade.mouse_filter = Control.MOUSE_FILTER_STOP
	root.add_child(shade)
	var panel := PanelContainer.new()
	panel.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	panel.offset_left = 14.0
	panel.offset_top = 48.0
	panel.offset_right = -14.0
	panel.offset_bottom = -48.0
	panel.add_theme_stylebox_override("panel", Look.box(P.INDIGO_LIFT, 20, P.INDIGO, 1, P.SHADOW, 12, Vector2(0.0, 4.0), Vector4(16, 16, 16, 16)))
	root.add_child(panel)
	var body := VBoxContainer.new()
	body.name = "Body"
	body.add_theme_constant_override("separation", 12)
	body.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	if scrollable:
		var scroll := ScrollContainer.new()
		scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		panel.add_child(scroll)
		scroll.add_child(body)
	else:
		panel.add_child(body)
	return root


func _body(which: String) -> VBoxContainer:
	return (roots[which] as Control).find_child("Body", true, false) as VBoxContainer


func btn(parent: Node, text: String, cb: Callable, kind: String = "plain") -> Button:
	return g.btn(parent, text, cb, kind)


func _fill_menu(body: VBoxContainer) -> void:
	Look.label(body, I18n.t("Atelier settings"), g.f_display, 28, P.CREAM)
	var rm := CheckButton.new()
	rm.text = I18n.t("Reduce motion")
	rm.name = "ReduceMotionToggle"
	rm.button_pressed = g.reduced_motion
	rm.add_theme_font_override("font", g.f_ui_bold)
	rm.add_theme_font_size_override("font_size", 18)
	rm.add_theme_color_override("font_color", P.CREAM)
	rm.custom_minimum_size.y = 48
	Look.dress_switch(rm, P.GOLD, P.INDIGO, P.CREAM)
	rm.toggled.connect(g.set_reduced_motion)
	body.add_child(rm)
	var gl := CheckButton.new()
	gl.text = I18n.t("Guide lines")
	gl.name = "GuideLinesToggle"
	gl.button_pressed = g.guides_on
	gl.add_theme_font_override("font", g.f_ui_bold)
	gl.add_theme_font_size_override("font_size", 18)
	gl.add_theme_color_override("font_color", P.CREAM)
	gl.custom_minimum_size.y = 48
	Look.dress_switch(gl, P.GOLD, P.INDIGO, P.CREAM)
	gl.toggled.connect(g.set_guides)
	body.add_child(gl)
	_fill_seals(body)
	Feedback.attach_toggles(body)
	_localize_kit(body)
	# Switch labels wrap their words, so a long name in any language never widens the sheet.
	for n in body.find_children("*", "CheckButton", true, false):
		(n as CheckButton).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	btn(body, I18n.t("How to play"), open_help)
	btn(body, I18n.t("Today's study"), g.goto_today, "primary")
	btn(body, I18n.t("Chapters"), open_chapters)
	var lang_btn := btn(body, I18n.t("Language: %s") % I18n.name_of(g.lang), open_language)
	lang_btn.name = "LanguageRow"
	btn(body, I18n.t("Close"), close, "dark")


## The kit adds its sound, vibration, larger text and contrast switches from English keys: let Godot
## translate their text, and translate what a screen reader says about them.
func _localize_kit(v: Node) -> void:
	var kit: Array = v.find_children("Feedback*Toggle", "BaseButton", true, false)
	kit.append_array(v.find_children("Display*Toggle", "BaseButton", true, false))
	for n in kit:
		var b := n as BaseButton
		b.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_ALWAYS
		b.accessibility_name = I18n.t(b.accessibility_name)
		b.accessibility_description = I18n.t(b.accessibility_description)


## One seal per collection step, shown only once earned; the text says how many figures are made and the next seal.
func _fill_seals(body: VBoxContainer) -> void:
	Look.label(body, I18n.t("Seals"), g.f_display, 22, P.CREAM)
	seal_row = HBoxContainer.new()
	seal_row.name = "SealRow"
	seal_row.add_theme_constant_override("separation", 8)
	body.add_child(seal_row)
	for s in M.STEPS:
		var mark := SealMark.new()
		mark.step = s
		mark.font = g.f_ui_bold
		mark.custom_minimum_size = Vector2(44, 44)
		mark.mouse_filter = Control.MOUSE_FILTER_IGNORE
		mark.accessibility_name = I18n.t(M.NAMES[s])
		seal_row.add_child(mark)
		seal_marks[s] = mark
	seal_label = Look.label(body, "", g.f_ui, 18, P.CREAM)
	seal_label.name = "SealText"
	_render_seals()


func _render_seals() -> void:
	var count: int = g.made_count()
	var earned: Array = M.earned(count)
	for s in seal_marks:
		(seal_marks[s] as Control).visible = earned.has(s)
	seal_row.visible = not earned.is_empty()
	var nxt := M.next_step(count)
	if earned.is_empty():
		seal_label.text = I18n.t("No seals yet. The first comes with your first figure.")
	elif nxt == 0:
		seal_label.text = I18n.t("%d figures made. Every seal earned.") % count
	elif count == 1:
		seal_label.text = I18n.t("1 figure made. Next seal at %d.") % nxt
	else:
		seal_label.text = I18n.t("%d figures made. Next seal at %d.") % [count, nxt]


func _fill_chapters(body: VBoxContainer) -> void:
	Look.label(body, I18n.t("Chapters"), g.f_display, 28, P.CREAM)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	chapter_list = VBoxContainer.new()
	chapter_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapter_list.add_theme_constant_override("separation", 8)
	scroll.add_child(chapter_list)
	# Built once; opening the sheet only rewrites the labels, so no nodes are freed during play.
	today_btn = btn(chapter_list, I18n.t("Today's study"), g.goto_today, "primary")
	for ch in P.CHAPTERS:
		chapter_heads[ch] = Look.label(chapter_list, I18n.t(ch), g.f_display, 22, P.CREAM)
		var holder: Container = chapter_list
		if ch == "Studies":
			Look.label(chapter_list, I18n.t(P.STUDIES_INTRO), g.f_ui, 16, P.HAZE)
			var grid := GridContainer.new()
			grid.columns = 3
			grid.add_theme_constant_override("h_separation", 8)
			grid.add_theme_constant_override("v_separation", 8)
			chapter_list.add_child(grid)
			holder = grid
		for i in range(g.figures.size()):
			if g.figures[i]["chapter"] == ch:
				chapter_buttons[i] = btn(holder, "", g.goto_figure.bind(i))
				if ch != "Studies":
					_add_chapter_thumb(i, chapter_buttons[i])
	btn(body, I18n.t("Close"), close, "dark")


## A silhouette on the left of a chapter button. Text moves right of it, so nothing overlaps.
func _add_chapter_thumb(i: int, b: Button) -> void:
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	for state in ["normal", "hover", "pressed", "disabled", "focus"]:
		var sb: StyleBox = b.get_theme_stylebox(state)
		if sb == null:
			continue
		var dup: StyleBox = sb.duplicate()
		dup.content_margin_left = 60.0
		b.add_theme_stylebox_override(state, dup)
	var thumb := Thumb.new()
	thumb.fig = g.figures[i]
	thumb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	thumb.set_anchors_and_offsets_preset(Control.PRESET_CENTER_LEFT)
	thumb.offset_left = 8.0
	thumb.offset_right = 48.0
	thumb.offset_top = -20.0
	thumb.offset_bottom = 20.0
	b.add_child(thumb)
	chapter_thumbs[i] = thumb


func _render_chapters() -> void:
	for i in range(g.figures.size()):
		var fig: Dictionary = g.figures[i]
		var b: Button = chapter_buttons[i]
		var done: bool = g.figure_done(i)
		if chapter_thumbs.has(i):
			var thumb: Thumb = chapter_thumbs[i]
			thumb.made = done
			thumb.queue_redraw()
		if fig["chapter"] == "Studies":
			var n := str(g.study_no(fig))
			b.text = (I18n.t("%s · made") % n) if done else n
			var label_name: String = g.fig_name(fig)
			b.accessibility_name = (I18n.t("%s, made") % label_name) if done else label_name
		else:
			b.text = I18n.t("%d. %s") % [i + 1, g.fig_name(fig)]
			if done:
				b.text = I18n.t("%s  ·  made") % b.text
	for ch in chapter_heads:
		var n: Vector2i = g._chapter_counts(ch)
		(chapter_heads[ch] as Label).text = I18n.t("%s  %d/%d") % [I18n.t(ch), n.x, n.y]
	var t: int = g.todays_study()
	today_btn.text = I18n.t("Today's study · No. %s") % str(g.study_no(g.figures[t]))


func _fill_gallery(body: VBoxContainer) -> void:
	Look.label(body, I18n.t("Figure gallery"), g.f_display, 28, P.CREAM)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	gallery_grid = GridContainer.new()
	gallery_grid.columns = 2
	gallery_grid.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	gallery_grid.add_theme_constant_override("h_separation", 10)
	gallery_grid.add_theme_constant_override("v_separation", 10)
	scroll.add_child(gallery_grid)
	for i in range(g.figures.size()):
		var fig: Dictionary = g.figures[i]
		var cell := VBoxContainer.new()
		cell.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		gallery_grid.add_child(cell)
		var t := Thumb.new()
		t.fig = fig
		t.custom_minimum_size = Vector2(0.0, 150.0)
		t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		cell.add_child(t)
		Look.label(cell, I18n.t("%d %s") % [i + 1, g.fig_name(fig)], g.f_ui_bold, 16, P.CREAM)
	btn(body, I18n.t("Close"), close, "dark")


## QA and store captures: bring figure `i`'s thumbnail to the top of the gallery.
func scroll_gallery_to(i: int) -> void:
	if i < 0 or i >= gallery_grid.get_child_count():
		return
	var scroll := gallery_grid.get_parent() as ScrollContainer
	scroll.scroll_vertical = int((gallery_grid.get_child(i) as Control).position.y)
