extends Control
## The puzzle sheet. Number cells are Buttons (each square can be reached and named),
## operator cells are Labels, and blank odd/odd cells are hatched. Cell rules,
## equation underlines, ≠ marks and hint ticks are drawn on one overlay above the
## cells. Presentation only: rules.gd decides what is right. Host: main.gd.
const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")

var host: Node
var puzzle: Dictionary = {}
var cell_px: float = 64.0
var cells: Array = []
var eq_list: Array = []
var eq_labels: Array = []
var overlay: Control
var f_bold: Font
var f_regular: Font
var f_op: Font
var view: Dictionary = {}


func setup(owner_node: Node, bold: Font, regular: Font, op: Font) -> void:
	host = owner_node
	f_bold = bold
	f_regular = regular
	f_op = op
	mouse_filter = Control.MOUSE_FILTER_PASS
	accessibility_name = "Puzzle sheet"


## Fits the square sheet to a cell size in canvas points.
func set_cell(px: float) -> void:
	cell_px = maxf(px, 40.0)
	_layout()


func side() -> float:
	return cell_px * float(puzzle.get("n", 5))


func cell_control(r: int, c: int) -> Control:
	return cells[r][c] as Control


## Every visible control belonging to equation e (operands, operators and result).
func equation_controls(e: int) -> Array:
	var out: Array = []
	if e < 0 or e >= eq_list.size():
		return out
	var eq: Dictionary = eq_list[e]
	for cell in eq["cells"]:
		out.append(cells[cell[0]][cell[1]])
	return out


## Rebuilds every cell for a new puzzle. Called only when the puzzle changes.
func build(p: Dictionary) -> void:
	for child in get_children():
		remove_child(child)
		child.queue_free()
	puzzle = p
	var n: int = p["n"]
	eq_list = R.equations(p)
	eq_labels = []
	for e in eq_list.size():
		eq_labels.append(null)
	cells = []
	for r in n:
		var row: Array = []
		row.resize(n)
		row.fill(null)
		cells.append(row)
	for r in n:
		for c in n:
			if r % 2 == 0 and c % 2 == 0:
				cells[r][c] = _make_number(r, c)
			elif r % 2 == 1 and c % 2 == 0 or r % 2 == 0 and c % 2 == 1:
				cells[r][c] = _make_op(r, c)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	view = {}
	_layout()


func _make_number(r: int, c: int) -> Button:
	var b := Button.new()
	b.text = ""
	b.alignment = HORIZONTAL_ALIGNMENT_CENTER
	b.clip_text = true
	b.pressed.connect(_on_cell.bind(r, c))
	add_child(b)
	return b


func _make_op(r: int, c: int) -> Label:
	var l := Label.new()
	var n: int = puzzle["n"]
	var key: String = puzzle["ops"][r][c]
	l.text = P.OP_TEXT.get(key, "=")
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", f_op)
	l.add_theme_color_override("font_color", P.LEDGER)
	l.accessibility_name = P.OP_WORD.get(key, "equals")
	if key == "=":
		var m := (n + 1) / 2
		eq_labels[r / 2 if c == n - 2 else m + c / 2] = l
	add_child(l)
	return l


func _on_cell(r: int, c: int) -> void:
	if host != null and host.has_method("tap_cell"):
		host.tap_cell(r, c)


func _font_px() -> int:
	return clampi(int(cell_px * 0.42), 26, 34)


func _layout() -> void:
	if puzzle.is_empty():
		custom_minimum_size = Vector2.ZERO
		return
	var n: int = puzzle["n"]
	var px := cell_px
	custom_minimum_size = Vector2(px * n, px * n)
	var fs := _font_px()
	for r in n:
		for c in n:
			var ctrl: Control = cells[r][c]
			if ctrl == null:
				continue
			ctrl.position = Vector2(c * px, r * px)
			ctrl.size = Vector2(px, px)
			ctrl.add_theme_font_size_override("font_size", fs)
	if overlay != null:
		overlay.queue_redraw()


