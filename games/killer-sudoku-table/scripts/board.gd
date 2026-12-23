extends Control
## The 9x9 board, drawn in one control. Cages are dashed outlines with the total in the
## top-left square of the cage (16 px or larger); a square you are on is a yellow square with a
## heavy frame; a wrong number gets a slash through it, so nothing relies on colour alone.
## Tapping selects a square; the number pad and tools live in main.gd.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/palette.gd")
const C = preload("res://scripts/clues.gd")
const M = preload("res://scripts/modes.gd")
const Display = preload("res://scripts/kit/display.gd")
const I18n = preload("res://scripts/i18n.gd")

signal cell_pressed(index: int)
signal move_requested(dr: int, dc: int)

var host = null
var spawn := {}  # cell -> 0..1 pop progress for a just-placed number
var _pop_cell := -1
var _pop_t := 1.0
var _fills: Array = []


func _ready() -> void:
	focus_mode = Control.FOCUS_ALL
	mouse_filter = Control.MOUSE_FILTER_STOP
	accessibility_name = I18n.t("Killer Sudoku board")
	resized.connect(queue_redraw)


func cell_size() -> float:
	return size.x / 9.0


func cell_rect(i: int) -> Rect2:
	var s := cell_size()
	return Rect2((i % 9) * s, (i / 9) * s, s, s)


func cell_at(pos: Vector2) -> int:
	var s := cell_size()
	if s <= 0.0 or pos.x < 0.0 or pos.y < 0.0 or pos.x >= size.x or pos.y >= size.y:
		return -1
	return int(pos.y / s) * 9 + int(pos.x / s)


func pop(i: int) -> void:
	_pop_cell = i
	_pop_t = 0.0
	if host != null and host.motion.reduced_motion:
		_pop_t = 1.0
	set_process(_pop_t < 1.0)
	queue_redraw()


func _process(delta: float) -> void:
	_pop_t = minf(1.0, _pop_t + delta / 0.18)
	queue_redraw()
	if _pop_t >= 1.0:
		set_process(false)


func _gui_input(e: InputEvent) -> void:
	if e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT:
		var i := cell_at(e.position)
		if i >= 0:
			grab_focus()
			cell_pressed.emit(i)
			accept_event()
	elif e is InputEventKey and e.pressed and not e.echo:
		var d := {KEY_LEFT: Vector2i(0, -1), KEY_RIGHT: Vector2i(0, 1), KEY_UP: Vector2i(-1, 0), KEY_DOWN: Vector2i(1, 0)}
		if d.has(e.keycode):
			move_requested.emit(d[e.keycode].x, d[e.keycode].y)
			accept_event()


func _ink() -> Color:
	return Color("#000000") if Display.high_contrast else P.INK


func _draw() -> void:
	if host == null or host.p.is_empty():
		return
	var s := cell_size()
	var sel: int = host.sel
	var vals: Array = host.vals
	var cage: Array = host.p["cage"]
	var hint: Dictionary = host.hint
	var marks: Array = hint.get("marks", [])
	var target: int = hint.get("cell", -1)
	var wrong: Array = host.wrong_cells()
	var ink := _ink()
	draw_rect(Rect2(Vector2.ZERO, size), P.CELL)
	var sel_digit := int(vals[sel]) if sel >= 0 else 0
	_fills.resize(81)
	for i in 81:
		var rc := cell_rect(i)
		var fill := Color(0, 0, 0, 0)
		if i in wrong:
			fill = P.RED_TINT
		elif i == sel:
			fill = P.HILITE
		elif i == target:
			fill = P.HILITE
		elif i in marks:
			fill = P.HILITE_SOFT
		elif sel >= 0 and (R.row(i) == R.row(sel) or R.col(i) == R.col(sel) or R.box(i) == R.box(sel)):
			fill = P.VIOLET_TINT
		elif host.is_given(i):
			fill = P.PAPER_DEEP
		_fills[i] = fill
		if fill.a > 0.0:
			draw_rect(rc, fill)
	# Hairlines, then the heavier box lines and frame.
	var hair := Color(ink.r, ink.g, ink.b, 0.28)
	for k in range(1, 9):
		var w := 2.6 if k % 3 == 0 else 1.0
		var col := ink if k % 3 == 0 else hair
		draw_line(Vector2(k * s, 0), Vector2(k * s, size.y), col, w)
		draw_line(Vector2(0, k * s), Vector2(size.x, k * s), col, w)
	if host.p.has("links"):
		for i in 81:
			_draw_cell(i, s, vals, sel_digit, wrong)
		_draw_dots(s)
	else:
		_draw_cages(cage, s)
		for i in 81:
			_draw_cell(i, s, vals, sel_digit, wrong)
	draw_rect(Rect2(Vector2.ZERO, size).grow(-1.5), ink, false, 3.0)
	if target >= 0:
		var tr := cell_rect(target).grow(-1.0)
		draw_rect(tr, P.VIOLET_DEEP if not Display.high_contrast else ink, false, 4.0)
		draw_rect(tr.grow(-5.0), P.VIOLET if not Display.high_contrast else ink, false, 1.5)
	if sel >= 0:
		draw_rect(cell_rect(sel).grow(-1.5), P.VIOLET_DEEP if not Display.high_contrast else ink, false, 3.5)


