extends Control
## The board: twenty squares in the historical H shape, three columns and eight rows, with each
## side's waiting and finished trays in the two empty rows of its own column. It draws what it
## is told and reports which square or tray was touched; it knows no rules.

signal tapped(side: int, pos: int)

const Art = preload("res://scripts/art.gd")
const Display = preload("res://scripts/kit/display.gd")
const P = preload("res://scripts/palette.gd")
const I18n = preload("res://scripts/i18n.gd")
const Words = preload("res://scripts/words.gd")

const WAITING := 0
const OFF := 15
const STEP_S := 0.11
const FLY_S := 0.34
const BLOOM_S := 1.5

## Positions of each side's pieces, as the engine gives them.
var pieces: Array = [[0, 0, 0, 0, 0, 0, 0], [0, 0, 0, 0, 0, 0, 0]]
## Side to move, and what it may do: path positions it can move from, the chosen one, and where
## the chosen piece would land.
var turn := 0
var movable: Array = []
var chosen := -1
var target := -1
var safe_middle := true
var level := 1
## The computer's moves since the person last threw, as [from, to]: framed on the board.
var trail: Array = []
## A rosette opening right now ({side, pos}), and how far.
var bloom_at := {}
var bloom := 0.0

var _cells := {}
var _counts := {}
var _s := 48.0
var _origin := Vector2.ZERO
var _fly := {}
var _bloom_clock := -1.0


func _ready() -> void:
	mouse_filter = Control.MOUSE_FILTER_PASS
	set_process(false)
	for side in 2:
		for pos in [WAITING, 1, 2, 3, 4, 13, 14, OFF]:
			_cell(side, pos)
	for pos in range(5, 13):
		_cell(-1, pos)
	for side in 2:
		for pos in [WAITING, OFF]:
			var l := Label.new()
			l.mouse_filter = Control.MOUSE_FILTER_IGNORE
			l.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
			l.vertical_alignment = VERTICAL_ALIGNMENT_CENTER
			l.add_theme_font_override("font", P.number_font())
			l.add_theme_font_size_override("font_size", 20)
			l.add_theme_color_override("font_color", P.SHELL)
			l.auto_translate_mode = Node.AUTO_TRANSLATE_MODE_DISABLED
			add_child(l)
			_counts["%d:%d" % [side, pos]] = l
	resized.connect(_place)
	_place()


func key_of(side: int, pos: int) -> String:
	return "m:%d" % pos if pos >= 5 and pos <= 12 else "%d:%d" % [side, pos]


## The button over a square or tray (tests and the coach point at it).
func cell(side: int, pos: int) -> Button:
	return _cells[key_of(side, pos)]


func _cell(side: int, pos: int) -> void:
	var b := Button.new()
	b.name = "Cell_%s" % key_of(side, pos).replace(":", "_")
	b.flat = true
	b.focus_mode = Control.FOCUS_ALL
	var none := StyleBoxEmpty.new()
	for state in ["normal", "hover", "pressed", "disabled", "hover_pressed"]:
		b.add_theme_stylebox_override(state, none)
	var ring := StyleBoxFlat.new()
	ring.draw_center = false
	ring.border_color = P.SHELL
	ring.set_border_width_all(3)
	ring.set_corner_radius_all(8)
	b.add_theme_stylebox_override("focus", ring)
	b.pressed.connect(func() -> void: tapped.emit(side, pos))
	add_child(b)
	_cells[key_of(side, pos)] = b


## Column and row of a position on `side`'s path.
static func grid_of(side: int, pos: int) -> Vector2i:
	var column := side * 2
	if pos >= 5 and pos <= 12:
		return Vector2i(1, 12 - pos)
	if pos >= 1 and pos <= 4:
		return Vector2i(column, pos + 3)
	if pos == 13:
		return Vector2i(column, 0)
	if pos == 14:
		return Vector2i(column, 1)
	if pos == WAITING:
		return Vector2i(column, 3)
	return Vector2i(column, 2)


func rect_of(side: int, pos: int) -> Rect2:
	var g := grid_of(side, pos)
	var gap := maxf(3.0, _s * 0.065)
	return Rect2(_origin + Vector2(g.x, g.y) * _s, Vector2(_s, _s)).grow(-gap / 2.0)


func square_size() -> float:
	return _s