## view: values (n×n placed numbers, givens included), hinted (n×n bool),
## selected (Vector2i, (-1,-1) for none), states (per equation: open | ok | wrong),
## marks (show ≠ on wrong lines).
func render(v: Dictionary) -> void:
	view = v
	if puzzle.is_empty():
		return
	var n: int = puzzle["n"]
	var sel: Vector2i = v["selected"]
	for r in range(0, n, 2):
		for c in range(0, n, 2):
			var b: Button = cells[r][c]
			var val: int = int(v["values"][r][c])
			var given: bool = int(puzzle["cells"][r][c]) != 0
			_style_number(b, given, sel == Vector2i(r, c))
			b.text = str(val) if val > 0 else ""
			b.accessibility_name = _cell_name(r, c, val, given, bool(v["hinted"][r][c]))
	var marks: bool = bool(v["marks"])
	for e in eq_list.size():
		var lab: Label = eq_labels[e]
		if lab == null:
			continue
		var st: String = v["states"][e]
		if marks and st == "wrong":
			lab.text = "≠"
			lab.add_theme_color_override("font_color", P.RED_INK)
			lab.accessibility_name = "does not equal, this line does not balance"
		else:
			lab.text = "="
			lab.add_theme_color_override("font_color", P.LEDGER)
			lab.accessibility_name = "equals, this line balances" if st == "ok" else "equals"
	if overlay != null:
		overlay.queue_redraw()


func _cell_name(r: int, c: int, val: int, given: bool, hinted: bool) -> String:
	var n: int = puzzle["n"]
	var across := "Row %d across" % (r / 2 + 1)
	var pos: String = "result" if c == n - 1 else String(P.POSITION_WORD[mini(c / 2, 3)]) + " number"
	var state := "empty"
	if given:
		state = "printed %d" % val
	elif val > 0:
		state = ("hinted %d" if hinted else "you wrote %d") % val
	return "%s, %s, %s" % [across, pos, state]


