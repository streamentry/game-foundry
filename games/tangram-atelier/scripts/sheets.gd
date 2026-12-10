## Overlay sheets: Menu, Chapters and the QA-only Gallery. Built once, shown and hidden.
extends RefCounted

const Rules = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Feedback = preload("res://scripts/kit/feedback.gd")

var g: Control
var roots: Dictionary = {}
var chapter_list: VBoxContainer
var chapter_buttons: Dictionary = {}
var chapter_heads: Dictionary = {}
var chapter_thumbs: Dictionary = {}
var today_btn: Button
var gallery_grid: GridContainer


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
	roots["menu"] = _sheet_root()
	_fill_menu(_body("menu"))
	roots["chapters"] = _sheet_root()
	_fill_chapters(_body("chapters"))
	roots["gallery"] = _sheet_root()
	_fill_gallery(_body("gallery"))


func open_menu() -> void:
	_show("menu")


func open_chapters() -> void:
	_render_chapters()
	_show("chapters")


func open_gallery() -> void:
	_show("gallery")


func close() -> void:
	for r in roots.values():
		(r as Control).visible = false


func _show(which: String) -> void:
	close()
	(roots[which] as Control).visible = true


func _sheet_root() -> Control:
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
	panel.add_child(body)
	return root


func _body(which: String) -> VBoxContainer:
	return (roots[which] as Control).find_child("Body", true, false) as VBoxContainer


func btn(parent: Node, text: String, cb: Callable, kind: String = "plain") -> Button:
	return g.btn(parent, text, cb, kind)


func _fill_menu(body: VBoxContainer) -> void:
	Look.label(body, "Atelier settings", g.f_display, 28, P.CREAM)
	var rm := CheckButton.new()
	rm.text = "Reduce motion"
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
	gl.text = "Guide lines"
	gl.name = "GuideLinesToggle"
	gl.button_pressed = g.guides_on
	gl.add_theme_font_override("font", g.f_ui_bold)
	gl.add_theme_font_size_override("font_size", 18)
	gl.add_theme_color_override("font_color", P.CREAM)
	gl.custom_minimum_size.y = 48
	Look.dress_switch(gl, P.GOLD, P.INDIGO, P.CREAM)
	gl.toggled.connect(g.set_guides)
	body.add_child(gl)
	Feedback.attach_toggles(body)
	Look.label(body, P.HOW_TO, g.f_ui, 17, P.CREAM)
	btn(body, "Today's study", g.goto_today, "primary")
	btn(body, "Chapters", open_chapters)
	btn(body, "Close", close, "dark")


func _fill_chapters(body: VBoxContainer) -> void:
	Look.label(body, "Chapters", g.f_display, 28, P.CREAM)
	var scroll := ScrollContainer.new()
	scroll.size_flags_vertical = Control.SIZE_EXPAND_FILL
	scroll.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	body.add_child(scroll)
	chapter_list = VBoxContainer.new()
	chapter_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	chapter_list.add_theme_constant_override("separation", 8)
	scroll.add_child(chapter_list)
	# Built once; opening the sheet only rewrites the labels, so no nodes are freed during play.
	today_btn = btn(chapter_list, "Today's study", g.goto_today, "primary")
	for ch in P.CHAPTERS:
		chapter_heads[ch] = Look.label(chapter_list, ch, g.f_display, 22, P.CREAM)
		var holder: Container = chapter_list
		if ch == "Studies":
			Look.label(chapter_list, P.STUDIES_INTRO, g.f_ui, 16, P.HAZE)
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
	btn(body, "Close", close, "dark")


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
			b.text = "%s%s" % [str(fig["name"]).trim_prefix("Study "), " · made" if done else ""]
			b.accessibility_name = "%s%s" % [fig["name"], ", made" if done else ""]
		else:
			b.text = "%d. %s%s" % [i + 1, fig["name"], "  ·  made" if done else ""]
	for ch in chapter_heads:
		var n: Vector2i = g._chapter_counts(ch)
		(chapter_heads[ch] as Label).text = "%s  %d/%d" % [ch, n.x, n.y]
	var t: int = g.todays_study()
	today_btn.text = "Today's study · No. %s" % str(g.figures[t]["name"]).trim_prefix("Study ")


func _fill_gallery(body: VBoxContainer) -> void:
	Look.label(body, "Figure gallery", g.f_display, 28, P.CREAM)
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
		Look.label(cell, "%d %s" % [i + 1, fig["name"]], g.f_ui_bold, 16, P.CREAM)
	btn(body, "Close", close, "dark")


## QA and store captures: bring figure `i`'s thumbnail to the top of the gallery.
func scroll_gallery_to(i: int) -> void:
	if i < 0 or i >= gallery_grid.get_child_count():
		return
	var scroll := gallery_grid.get_parent() as ScrollContainer
	scroll.scroll_vertical = int((gallery_grid.get_child(i) as Control).position.y)