func _place() -> void:
	_s = floorf(maxf(1.0, minf((size.x - 10.0) / 3.0, (size.y - 6.0) / 8.0)))
	_origin = ((size - Vector2(_s * 3.0, _s * 8.0)) / 2.0).floor()
	for side in [-1, 0, 1]:
		var positions: Array = range(5, 13) if side < 0 else [WAITING, 1, 2, 3, 4, 13, 14, OFF]
		for pos: int in positions:
			var b: Button = _cells.get(key_of(side, pos))
			if b == null:
				continue
			# The whole square of the grid answers a touch, the painted gap included.
			var g := grid_of(maxi(side, 0), pos)
			b.position = _origin + Vector2(g.x, g.y) * _s
			b.size = Vector2(_s, _s)
	for key: String in _counts:
		var parts := key.split(":")
		var r := rect_of(int(parts[0]), int(parts[1]))
		var l: Label = _counts[key]
		l.position = r.position + Vector2(r.size.x * 0.52, r.size.y * 0.16)
		l.size = Vector2(r.size.x * 0.46, r.size.y * 0.68)
	queue_redraw()


## Shows a position. Nothing here moves pieces; see fly().
func show_state(next: Array, side: int, can: Array, from: int, to: int, safe: bool, computer: int) -> void:
	pieces = next.duplicate(true)
	turn = side
	movable = can.duplicate()
	chosen = from
	target = to
	safe_middle = safe
	level = computer
	for s in 2:
		for pos in [WAITING, OFF]:
			var l: Label = _counts["%d:%d" % [s, pos]]
			l.text = str(_count(s, pos))
	_name_cells()
	queue_redraw()


func _count(side: int, pos: int) -> int:
	var n := 0
	for p in (pieces[side] as Array):
		if int(p) == pos:
			n += 1
	return n


func _name_cells() -> void:
	for pos in range(5, 13):
		var who := I18n.t("Empty")
		for s in 2:
			if _count(s, pos) > 0:
				who = Words.side_name(s, level)
		_cells["m:%d" % pos].accessibility_name = I18n.t("Square %d: %s") % [pos, who]
	for s in 2:
		for pos in [1, 2, 3, 4, 13, 14]:
			var who := Words.side_name(s, level) if _count(s, pos) > 0 else I18n.t("Empty")
			_cells["%d:%d" % [s, pos]].accessibility_name = I18n.t("Square %d: %s") % [pos, who]
		_cells["%d:%d" % [s, WAITING]].accessibility_name = I18n.t("%s waiting: %d") % [Words.side_name(s, level), _count(s, WAITING)]
		_cells["%d:%d" % [s, OFF]].accessibility_name = I18n.t("%s home: %d") % [Words.side_name(s, level), _count(s, OFF)]


# --- motion ---------------------------------------------------------------------------------

## Carries one piece of `side` from `from` to `to` square by square, then any piece it
## captured back to its tray. The position shown is already the new one.
func fly(side: int, from: int, to: int, captured_side: int = -1) -> void:
	var path: Array = []
	for pos in range(from, to + 1):
		path.append(rect_of(side, pos).get_center())
	if path.size() < 2:
		return
	_fly = {"side": side, "to": to, "path": path, "t": 0.0, "length": STEP_S * (path.size() - 1),
		"victim": captured_side, "at": to}
	set_process(true)
	queue_redraw()


func open_rosette(side: int, pos: int, animate: bool) -> void:
	bloom_at = {"side": side, "pos": pos}
	if animate:
		_bloom_clock = 0.0
		bloom = 0.0
		set_process(true)
	else:
		_bloom_clock = -1.0
		bloom = 1.0
	queue_redraw()


func settle() -> void:
	_fly = {}
	bloom = 0.0
	bloom_at = {}
	_bloom_clock = -1.0
	set_process(false)
	queue_redraw()


func moving() -> bool:
	return not _fly.is_empty()


func _process(delta: float) -> void:
	if not _fly.is_empty():
		_fly["t"] = float(_fly["t"]) + delta
		var total := float(_fly["length"]) + (FLY_S if int(_fly["victim"]) >= 0 else 0.0)
		if float(_fly["t"]) >= total:
			_fly = {}
	if _bloom_clock >= 0.0:
		_bloom_clock += delta
		var t := _bloom_clock / BLOOM_S
		bloom = clampf(t * 4.0, 0.0, 1.0) if t < 0.65 else clampf((1.0 - t) / 0.35, 0.0, 1.0)
		if t >= 1.0:
			_bloom_clock = -1.0
			bloom = 0.0
			bloom_at = {}
	if _fly.is_empty() and _bloom_clock < 0.0:
		set_process(false)
	queue_redraw()