func _style_number(b: Button, given: bool, selected: bool) -> void:
	var fill: Color = P.LAMP if selected else P.SHEET
	var edge := Color(0, 0, 0, 0)
	var edge_w := 0
	if selected:
		edge = P.NAVY
		edge_w = 3
	var pad := Vector4(2, 2, 2, 2)
	var states := {
		"normal": Look.box(fill, 0, edge, edge_w, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"hover": Look.box(P.LAMP if selected else Color("#F8F4E2"), 0, edge, edge_w, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"pressed": Look.box(P.LAMP, 0, edge, edge_w, Color(0, 0, 0, 0), 0, Vector2.ZERO, pad),
		"focus": Look.focus_ring(P.NAVY, 0),
		"ink": P.GREY_INK if given else P.NAVY,
	}
	Look.dress(b, states, f_regular if given else f_bold, _font_px())


func _draw_overlay() -> void:
	if puzzle.is_empty():
		return
	var n: int = puzzle["n"]
	var px := cell_px
	var total := px * n
	_draw_hatching(n, px)
	for i in n + 1:
		overlay.draw_line(Vector2(i * px, 0), Vector2(i * px, total), P.RULE, 1.0)
		overlay.draw_line(Vector2(0, i * px), Vector2(total, i * px), P.RULE, 1.0)
	overlay.draw_rect(Rect2(Vector2.ZERO, Vector2(total, total)), P.LEDGER, false, 2.0)
	if view.is_empty():
		return
	_draw_equations(px, total)
	_draw_ticks(px)
	_draw_balanced_ticks(px)


func _draw_hatching(n: int, px: float) -> void:
	for r in range(1, n, 2):
		for c in range(1, n, 2):
			var ox := c * px
			var oy := r * px
			overlay.draw_rect(Rect2(ox, oy, px, px), P.PAPER)
			var k := -px
			while k < px:
				var x0 := maxf(0.0, -k)
				var x1 := minf(px, px - k)
				if x0 < x1:
					overlay.draw_line(Vector2(ox + x0, oy + x0 + k), Vector2(ox + x1, oy + x1 + k), P.HATCH, 1.0)
				k += 9.0


func _draw_equations(px: float, total: float) -> void:
	var states: Array = view["states"]
	var marks: bool = bool(view["marks"])
	var sel: Vector2i = view["selected"]
	for e in eq_list.size():
		var eq: Dictionary = eq_list[e]
		var st: String = states[e]
		var line: int = eq["line"]
		var a: Vector2
		var b: Vector2
		if eq["axis"] == "row":
			a = Vector2(0, (line + 1) * px - 4)
			b = Vector2(total, (line + 1) * px - 4)
		else:
			a = Vector2(line * px + 4, 0)
			b = Vector2(line * px + 4, total)
		var focus: bool = (eq["axis"] == "row" and sel.x == line) or (eq["axis"] == "col" and sel.y == line)
		if st == "ok":
			overlay.draw_line(a, b, P.LEDGER, 5.0)
		elif focus:
			overlay.draw_line(a, b, P.LEDGER, 2.0)
		if st == "wrong" and marks:
			_dashed(a, b, P.RED_INK, 3.0)


func _dashed(a: Vector2, b: Vector2, color: Color, width: float) -> void:
	var length := a.distance_to(b)
	var dir := (b - a) / maxf(length, 0.001)
	var t := 0.0
	while t < length:
		var end := minf(t + 7.0, length)
		overlay.draw_line(a + dir * t, a + dir * end, color, width)
		t += 11.0


func _draw_ticks(px: float) -> void:
	var hinted: Array = view["hinted"]
	var n: int = puzzle["n"]
	for r in range(0, n, 2):
		for c in range(0, n, 2):
			if not bool(hinted[r][c]):
				continue
			var ox := c * px
			var oy := r * px
			var pts := PackedVector2Array([
				Vector2(ox + px * 0.66, oy + px * 0.30),
				Vector2(ox + px * 0.76, oy + px * 0.42),
				Vector2(ox + px * 0.90, oy + px * 0.16),
			])
			overlay.draw_polyline(pts, P.LEDGER, 3.0)


## A balanced line gets a check mark in its "=" cell, so the state is not carried by
## the thick underline colour alone (checklist X1). The mark sits clear of the glyph.
func _draw_balanced_ticks(px: float) -> void:
	var states: Array = view["states"]
	var n: int = puzzle["n"]
	for e in eq_list.size():
		if states[e] != "ok":
			continue
		var eq: Dictionary = eq_list[e]
		var line: int = eq["line"]
		var r: int = line if eq["axis"] == "row" else n - 2
		var c: int = n - 2 if eq["axis"] == "row" else line
		var ox := c * px
		var oy := r * px
		var pts := PackedVector2Array([
			Vector2(ox + px * 0.62, oy + px * 0.78),
			Vector2(ox + px * 0.71, oy + px * 0.88),
			Vector2(ox + px * 0.88, oy + px * 0.64),
		])
		overlay.draw_polyline(pts, P.LEDGER, 2.5)


## A rubber-stamp "BALANCED" over the sheet. Animated unless reduced motion is on.
func show_stamp(animated: bool) -> void:
	var old := get_node_or_null("Stamp")
	if old != null:
		old.queue_free()
	var s := side()
	var w := minf(s * 0.82, 320.0)
	var h := 68.0
	var box := StyleBoxFlat.new()
	box.bg_color = Color(P.SHEET, 0.92)
	box.set_border_width_all(4)
	box.border_color = P.RED_INK
	box.set_corner_radius_all(8)
	var panel := Panel.new()
	panel.name = "Stamp"
	panel.mouse_filter = Control.MOUSE_FILTER_IGNORE
	panel.add_theme_stylebox_override("panel", box)
	panel.size = Vector2(w, h)
	panel.position = Vector2((s - w) / 2.0, (s - h) / 2.0)
	panel.pivot_offset = Vector2(w, h) / 2.0
	panel.rotation = deg_to_rad(-6.0)
	var l := Label.new()
	l.text = "BALANCED"
	l.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
	l.mouse_filter = Control.MOUSE_FILTER_IGNORE
	l.add_theme_font_override("font", f_bold)
	l.add_theme_font_size_override("font_size", 34)
	l.add_theme_color_override("font_color", P.RED_INK)
	panel.add_child(l)
	add_child(panel)
	if animated and is_inside_tree():
		panel.scale = Vector2(1.6, 1.6)
		panel.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(panel, "scale", Vector2.ONE, 0.22).set_trans(Tween.TRANS_BACK).set_ease(Tween.EASE_OUT)
		tw.parallel().tween_property(panel, "modulate:a", 1.0, 0.16)
