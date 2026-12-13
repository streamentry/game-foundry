extends RefCounted
## The playing board: a marker row above seven tappable columns and a 7 x 6 face with
## round holes. Layers, back to front: shadow and dark hole backing, the discs (which
## drop in from above and are clipped by the face), the face (a shader that cuts the
## holes), the overlay (drop marker, gold winning line) and the column buttons.
## Positions come from the board width, so a phone, a tablet and a landscape window
## all fit. The host owns the state; this only draws it.

const R = preload("res://scripts/rules.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Disc = preload("res://scripts/disc.gd")

const PAD_F := 0.12
const MARKER_F := 0.95
const MIN_CELL := 46.0
const MAX_CELL := 100.0
const DROP_S := 0.34

const FACE_SHADER := """
shader_type canvas_item;
uniform vec4 face_color : source_color = vec4(0.055, 0.231, 0.263, 1.0);
uniform vec4 rim_color : source_color = vec4(0.18, 0.49, 0.54, 1.0);
uniform vec2 size_px = vec2(300.0, 260.0);
uniform vec2 origin_px = vec2(20.0, 20.0);
uniform float cell_px = 40.0;
uniform float hole_f = 0.40;
uniform float corner_px = 20.0;
void fragment() {
	vec2 p = UV * size_px;
	vec2 q = abs(p - size_px * 0.5) - (size_px * 0.5 - vec2(corner_px));
	float d_box = length(max(q, 0.0)) + min(max(q.x, q.y), 0.0) - corner_px;
	float a_box = clamp(0.5 - d_box, 0.0, 1.0);
	vec2 g = (p - origin_px) / cell_px;
	vec2 c = clamp(floor(g), vec2(0.0), vec2(6.0, 5.0)) + 0.5;
	float d = (length(g - c) - hole_f) * cell_px;
	float a_hole = clamp(0.5 + d, 0.0, 1.0);
	float rim = (1.0 - clamp(d / 4.0, 0.0, 1.0)) * step(0.0, d);
	vec3 col = face_color.rgb * mix(1.08, 0.92, UV.y);
	col = mix(col, rim_color.rgb, rim * 0.55);
	float edge = (1.0 - clamp(-d_box / 3.0, 0.0, 1.0));
	col = mix(col, rim_color.rgb, edge * 0.8);
	COLOR = vec4(col, a_box * a_hole);
}
"""

var host = null
var root: Control = null
var back: Control = null
var disc_layer: Control = null
var face: ColorRect = null
var overlay: Control = null
var marker: Disc = null
var discs: Array = []
var buttons: Array = []
var cell := 56.0
var origin := Vector2.ZERO
var top_y := 0.0
var pre_h := 50.0
var face_rect := Rect2()
var marker_col := 3
var hint_col := -1
var line_cells: Array = []
var line_t := 1.0
var last_moves := 0
var _hint_style: StyleBoxFlat = null
var _hover_style: StyleBoxFlat = null


func _init(h) -> void:
	host = h


# ── build ───────────────────────────────────────────────────────────────────
func build() -> void:
	back = _Back.new(self)
	root.add_child(back)
	disc_layer = Control.new()
	disc_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(disc_layer)
	for i in R.CELLS:
		var d := Disc.new(1, false)
		d.visible = false
		disc_layer.add_child(d)
		discs.append(d)
	face = ColorRect.new()
	face.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var sh := Shader.new()
	sh.code = FACE_SHADER
	var mat := ShaderMaterial.new()
	mat.shader = sh
	mat.set_shader_parameter("face_color", host.BOARD)
	mat.set_shader_parameter("rim_color", host.BOARD_RIM)
	face.material = mat
	root.add_child(face)
	overlay = _Overlay.new(self)
	root.add_child(overlay)
	marker = Disc.new(1, true)
	overlay.add_child(marker)
	_hint_style = Look.box(Color(Disc.GOLD, 0.12), 12, Disc.GOLD, 3)
	_hover_style = Look.box(Color(1, 1, 1, 0.07), 12, Color(1, 1, 1, 0.0), 0)
	for c in R.COLS:
		var b := Button.new()
		b.focus_mode = Control.FOCUS_ALL
		b.accessibility_name = "Column %d" % (c + 1)
		b.pressed.connect(host.tap_column.bind(c))
		b.button_down.connect(host.set_preview.bind(c))
		b.mouse_entered.connect(host.set_preview.bind(c))
		b.focus_entered.connect(host.set_preview.bind(c))
		root.add_child(b)
		buttons.append(b)
	_dress_buttons()


func _dress_buttons() -> void:
	for c in buttons.size():
		var b: Button = buttons[c]
		var lit: bool = c == hint_col
		var normal: StyleBox = _hint_style if lit else Look.box(Color(0, 0, 0, 0), 12)
		Look.dress(b, {"normal": normal, "hover": _hint_style if lit else _hover_style,
			"pressed": Look.box(Color(1, 1, 1, 0.14), 12, Disc.GOLD if lit else Color(1, 1, 1, 0), 3 if lit else 0),
			"disabled": normal, "focus": Look.focus_ring(host.ON_PAGE, 12)})


# ── layout ──────────────────────────────────────────────────────────────────
## Fits the grid to the root's size and places every layer.
func layout() -> void:
	if root == null:
		return
	var w := root.size.x
	if w <= 0.0:
		return
	# The board takes what the page has left after its own chrome (header, seats,
	# status, buttons); on a short window it keeps a playable minimum and the page scrolls.
	var chrome: float = host.page.get_combined_minimum_size().y - root.custom_minimum_size.y + 20.0
	var avail: float = host.scroll.size.y - chrome
	var cell_w := w / (R.COLS + 2.0 * PAD_F)
	var cell_h := avail / (R.ROWS + 2.0 * PAD_F + MARKER_F)
	cell = floorf(clampf(minf(cell_w, cell_h), MIN_CELL, MAX_CELL))
	pre_h = cell * MARKER_F
	var pad := cell * PAD_F
	var fw := cell * R.COLS + 2.0 * pad
	var fh := cell * R.ROWS + 2.0 * pad
	var total := ceilf(pre_h + fh)
	if absf(root.custom_minimum_size.y - total) > 0.5:
		root.custom_minimum_size.y = total
	var h := maxf(total, root.size.y)
	var x0 := floorf((w - fw) / 2.0)
	top_y = floorf(maxf(0.0, (h - total) / 2.0))
	face_rect = Rect2(x0, top_y + pre_h, fw, fh)
	origin = face_rect.position + Vector2(pad, pad)
	for ctl in [back, disc_layer, overlay]:
		(ctl as Control).position = Vector2.ZERO
		(ctl as Control).size = Vector2(w, h)
	face.position = face_rect.position
	face.size = face_rect.size
	var mat := face.material as ShaderMaterial
	mat.set_shader_parameter("size_px", face_rect.size)
	mat.set_shader_parameter("origin_px", Vector2(pad, pad))
	mat.set_shader_parameter("cell_px", cell)
	mat.set_shader_parameter("hole_f", Disc.HOLE_FRAC)
	mat.set_shader_parameter("corner_px", minf(cell * 0.42, 26.0))
	for i in R.CELLS:
		var d: Disc = discs[i]
		d.position = cell_pos(i / R.COLS, i % R.COLS)
		d.size = Vector2(cell, cell)
	for c in R.COLS:
		var b: Button = buttons[c]
		b.position = Vector2(origin.x + c * cell, top_y)
		b.size = Vector2(cell, pre_h + fh)
	_place_marker()
	back.queue_redraw()
	overlay.queue_redraw()


func cell_pos(r: int, c: int) -> Vector2:
	return origin + Vector2(c * cell, r * cell)


func cell_center(r: int, c: int) -> Vector2:
	return cell_pos(r, c) + Vector2(cell, cell) / 2.0


func _place_marker() -> void:
	var s := cell * 0.9
	marker.size = Vector2(s, s)
	marker.position = Vector2(origin.x + marker_col * cell + (cell - s) / 2.0, top_y + (pre_h - s) / 2.0 - cell * 0.1)


# ── state → view ────────────────────────────────────────────────────────────
## Shows a state. `animate_from` is the number of moves already on show: a disc played
## after that drops in; pass -1 to just set everything (new game, undo, resume).
func sync(st: Dictionary, animate: bool) -> void:
	var grid: Array = st["grid"]
	var moves: Array = st["moves"]
	for i in R.CELLS:
		var d: Disc = discs[i]
		var v: int = grid[i]
		if int(d.get_meta(&"shown", -1)) != v:
			d.set_meta(&"shown", v)
			d.visible = v != 0
			if v != 0:
				d.kind = v
			_rest(d)
	if animate and moves.size() == last_moves + 1 and not host.motion.reduced_motion and not host.instant and root.is_inside_tree():
		var col: int = moves.back()
		var r := _row_of_last(grid, col)
		if r >= 0:
			_animate_drop(discs[r * R.COLS + col], r)
	last_moves = moves.size()
	line_cells = st["line"]
	var show_marker: bool = not st["over"]
	marker.visible = show_marker
	marker.kind = st["turn"]
	marker.lit = hint_col >= 0 and show_marker
	for c in buttons.size():
		var b: Button = buttons[c]
		var free := R.ROWS - _filled(grid, c)
		b.accessibility_name = "Column %d, %d free%s" % [c + 1, free, ", suggested" if c == hint_col else ""]
	_dress_buttons()
	_place_marker()
	overlay.queue_redraw()


func _filled(grid: Array, col: int) -> int:
	var n := 0
	for r in R.ROWS:
		if grid[r * R.COLS + col] != 0:
			n += 1
	return n


func _row_of_last(grid: Array, col: int) -> int:
	for r in R.ROWS:
		if grid[r * R.COLS + col] != 0:
			return r
	return -1


func _rest(d: Control) -> void:
	d.offset_transform_enabled = true
	d.offset_transform_position = Vector2.ZERO


func _animate_drop(d: Control, row: int) -> void:
	var start := -(top_y + pre_h + row * cell + cell)
	d.offset_transform_position = Vector2(0, start)
	var tw: Tween = host.create_tween()
	tw.tween_property(d, "offset_transform_position", Vector2.ZERO, DROP_S + row * 0.0) \
		.set_trans(Tween.TRANS_BOUNCE).set_ease(Tween.EASE_OUT)


func set_marker(col: int) -> void:
	marker_col = clampi(col, 0, R.COLS - 1)
	_place_marker()
	overlay.queue_redraw()


func set_hint(col: int) -> void:
	hint_col = col


## Draws the gold winning line, growing across the four discs unless motion is reduced.
func show_line(animated: bool) -> void:
	if line_cells.is_empty():
		line_t = 1.0
		overlay.queue_redraw()
		return
	if animated and not host.motion.reduced_motion and not host.instant and root.is_inside_tree():
		line_t = 0.0
		var tw: Tween = host.create_tween()
		tw.tween_method(func(v: float) -> void:
			line_t = v
			overlay.queue_redraw(), 0.0, 1.0, 0.45).set_trans(Tween.TRANS_SINE).set_ease(Tween.EASE_OUT)
	else:
		line_t = 1.0
	overlay.queue_redraw()


## Rect (in root coordinates) of a column's tap target.
func column_rect(c: int) -> Rect2:
	return Rect2((buttons[c] as Control).position, (buttons[c] as Control).size)


# ── drawing layers ──────────────────────────────────────────────────────────
class _Back extends Control:
	var b = null

	func _init(board) -> void:
		b = board
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var r: Rect2 = b.face_rect
		if r.size.x <= 0.0:
			return
		var rad := minf(b.cell * 0.42, 26.0)
		var shadow := StyleBoxFlat.new()
		shadow.bg_color = Color(0, 0, 0, 0.35)
		shadow.set_corner_radius_all(int(rad))
		shadow.anti_aliasing = true
		draw_style_box(shadow, Rect2(r.position + Vector2(0, 7), r.size))
		var inner := StyleBoxFlat.new()
		inner.bg_color = Disc.HOLE
		inner.set_corner_radius_all(int(rad))
		inner.anti_aliasing = true
		draw_style_box(inner, r)


class _Overlay extends Control:
	var b = null

	func _init(board) -> void:
		b = board
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		if b.cell <= 0.0:
			return
		_draw_chevron()
		_draw_line()

	func _draw_chevron() -> void:
		if not b.marker.visible:
			return
		var cx: float = b.origin.x + b.marker_col * b.cell + b.cell / 2.0
		var y: float = b.face_rect.position.y - b.cell * 0.12
		var s: float = b.cell * 0.2
		var pts := PackedVector2Array([Vector2(cx - s, y - s * 0.9), Vector2(cx + s, y - s * 0.9), Vector2(cx, y)])
		draw_colored_polygon(pts, Disc.GOLD if b.hint_col == b.marker_col else Color(b.host.ON_PAGE, 0.85))

	func _draw_line() -> void:
		var cells: Array = b.line_cells
		if cells.size() < 4:
			return
		var first: Array = cells[0]
		var last: Array = cells[cells.size() - 1]
		var p0: Vector2 = b.cell_center(first[0], first[1])
		var p1: Vector2 = b.cell_center(last[0], last[1])
		var end: Vector2 = p0.lerp(p1, b.line_t)
		var w := maxf(5.0, b.cell * 0.12)
		draw_line(p0, end, Color(0, 0, 0, 0.55), w + 4.0, true)
		draw_line(p0, end, Disc.GOLD, w, true)
		for i in cells.size():
			var t := float(i) / float(cells.size() - 1)
			if t > b.line_t + 0.001:
				continue
			var cc: Vector2 = b.cell_center(cells[i][0], cells[i][1])
			draw_arc(cc, b.cell * 0.44, 0.0, TAU, 40, Color(0, 0, 0, 0.55), w * 0.7 + 3.0, true)
			draw_arc(cc, b.cell * 0.44, 0.0, TAU, 40, Disc.GOLD, w * 0.7, true)