# --- drawing --------------------------------------------------------------------------------

func _draw() -> void:
	_draw_bed()
	for s in 2:
		_draw_tray(s, WAITING)
		_draw_tray(s, OFF)
	var squares: Array = []
	for pos in range(5, 13):
		squares.append([-1, pos])
	for s in 2:
		for pos in [1, 2, 3, 4, 13, 14]:
			squares.append([s, pos])
	for q: Array in squares:
		var side: int = q[0]
		var pos: int = q[1]
		var r := rect_of(maxi(side, 0), pos)
		var open := 0.0
		if not bloom_at.is_empty() and key_of(int(bloom_at["side"]), int(bloom_at["pos"])) == key_of(maxi(side, 0), pos):
			open = bloom
		Art.square(self, r, Art.MOTIFS[pos], pos * 7 + side + 1, open, Display.high_contrast)
		if pos == 8 and safe_middle:
			Art.safe_ring(self, r.get_center(), r.size.x)
	_draw_way()
	_draw_pieces(squares)
	_draw_trail()
	_draw_marks()
	_draw_flight()
	if not bloom_at.is_empty() and _fly.is_empty():
		Art.bloom(self, rect_of(int(bloom_at["side"]), int(bloom_at["pos"])).get_center(), _s, bloom)


func _draw_bed() -> void:
	var box := StyleBoxFlat.new()
	box.bg_color = P.BED
	box.set_corner_radius_all(int(_s * 0.16))
	box.anti_aliasing = true
	box.shadow_color = Color(0, 0, 0, 0.5)
	box.shadow_size = int(_s * 0.14)
	var pad := maxf(3.0, _s * 0.07)
	var at := func(col: float, row: float, w: float, h: float) -> Rect2:
		return Rect2(_origin + Vector2(col, row) * _s, Vector2(w, h) * _s).grow(pad)
	var pieces_of_h := [at.call(1.0, 0.0, 1.0, 8.0), at.call(0.0, 4.0, 3.0, 4.0), at.call(0.0, 0.0, 3.0, 2.0)]
	for r: Rect2 in pieces_of_h:
		draw_style_box(box, r)
	box.shadow_size = 0
	for r: Rect2 in pieces_of_h:
		draw_style_box(box, r)
	# A fine shell line follows the outside of the H.
	var l := _origin.x - pad * 0.5
	var t := _origin.y - pad * 0.5
	var a := _origin.x + _s - pad * 0.5
	var b := _origin.x + 2.0 * _s + pad * 0.5
	var r2 := _origin.x + 3.0 * _s + pad * 0.5
	var two := _origin.y + 2.0 * _s + pad * 0.5
	var four := _origin.y + 4.0 * _s - pad * 0.5
	var end := _origin.y + 8.0 * _s + pad * 0.5
	draw_polyline(PackedVector2Array([Vector2(l, t), Vector2(r2, t), Vector2(r2, two), Vector2(b, two),
		Vector2(b, four), Vector2(r2, four), Vector2(r2, end), Vector2(l, end), Vector2(l, four), Vector2(a, four),
		Vector2(a, two), Vector2(l, two), Vector2(l, t)]), Color(P.SHELL, 0.55), 1.2, true)