func _draw_cell(i: int, s: float, vals: Array, sel_digit: int, wrong: Array) -> void:
	var rc := cell_rect(i)
	var d := int(vals[i])
	var anchor: bool = host.is_anchor(i)
	if d > 0:
		# Signs make the corner text longer, so numbers under it are a little smaller and lower.
		var tight: bool = anchor and host.p.has("ops")
		var size_px := int(s * (0.44 if tight else 0.56))
		var col: Color = P.RED if i in wrong else (P.INK if host.is_given(i) else P.VIOLET)
		if Display.high_contrast:
			col = Color("#000000") if i not in wrong else Color("#8A0F0A")
		var pos := rc.position + Vector2(s * (0.56 if tight else 0.5), s * (0.87 if tight else 0.82))
		var scale_pop := 1.0
		if i == _pop_cell and _pop_t < 1.0:
			scale_pop = 1.0 + 0.28 * sin(_pop_t * PI)
		var px := int(size_px * scale_pop)
		var w: float = host.f_num.get_string_size(str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(host.f_num, Vector2(pos.x - w / 2.0, pos.y), str(d), HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)
		if sel_digit > 0 and d == sel_digit and i != host.sel:
			draw_arc(rc.get_center() + (Vector2(s * 0.06, s * 0.21) if tight else Vector2(0, s * 0.06)), s * (0.22 if tight else 0.33), 0.0, TAU, 28, _ink(), 2.0, true)
		if i in wrong:
			draw_line(rc.position + Vector2(s * 0.14, s * 0.86), rc.position + Vector2(s * 0.86, s * 0.14), col, 2.6)
	else:
		var m: int = host.notes[i]
		if m != 0:
			_draw_notes(rc, m, anchor)
	if host.is_given(i):
		# A folded corner marks a starting number whatever is highlighted, also in High contrast.
		var at := rc.position + Vector2(2.0, 2.0)
		draw_colored_polygon(PackedVector2Array([at, at + Vector2(s * 0.2, 0), at + Vector2(0, s * 0.2)]), _ink())
	if anchor:
		_draw_sum(i, rc, s)


func _draw_notes(rc: Rect2, mask: int, anchor: bool) -> void:
	var s := rc.size.x
	var col := P.INK_SOFT if not Display.high_contrast else Color("#000000")
	for dgt in range(1, 10):
		if not (mask & (1 << (dgt - 1))):
			continue
		var cx := 0.0
		var cy := 0.0
		var px := 0
		if anchor:
			# Under the total: digits 1-5 on one row, 6-9 on the next.
			var row := 0 if dgt <= 5 else 1
			var idx := (dgt - 1) if dgt <= 5 else (dgt - 6)
			var slots := 5.0 if dgt <= 5 else 4.0
			cx = rc.position.x + s * (0.5 + (idx - (slots - 1.0) / 2.0) / 5.0)
			cy = rc.position.y + (s * (0.59 + 0.24 * row) if host.p.has("ops") else s * (0.50 + 0.25 * row))
			px = maxi(int(s * 0.27), 10)
		else:
			# Dots sit mid-border, so the notes nearest them (2, 4, 6, 8) move in.
			var gx := 1.0 / 3.0
			var gy := gx
			if host.p.has("links") and dgt % 2 == 0:
				gx = 0.24
				gy = 0.24
			cx = rc.position.x + s * (0.5 + ((dgt - 1) % 3 - 1) * gx)
			cy = rc.position.y + s * (0.5 + ((dgt - 1) / 3 - 1) * gy)
			px = maxi(int(s * 0.28), 10)
		var f: Font = host.f_ui_bold
		var w := f.get_string_size(str(dgt), HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
		draw_string(f, Vector2(cx - w / 2.0, cy + px * 0.36), str(dgt), HORIZONTAL_ALIGNMENT_LEFT, -1, px, col)


func _draw_sum(i: int, rc: Rect2, s: float) -> void:
	var total := M.corner(host.p, i)
	var px: int = 18 if Display.large_text else 16
	var f: Font = host.f_ui_bold
	var inset := _inset(s)
	# A long corner such as 378× shrinks to stay inside its own square.
	while px > 12 and f.get_string_size(total, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x > s - inset - 4.0:
		px -= 1
	var pos := rc.position + Vector2(inset + 2.0, inset + 1.0 + f.get_ascent(px) * 0.86)
	var w := f.get_string_size(total, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	# A paper chip under the total keeps the dashed line from running through it.
	var fill := P.CELL
	var back: Color = _fills[i] if _fills.size() == 81 and (_fills[i] as Color).a > 0.0 else fill
	draw_rect(Rect2(rc.position + Vector2(inset - 0.5, inset - 1.0), Vector2(w + 4.0, px * 0.98 + 2.0)), back)
	draw_string(f, pos, total, HORIZONTAL_ALIGNMENT_LEFT, -1, px, _ink())


## White dots are open circles and black dots are filled, so they differ without colour.
func _draw_dots(s: float) -> void:
	var radius := maxf(5.0, s * 0.135)
	var ink := _ink()
	for i in 81:
		for link in host.p["links"][i]:
			if link[0] < i or link[1] == C.GAP:
				continue
			var at := (cell_rect(i).get_center() + cell_rect(link[0]).get_center()) / 2.0
			draw_circle(at, radius + 1.5, P.CELL, true, -1.0, true)
			if link[1] == C.BLACK:
				draw_circle(at, radius, ink, true, -1.0, true)
			else:
				draw_arc(at, radius - 1.0, 0.0, TAU, 24, ink, 2.0, true)


func _inset(s: float) -> float:
	return maxf(3.0, s * 0.09)


func _draw_cages(cage: Array, s: float) -> void:
	var inset := _inset(s)
	var col := P.VIOLET if not Display.high_contrast else _ink()
	var wdt := 1.7
	for i in 81:
		var r := i / 9
		var c := i % 9
		var rc := cell_rect(i)
		var k: int = cage[i]
		# top, bottom, left, right: (dr, dc) outward; tangents for the two line ends.
		for side in [[-1, 0, 0, -1, 0, 1], [1, 0, 0, -1, 0, 1], [0, -1, -1, 0, 1, 0], [0, 1, -1, 0, 1, 0]]:
			var dr: int = side[0]
			var dc: int = side[1]
			var nr := r + dr
			var nc := c + dc
			if nr >= 0 and nr < 9 and nc >= 0 and nc < 9 and int(cage[nr * 9 + nc]) == k:
				continue
			var ends: Array = []
			for t in [[side[2], side[3]], [side[4], side[5]]]:
				var tr: int = t[0]
				var tc: int = t[1]
				var lr := r + tr
				var lc := c + tc
				var same_along := lr >= 0 and lr < 9 and lc >= 0 and lc < 9 and int(cage[lr * 9 + lc]) == k
				var off := inset
				if same_along:
					var xr := lr + dr
					var xc := lc + dc
					var diag_same := xr >= 0 and xr < 9 and xc >= 0 and xc < 9 and int(cage[xr * 9 + xc]) == k
					off = -inset if diag_same else 0.0
				ends.append(off)
			var a := Vector2.ZERO
			var b := Vector2.ZERO
			if dr != 0:
				var y := rc.position.y + (inset if dr < 0 else s - inset)
				a = Vector2(rc.position.x + (ends[0] if true else 0.0), y)
				b = Vector2(rc.position.x + s - ends[1], y)
			else:
				var x := rc.position.x + (inset if dc < 0 else s - inset)
				a = Vector2(x, rc.position.y + ends[0])
				b = Vector2(x, rc.position.y + s - ends[1])
			draw_dashed_line(a, b, col, wdt, 4.0, true)
