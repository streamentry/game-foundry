extends Control
## The Kalah board: a driftwood panel with two rows of six sand pits and a store at
## each end. Pits are Buttons (they emit pit_pressed); stores are display only.
## Presentation only: it draws the `shown` counts it is given and never decides a move.
## Layout: wide boards show one row per side; narrow boards (under 700 px) stand the
## pits in two columns, each pit at least 64 px.
signal pit_pressed(pit: int)

const P = preload("res://scripts/palette.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Display = preload("res://scripts/kit/display.gd")

const PAD := 6.0
const PAD_V := 26.0
const TOP_MARGIN_V := 8.0
const GUT := 30.0
const COL_GAP := 14.0
const STORE_BAR := 40.0
const MIN_CELL_V := 64.0
const MAX_CELL_V := 84.0
## Below this width the board stands in two columns (portrait phones).
const VERT_BELOW := 700.0
const GAP_P := 3.0
const GAP_V := 12.0
const GAP_S := 3.0
const STORE_W := 28.0
const MIN_CELL := 40.0
const MAX_CELL := 64.0
const COUNT_PX := 20
const STORE_PX := 20
const MAX_STONES_DRAWN := 20
const TOP_PITS := [12, 11, 10, 9, 8, 7]
const BOTTOM_PITS := [0, 1, 2, 3, 4, 5]
const STORES := [13, 6]

var shown: Array = []
var pits: Dictionary = {}
var stores: Dictionary = {}
var rects: Dictionary = {}
var cell: float = 48.0
var vertical := false
var playable_side := 0
var preview_pit := -1
var preview_path: Array = []
var hint_pit := -1
var hint_path: Array = []
var last_from := -1
var last_to := -1
var capture_pits: Array = []
var names := {"you": "Your", "them": "Opponent"}
var f_count: Font
var f_store: Font
var wood_tex: Texture2D
var overlay: Control
var _wood := StyleBoxFlat.new()


func _init() -> void:
	shown = []
	for i in range(14):
		shown.append(0)


## Builds the pit buttons, store displays and the overlay. Call once.
func setup(font_count: Font, font_store: Font, grain: Texture2D) -> void:
	f_count = font_count
	f_store = font_store
	wood_tex = grain
	_wood.bg_color = P.DRIFTWOOD
	_wood.border_color = P.DRIFTWOOD_EDGE
	_wood.set_border_width_all(2)
	_wood.set_corner_radius_all(22)
	_wood.anti_aliasing = true
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	for p in TOP_PITS + BOTTOM_PITS:
		var btn := _make_pit(p)
		pits[p] = btn
		add_child(btn)
	for s in STORES:
		var store := Control.new()
		store.mouse_filter = Control.MOUSE_FILTER_IGNORE
		store.draw.connect(_draw_store.bind(store, s))
		stores[s] = store
		add_child(store)
	overlay = Control.new()
	overlay.mouse_filter = Control.MOUSE_FILTER_IGNORE
	overlay.draw.connect(_draw_overlay)
	add_child(overlay)
	resized.connect(layout)
	draw.connect(_draw_wood)
	layout()


func _make_pit(p: int) -> Button:
	var btn := Button.new()
	btn.text = ""
	btn.focus_mode = Control.FOCUS_ALL
	btn.clip_contents = false
	var empty := StyleBoxEmpty.new()
	for k in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		btn.add_theme_stylebox_override(k, empty)
	btn.add_theme_stylebox_override("focus", Look.focus_ring(P.SUN, 24))
	btn.add_theme_font_size_override("font_size", COUNT_PX)
	btn.custom_minimum_size = Vector2(MIN_CELL, MIN_CELL)
	btn.draw.connect(_draw_pit.bind(btn, p))
	btn.mouse_entered.connect(btn.queue_redraw)
	btn.mouse_exited.connect(btn.queue_redraw)
	btn.pressed.connect(_on_pit.bind(p))
	return btn


func _on_pit(p: int) -> void:
	pit_pressed.emit(p)


## Places every pit and store. Wide boards use one row per side with stores at the
## ends; narrow boards stand in two columns with the sowing ring running up the right
## (pits 0-5, then the store at the top) and down the left (pits 7-12, then the store at
## the bottom). Counts sit beside each pit, never on its stones.
func layout() -> void:
	var w := size.x
	vertical = w < VERT_BELOW
	if vertical:
		_layout_vertical(w)
	else:
		_layout_horizontal(w)
	for p in pits:
		(pits[p] as Button).position = (rects[p] as Rect2).position
		(pits[p] as Button).size = (rects[p] as Rect2).size
	for s in stores:
		(stores[s] as Control).position = (rects[s] as Rect2).position
		(stores[s] as Control).size = (rects[s] as Rect2).size
	overlay.position = Vector2.ZERO
	overlay.size = size
	_refresh()


func _layout_horizontal(w: float) -> void:
	cell = clampf(floorf((w - 2.0 * PAD - 2.0 * STORE_W - 2.0 * GAP_S - 5.0 * GAP_P) / 6.0), MIN_CELL, MAX_CELL)
	var h := 2.0 * PAD_V + 2.0 * cell + GAP_V
	custom_minimum_size.y = h
	var x0 := PAD + STORE_W + GAP_S
	for i in range(6):
		rects[TOP_PITS[i]] = Rect2(x0 + i * (cell + GAP_P), PAD_V, cell, cell)
		rects[BOTTOM_PITS[i]] = Rect2(x0 + i * (cell + GAP_P), PAD_V + cell + GAP_V, cell, cell)
	rects[13] = Rect2(PAD, 8.0, STORE_W, h - 16.0)
	rects[6] = Rect2(w - PAD - STORE_W, 8.0, STORE_W, h - 16.0)


func _layout_vertical(w: float) -> void:
	var min_h := 2.0 * TOP_MARGIN_V + 2.0 * STORE_BAR + 2.0 * GAP_V + 6.0 * MIN_CELL_V + 5.0 * GAP_P
	custom_minimum_size.y = min_h
	var h := maxf(size.y, min_h)
	var room_h := h - 2.0 * TOP_MARGIN_V - 2.0 * STORE_BAR - 2.0 * GAP_V
	var cw := floorf((w - 2.0 * PAD - 2.0 * GUT - COL_GAP) / 2.0)
	var ch := floorf((room_h - 5.0 * GAP_P) / 6.0)
	cell = clampf(minf(cw, ch), MIN_CELL_V, MAX_CELL_V)
	var stack_w := 2.0 * cell + COL_GAP + 2.0 * GUT
	var ox := floorf((w - stack_w) / 2.0)
	var stack_h := 6.0 * cell + 5.0 * GAP_P
	var oy := TOP_MARGIN_V + STORE_BAR + GAP_V + floorf((room_h - stack_h) / 2.0)
	var xl := ox + GUT
	var xr := xl + cell + COL_GAP
	for i in range(6):
		rects[7 + i] = Rect2(xl, oy + i * (cell + GAP_P), cell, cell)
		rects[i] = Rect2(xr, oy + (5 - i) * (cell + GAP_P), cell, cell)
	rects[6] = Rect2(ox, TOP_MARGIN_V, stack_w, STORE_BAR)
	rects[13] = Rect2(ox, h - TOP_MARGIN_V - STORE_BAR, stack_w, STORE_BAR)


func pit_button(p: int) -> Button:
	return pits.get(p) as Button


func store_node(s: int) -> Control:
	return stores.get(s) as Control


func center_of(p: int) -> Vector2:
	var r: Rect2 = rects[p]
	return r.get_center()


## Counts to draw. Takes a copy; call refresh through set_state or this method.
func set_shown(values: Array) -> void:
	shown = values.duplicate()
	_refresh()


## Which side's pits may be pressed, and whether input is open at all.
func set_state(counts: Array, side: int, open: bool, them: String, you: String = "Your") -> void:
	shown = counts.duplicate()
	playable_side = side
	names = {"you": you, "them": them}
	for p in pits:
		var btn := pits[p] as Button
		var mine := _is_side_pit(p, side)
		btn.disabled = not (open and mine and int(shown[p]) > 0)
		btn.accessibility_name = _pit_name(p)
	for s in stores:
		(stores[s] as Control).accessibility_name = _store_name(s)
	_refresh()


func set_preview(pit: int, path: Array) -> void:
	preview_pit = pit
	preview_path = path.duplicate()
	overlay.queue_redraw()


func set_hint(pit: int, path: Array = []) -> void:
	hint_pit = pit
	hint_path = path.duplicate()
	overlay.queue_redraw()


## Where the computer last lifted (from) and ended (to), for the "where did they play" marks.
func set_last_move(from: int, to: int) -> void:
	last_from = from
	last_to = to
	for p in pits:
		(pits[p] as Button).accessibility_name = _pit_name(p)
	overlay.queue_redraw()


## Pits that a capture just touched, drawn with a double ring.
func set_capture(pit_list: Array) -> void:
	capture_pits = pit_list.duplicate()
	overlay.queue_redraw()


func _is_side_pit(p: int, side: int) -> bool:
	if side == 0:
		return p >= 0 and p <= 5
	return p >= 7 and p <= 12


## "Your pit 3, 5 stones" for the bottom row; "Ines's pit 3, 5 stones" for the top.
## Two-player mode names the bottom row "Player 1's pit 3" through names["you"].
func _pit_name(p: int) -> String:
	var n := _count_of(p)
	var word := "stone" if n == 1 else "stones"
	if p <= 5:
		return "%s pit %d, %d %s" % [names["you"], p + 1, n, word]
	var text := "%s pit %d, %d %s" % [_their(), p - 6, n, word]
	if p == last_from:
		text += ", last lifted by %s" % names["them"]
	return text


func _store_name(s: int) -> String:
	var n := _count_of(s)
	var word := "stone" if n == 1 else "stones"
	if s == 6:
		return "%s store, %d %s" % [names["you"], n, word]
	return "%s store, %d %s" % [_their(), n, word]


## The opponent's possessive, e.g. "Ines's".
func _their() -> String:
	return "%s's" % names["them"]


func _count_of(p: int) -> int:
	return int(shown[p]) if p >= 0 and p < shown.size() else 0


func _refresh() -> void:
	for p in pits:
		(pits[p] as Button).queue_redraw()
	for s in stores:
		(stores[s] as Control).queue_redraw()
	overlay.queue_redraw()
	queue_redraw()


func _count_px() -> int:
	return int(round(COUNT_PX * (1.25 if Display.large_text else 1.0)))


func _store_px() -> int:
	return int(round(STORE_PX * (1.25 if Display.large_text else 1.0)))


# ── drawing ──────────────────────────────────────────────────────────────────
func _draw_wood() -> void:
	draw_style_box(_wood, Rect2(Vector2.ZERO, size))
	if wood_tex != null:
		draw_texture_rect(wood_tex, Rect2(Vector2(4, 4), size - Vector2(8, 8)), true)


func _draw_pit(btn: Button, p: int) -> void:
	var s := btn.size
	var r := minf(s.x, s.y) * 0.5 - 2.0
	var c := s * 0.5
	btn.draw_circle(c, r + 2.0, P.SAND_EDGE)
	btn.draw_circle(c, r, P.SAND)
	btn.draw_arc(c, r * 0.9, 0.0, TAU, 48, P.HOLE_SHADE, 3.0)
	var mine := _is_side_pit(p, playable_side)
	if mine and not btn.disabled:
		btn.draw_arc(c, r + 1.0, 0.0, TAU, 48, P.SHELL, 2.0)
	if btn.is_hovered() and not btn.disabled:
		btn.draw_circle(c, r, Color(1, 1, 1, 0.14))
	var n := int(shown[p])
	_draw_stones(btn, c, r, n, p)
	if btn.disabled and n == 0:
		btn.draw_circle(c, r, Color(0.1, 0.05, 0.02, 0.10))


## Stones sit in the lower half of the well; the count sits above them. Up to 12 are
## laid out in a golden-angle scatter, then extra stones pile over them as a heap.
func _draw_stones(canvas: CanvasItem, c: Vector2, r: float, n: int, seed_index: int) -> void:
	var drawn := mini(n, MAX_STONES_DRAWN)
	var radius := clampf(r * 0.2, 3.0, 6.0)
	for k in range(drawn):
		var slot := k % 12
		var t := (float(slot) + 0.5) / 12.0
		var rad := r * 0.66 * sqrt(t)
		if k >= 12:
			rad *= 0.5
		var ang := PI * fposmod(float(slot) * 0.618034 + 0.07, 1.0) * 0.96 + PI * 0.02
		var pos := c + Vector2(cos(ang), sin(ang) * 0.9) * rad
		pos.y += r * 0.12
		_draw_glass(canvas, pos, radius, _tint_of(seed_index, k))


func _tint_of(p: int, k: int) -> int:
	return (p * 7 + k * 3) % P.GLASS.size()


func _draw_glass(canvas: CanvasItem, pos: Vector2, radius: float, tint: int) -> void:
	canvas.draw_circle(pos, radius + 0.8, Color(0.1, 0.06, 0.03, 0.25))
	canvas.draw_circle(pos, radius, P.GLASS[tint])
	canvas.draw_circle(pos + Vector2(-radius * 0.3, -radius * 0.32), radius * 0.36, Color(1, 1, 1, 0.55))


func _draw_store(store: Control, s: int) -> void:
	var sz := store.size
	var sb := StyleBoxFlat.new()
	sb.bg_color = P.SAND
	sb.border_color = P.SAND_EDGE
	sb.set_border_width_all(2)
	sb.set_corner_radius_all(14)
	store.draw_style_box(sb, Rect2(Vector2.ZERO, sz))
	var n := int(shown[s])
	var px := _store_px()
	var drawn := mini(n, MAX_STONES_DRAWN)
	if vertical:
		# Count at the left, stones in a row to its right.
		var who: String = names["you"] if s == 6 else _their()
		var label := "%s store %d" % [who, n]
		store.draw_string(f_store, Vector2(12, sz.y * 0.5 + px * 0.35), label, HORIZONTAL_ALIGNMENT_LEFT, -1, px, P.BARK)
		# Stones start after the label so a long name ("Player 1's store") never sits under glass.
		var x0 := maxf(sz.x * 0.7, 12.0 + f_store.get_string_size(label, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x + 10.0)
		var room := sz.x - 8.0 - x0
		if room < 8.0:
			return
		var spacing := minf(10.0, room / float(maxi(drawn, 1)))
		for k in range(drawn):
			var pos := Vector2(x0 + (float(k) + 0.5) * spacing, sz.y * 0.5)
			_draw_glass(store, pos, 3.6, _tint_of(s, k))
		return
	store.draw_string(f_store, Vector2(0, px + 6), str(n), HORIZONTAL_ALIGNMENT_CENTER, sz.x, px, P.BARK)
	for k in range(drawn):
		var col := k % 2
		var row := k / 2
		var pos := Vector2(sz.x * 0.33 + col * sz.x * 0.34, sz.y - 14.0 - row * 9.0)
		if pos.y < px + 14.0:
			break
		_draw_glass(store, pos, 3.6, _tint_of(s, k))


## Pit counts, outside each well: above and below the rows when wide, in the outer
## gutters when narrow.
func _draw_counts() -> void:
	var px := _count_px()
	for p in pits:
		var r: Rect2 = rects[p]
		var txt := str(_count_of(p))
		if vertical:
			var cx := r.position.x - GUT * 0.5 if p >= 7 else r.end.x + GUT * 0.5
			var base := r.get_center().y + px * 0.35
			overlay.draw_string(f_count, Vector2(cx - GUT * 0.5, base), txt, HORIZONTAL_ALIGNMENT_CENTER, GUT, px, P.BARK)
		elif p >= 7:
			overlay.draw_string(f_count, Vector2(r.position.x, r.position.y - 6.0), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, P.BARK)
		else:
			overlay.draw_string(f_count, Vector2(r.position.x, r.end.y + 20.0), txt, HORIZONTAL_ALIGNMENT_CENTER, r.size.x, px, P.BARK)


func _draw_overlay() -> void:
	_draw_counts()
	if preview_pit >= 0 and rects.has(preview_pit):
		var c := center_of(preview_pit)
		var r: float = (rects[preview_pit] as Rect2).size.x * 0.5
		overlay.draw_arc(c, r + 4.0, 0.0, TAU, 48, P.SUN, 3.0)
		var prev := center_of(preview_pit)
		for p in preview_path:
			var to := center_of(int(p))
			overlay.draw_dashed_line(prev, to, P.SUN, 2.0, 5.0)
			overlay.draw_circle(to, 3.5, P.SUN)
			prev = to
	if hint_pit >= 0 and rects.has(hint_pit):
		var hc := center_of(hint_pit)
		var hr: float = (rects[hint_pit] as Rect2).size.x * 0.5
		overlay.draw_arc(hc, hr + 9.0, 0.0, TAU, 48, P.FOAM, 3.0)
		# Hollow rings and dashes in FOAM, unlike the preview's filled SUN dots.
		var hprev := hc
		for p in hint_path:
			var hto := center_of(int(p))
			overlay.draw_dashed_line(hprev, hto, P.FOAM, 2.0, 8.0)
			overlay.draw_arc(hto, 4.5, 0.0, TAU, 24, P.FOAM, 2.0)
			hprev = hto
	if last_from >= 0 and rects.has(last_from):
		_draw_lifted_ring(last_from)
	if last_to >= 0 and last_to != 6 and last_to != 13 and rects.has(last_to):
		_draw_landed_diamond(last_to)
	for cp in capture_pits:
		if rects.has(int(cp)):
			var cc := center_of(int(cp))
			var cr: float = (rects[int(cp)] as Rect2).size.x * 0.5
			# A sun ring edged in bark on both sides, so it reads on sand and driftwood.
			overlay.draw_arc(cc, cr + 2.5, 0.0, TAU, 48, P.BARK, 1.5)
			overlay.draw_arc(cc, cr + 5.0, 0.0, TAU, 48, P.SUN, 3.0)
			overlay.draw_arc(cc, cr + 7.5, 0.0, TAU, 48, P.BARK, 1.5)


## Notched FOAM ring: four short arcs with gaps, around the pit the computer lifted from.
func _draw_lifted_ring(p: int) -> void:
	var c := center_of(p)
	var rad: float = (rects[p] as Rect2).size.x * 0.5 + 5.0
	for i in range(4):
		var a0 := TAU * 0.25 * float(i) + PI / 12.0
		overlay.draw_arc(c, rad, a0, a0 + PI / 3.0, 16, P.FOAM, 2.5)


## Hollow bark diamond in the empty upper half of the well the computer's last stone
## reached (stones sit in the lower half; counts sit outside the well).
func _draw_landed_diamond(p: int) -> void:
	var r: float = (rects[p] as Rect2).size.x * 0.5
	var c := center_of(p) + Vector2(0, -r * 0.5)
	var h := 6.0
	var top := c + Vector2(0, -h)
	var right := c + Vector2(h, 0)
	var bottom := c + Vector2(0, h)
	var left := c + Vector2(-h, 0)
	overlay.draw_line(top, right, P.BARK, 2.5)
	overlay.draw_line(right, bottom, P.BARK, 2.5)
	overlay.draw_line(bottom, left, P.BARK, 2.5)
	overlay.draw_line(left, top, P.BARK, 2.5)


## The unit direction from a pit toward the board edge: up or down when wide, left or right when narrow.
func _outward(p: int) -> Vector2:
	if vertical:
		return Vector2.LEFT if p >= 7 else Vector2.RIGHT
	return Vector2.UP if p >= 7 else Vector2.DOWN