func _draw_tray(side: int, pos: int) -> void:
	var r := rect_of(side, pos).grow(-_s * 0.02)
	var live := side == turn and pos == WAITING and movable.has(WAITING)
	var box := StyleBoxFlat.new()
	box.bg_color = Color("#191D2C")
	box.set_corner_radius_all(int(_s * 0.16))
	box.anti_aliasing = true
	box.border_color = P.PANEL_EDGE
	box.set_border_width_all(1)
	draw_style_box(box, r)
	var centre := r.position + Vector2(r.size.x * 0.35, r.size.y * 0.39)
	var rad := r.size.x * 0.22
	var count := _count(side, pos)
	# A piece still on its way (borne off, or sent back by a capture) is not in the tray yet.
	if not _fly.is_empty():
		if pos == OFF and int(_fly["side"]) == side and int(_fly["to"]) == OFF:
			count -= 1
		if pos == WAITING and int(_fly["victim"]) == side:
			count -= 1
	if count > 0:
		if count > 2:
			Art.piece(self, centre + Vector2(0, rad * 0.30), rad, side)
		if count > 1:
			Art.piece(self, centre + Vector2(0, rad * 0.15), rad, side)
		Art.piece(self, centre, rad, side)
	else:
		draw_arc(centre, rad, 0.0, TAU, 32, Color(P.SHELL_SOFT, 0.45), 1.5, true)
	var mark := Vector2.ZERO
	if pos == WAITING:
		# An arrow pointing on to the board.
		var tip := Vector2(r.position.x + r.size.x * 0.35, r.end.y - r.size.y * 0.05)
		draw_polyline(PackedVector2Array([tip + Vector2(-7, -7), tip, tip + Vector2(7, -7)]), P.SHELL, 2.6, true)
	else:
		# A small check: these pieces are home.
		mark = Vector2(r.position.x + r.size.x * 0.35, r.end.y - r.size.y * 0.11)
		draw_polyline(PackedVector2Array([mark + Vector2(-6, -1), mark + Vector2(-2, 4), mark + Vector2(6, -5)]), P.GOLD, 2.4, true)
	if live:
		Art.ring(self, centre, rad * 1.24, 3.0 if chosen != WAITING else 4.5)


func _draw_pieces(squares: Array) -> void:
	for q: Array in squares:
		var pos: int = q[1]
		for s in 2:
			if int(q[0]) >= 0 and int(q[0]) != s:
				continue
			var count := _count(s, pos)
			if not _fly.is_empty() and int(_fly["side"]) == s and int(_fly["to"]) == pos:
				count -= 1
			if count <= 0:
				continue
			var c := rect_of(s, pos).get_center()
			var lifted := s == turn and chosen == pos and pos != WAITING
			# A dark bed under the disc keeps the square's inlay from looking like part of it.
			draw_circle(c + Vector2(0, _s * 0.015), _s * 0.40, Color(P.BED, 0.62), true, -1.0, true)
			Art.piece(self, c, _s * 0.335, s, _s * 0.09 if lifted else 0.0)


func _draw_marks() -> void:
	var side := turn
	for from: int in movable:
		if from == WAITING:
			continue
		var c := rect_of(side, from).get_center()
		# The chosen piece keeps a heavy ring; once one is chosen, the others' rings thin out.
		if chosen == from:
			Art.ring(self, c - Vector2(0, _s * 0.09), _s * 0.43, maxf(4.5, _s * 0.085), P.GOLD)
		elif chosen >= 0:
			Art.ring(self, c, _s * 0.38, 1.8, Color(P.GOLD, 0.75))
		else:
			Art.ring(self, c, _s * 0.40, 2.8, P.GOLD)
	if target >= 0 and chosen >= 0:
		var c := rect_of(side, target).get_center()
		if target == OFF:
			c = rect_of(side, OFF).position + rect_of(side, OFF).size * Vector2(0.34, 0.47)
		var other := 1 - side
		var landing_on := target >= 5 and target <= 12 and _count(other, target) > 0
		var r := _s * (0.24 if target == OFF else 0.335)
		if landing_on:
			# The rival stays in sight with a red cross; the ghost hovers up and to the left.
			var above := c - Vector2(_s * 0.24, _s * 0.32)
			Art.piece(self, above, _s * 0.27, side, 0.0, 0.75)
			Art.dashes(self, above, _s * 0.34, 2.6)
			var k := _s * 0.12
			var x := c + Vector2(_s * 0.25, _s * 0.25)
			draw_circle(x, k * 1.55, P.SHELL, true, -1.0, true)
			draw_circle(x, k * 1.30, P.CARNELIAN, true, -1.0, true)
			draw_line(x - Vector2(k, k) * 0.7, x + Vector2(k, k) * 0.7, P.SHELL, 2.6, true)
			draw_line(x + Vector2(-k, k) * 0.7, x + Vector2(k, -k) * 0.7, P.SHELL, 2.6, true)
		else:
			Art.piece(self, c, r, side, 0.0, 0.55)
			Art.dashes(self, c, r + _s * 0.075, 2.6)


## Where the computer's piece came from (a broken frame) and where it went (a whole one).
func _draw_trail() -> void:
	for step: Array in trail:
		for k in 2:
			var pos: int = step[k]
			var r := rect_of(1, pos).grow(maxf(1.0, _s * 0.025))
			var width := maxf(2.5, _s * 0.055)
			if k == 1:
				_frame(r, width, false)
			else:
				_frame(r, width, true)


func _frame(r: Rect2, width: float, broken: bool) -> void:
	var corners := [r.position, Vector2(r.end.x, r.position.y), r.end, Vector2(r.position.x, r.end.y)]
	for i in 4:
		var a: Vector2 = corners[i]
		var b: Vector2 = corners[(i + 1) % 4]
		if broken:
			for k in 3:
				var from := a.lerp(b, (k * 2 + 0.5) / 6.0)
				var to := a.lerp(b, (k * 2 + 1.5) / 6.0)
				draw_line(from, to, Color(0, 0, 0, 0.7), width + 2.0, true)
				draw_line(from, to, P.CARNELIAN_SOFT, width, true)
		else:
			draw_line(a, b, Color(0, 0, 0, 0.7), width + 2.0, true)
			draw_line(a, b, P.CARNELIAN_SOFT, width, true)


## Small dots along the way the chosen piece will go, from it to where it lands: drawn under
## the pieces, on a dim track that keeps them apart from the squares' own ornament.
func _draw_way() -> void:
	if chosen < 0 or target < 0:
		return
	var points: Array = []
	for pos in range(chosen, target + 1):
		var r := rect_of(turn, pos)
		points.append(r.position + r.size * Vector2(0.35, 0.39) if pos == WAITING or pos == OFF else r.get_center())
	var length := 0.0
	for i in points.size() - 1:
		length += (points[i] as Vector2).distance_to(points[i + 1])
	var clear := _s * 0.38
	var track := PackedVector2Array([_along(points, clear)])
	var reached := 0.0
	for i in range(1, points.size() - 1):
		reached += (points[i - 1] as Vector2).distance_to(points[i])
		if reached > clear and reached < length - clear:
			track.append(points[i])
	track.append(_along(points, maxf(clear, length - clear)))
	draw_polyline(track, Color(P.BED, 0.7), _s * 0.19, true)
	var step := _s * 0.25
	var count := maxi(1, int((length - 2.0 * clear) / step) + 1)
	var first := length / 2.0 - step * (count - 1) / 2.0
	for k in count:
		draw_circle(_along(points, first + k * step), maxf(3.0, _s * 0.07), P.GOLD, true, -1.0, true)


## The point `far` along the broken line through `points`.
static func _along(points: Array, far: float) -> Vector2:
	var left := far
	for i in points.size() - 1:
		var part := (points[i] as Vector2).distance_to(points[i + 1])
		if left <= part:
			return (points[i] as Vector2).lerp(points[i + 1], left / part)
		left -= part
	return points[-1]


func _draw_flight() -> void:
	if _fly.is_empty():
		return
	var path: Array = _fly["path"]
	var t: float = _fly["t"]
	var length: float = _fly["length"]
	var side: int = _fly["side"]
	if t < length:
		var f := clampf(t / STEP_S, 0.0, path.size() - 1.001)
		var i := int(f)
		var u := f - i
		var at: Vector2 = (path[i] as Vector2).lerp(path[i + 1], u)
		Art.piece(self, at, _s * 0.335, side, sin(u * PI) * _s * 0.22)
		if int(_fly["victim"]) >= 0:
			Art.piece(self, rect_of(side, int(_fly["at"])).get_center(), _s * 0.335, int(_fly["victim"]))
		return
	Art.piece(self, path[-1], _s * 0.335, side)
	var victim: int = _fly["victim"]
	if victim < 0:
		return
	# The captured piece flips over on its way back to its waiting tray.
	var u := clampf((t - length) / FLY_S, 0.0, 1.0)
	var from: Vector2 = path[-1]
	var home := rect_of(victim, WAITING).get_center()
	var at := from.lerp(home, u) - Vector2(0, sin(u * PI) * _s * 0.7)
	draw_set_transform(at, 0.0, Vector2(maxf(0.08, absf(cos(u * PI * 2.0))), 1.0))
	Art.piece(self, Vector2.ZERO, _s * 0.335, victim)
	draw_set_transform(Vector2.ZERO)
