extends Control
## The slate: three chalk squares, 24 points, the pebbles and every mark that says what is
## legal. Drawn in one pass, with a Point button per point on top. Reads the host's state and
## never changes it. See DESIGN.md › The board shows the rules.

const R = preload("res://scripts/rules.gd")
const Point = preload("res://scripts/point.gd")
const Display = preload("res://scripts/kit/display.gd")

signal tapped(point: int)

const PAD := 28.0  # room outside the outer square, so corner targets keep 44 pt
const TARGET := 44.0  # the smallest point target on a phone 360 pt wide or more
const SLIDE := 0.34
const HOLD := 0.36
const QUICK := 0.16

var host = null
var unit := 52.0
var centre := Vector2.ZERO
var points: Array = []
var marks := {"place": [], "movable": [], "targets": [], "take": [], "shield": [], "sel": -1}
var view: Array = []  # the board being shown while steps are played back; empty otherwise
var fx := {}  # the step in motion: {"kind", "a", "b", "side", "t"}
var seq: Tween = null


func setup(h) -> void:
	host = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	custom_minimum_size = Vector2(0, 6 * 44.0 + PAD * 2.0)
	for p in R.N:
		var b := Point.new()
		b.point = p
		b.name = "Point%d" % p
		b.pressed.connect(func() -> void: tapped.emit(p))
		add_child(b)
		points.append(b)
	resized.connect(_place)
	_place()


func at(p: int) -> Vector2:
	return centre + R.coord(p) * unit


func stone_r() -> float:
	return unit * 0.345


func _place() -> void:
	if size.x <= 0.0 or points.is_empty():
		return
	unit = clampf((minf(size.x, size.y) - PAD * 2.0) / 6.0, 24.0, 92.0)
	var span := unit * 6.0 + PAD * 2.0
	centre = Vector2(size.x / 2.0, span / 2.0 + maxf(0.0, size.y - span) * 0.5).floor()
	# With Larger text the points can sit closer than 44 pt; their targets then overlap by a few points.
	var side := minf(maxf(unit, TARGET if size.x >= 360.0 else 0.0), 64.0)
	for b in points:
		b.size = Vector2(side, side)
		b.position = at(b.point) - b.size / 2.0
		b.reach = minf(stone_r() + 6.0, side / 2.0 - 1.0)
	queue_redraw()


# ── what is legal now ───────────────────────────────────────────────────────
func refresh() -> void:
	var st: Dictionary = host.st
	marks = {"place": [], "movable": [], "targets": [], "take": [], "shield": [], "sel": -1}
	if host.my_turn():
		if st["taking"]:
			marks["take"] = R.can_take(st)
			marks["shield"] = R.shielded(st)
		elif R.phase(st, st["turn"]) == "place":
			for p in R.N:
				if st["board"][p] == 0:
					marks["place"].append(p)
		else:
			marks["movable"] = R.sources(st)
			if host.sel >= 0:
				marks["sel"] = host.sel
				marks["targets"] = R.targets(st, host.sel)
	for b in points:
		b.ring = host.pal["chalk"]
		b.accessibility_name = spoken(b.point)
	queue_redraw()


func spot_name(p: int) -> String:
	var ring: String = [tr("outer ring"), tr("middle ring"), tr("inner ring")][p / 8]
	var spot: String = [tr("top left"), tr("top"), tr("top right"), tr("right"), tr("bottom right"), tr("bottom"), tr("bottom left"), tr("left")][p % 8]
	return "%s, %s" % [ring, spot]


## A point in words: where it is, what is on it, and what you may do with it now.
func spoken(p: int) -> String:
	var st: Dictionary = host.st
	var v: int = st["board"][p]
	var parts: Array = [spot_name(p), tr("empty") if v == 0 else host.stone_name(v - 1)]
	if p in marks["place"]:
		parts.append(tr("you may place here"))
	if p == marks["sel"]:
		parts.append(tr("selected"))
	elif p in marks["movable"]:
		parts.append(tr("can move"))
	if p in marks["targets"]:
		parts.append(tr("you may move here"))
	if p in marks["take"]:
		parts.append(tr("may be taken"))
	if p in marks["shield"]:
		parts.append(tr("safe in a mill"))
	elif v != 0 and R.in_mill(st["board"], p):
		parts.append(tr("in a mill"))
	if not host.hint_steps.is_empty() and (R.to(host.hint_steps[0]) == p or R.from(host.hint_steps[0]) == p):
		parts.append(tr("Hint"))
	return ", ".join(parts)


## One step in words, for the status line's description and the "Why?" text.
func step_words(code: int) -> String:
	match R.kind(code):
		"place":
			return tr("placed on %s") % spot_name(R.to(code))
		"move":
			return tr("moved from %s to %s") % [spot_name(R.from(code)), spot_name(R.to(code))]
	return tr("took the stone on %s") % spot_name(R.to(code))


## The board in words, for screen readers.
func description() -> String:
	var st: Dictionary = host.st
	var parts: Array = []
	for side in 2:
		var where: Array = []
		for p in R.N:
			if st["board"][p] == side + 1:
				where.append(spot_name(p))
		parts.append("%s: %s" % [host.side_name(side), "; ".join(where) if not where.is_empty() else tr("empty")])
	var last: Dictionary = host.trail()
	if not last.is_empty():
		parts.append("%s %s" % [host.side_name(last["side"]), ", ".join(last["steps"].map(step_words))])
	return ". ".join(parts)


# ── motion ──────────────────────────────────────────────────────────────────
func stop() -> void:
	if seq != null and seq.is_valid():
		seq.kill()
	seq = null
	view = []
	fx = {}
	queue_redraw()


func playing() -> bool:
	return not view.is_empty()


## Shows `steps` of `side` one after another, starting from the board `before`. With Reduce
## motion each step appears in place, still one at a time. `done` is called at the end.
func play_back(before: Array, steps: Array, side: int, done: Callable, quick: bool = false) -> void:
	stop()
	if host.instant or not is_inside_tree() or steps.is_empty():
		done.call()
		return
	view = before.duplicate()
	var still: bool = host.motion.reduced_motion
	seq = create_tween()
	for i in steps.size():
		var code: int = steps[i]
		seq.tween_callback(_begin.bind(code, side))
		seq.tween_method(_progress, 0.0, 1.0, 0.02 if still else (QUICK if quick else SLIDE)).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_IN_OUT)
		seq.tween_callback(_land.bind(code, side))
		if not quick or i < steps.size() - 1:
			seq.tween_interval(HOLD * (1.6 if still else 1.0))
	seq.tween_callback(func() -> void:
		view = []
		fx = {}
		queue_redraw()
		done.call())


func _begin(code: int, side: int) -> void:
	fx = {"kind": R.kind(code), "a": R.from(code), "b": R.to(code), "side": side, "t": 0.0}
	if fx["kind"] == "move":
		view[fx["a"]] = 0
	queue_redraw()


func _progress(t: float) -> void:
	if not fx.is_empty():
		fx["t"] = t
		queue_redraw()


func _land(code: int, side: int) -> void:
	view[R.to(code)] = 0 if R.kind(code) == "take" else side + 1
	fx = {}
	queue_redraw()


# ── drawing ─────────────────────────────────────────────────────────────────
func _w(px: float) -> float:
	return px * (1.4 if Display.high_contrast else 1.0)


func _draw() -> void:
	if host == null or host.st.is_empty():
		return
	var pal: Dictionary = host.pal
	var board: Array = view if not view.is_empty() else host.st["board"]
	var live := view.is_empty()
	_slab(pal)
	_grooves(pal)
	_mills(board, pal)
	for p in R.N:
		if board[p] == 0 and not (not fx.is_empty() and fx["kind"] == "take" and fx["b"] == p):
			if live and (p in marks["place"] or p in marks["targets"]):
				var big: bool = p in marks["targets"]
				draw_circle(at(p), unit * (0.24 if big else 0.2), pal["slate"], true, -1.0, true)
				draw_arc(at(p), unit * (0.24 if big else 0.2), 0.0, TAU, 40, pal["chalk"], _w(3.5 if big else 2.5), true)
			else:
				draw_circle(at(p), maxf(4.0, unit * 0.085), pal["chalk"] if Display.high_contrast else pal["chalk_soft"], true, -1.0, true)
	if live:
		_selection_lines(pal)
		_trail(pal, true)
	for p in R.N:
		if board[p] != 0:
			var alpha := 1.0
			if not fx.is_empty() and fx["kind"] == "take" and fx["b"] == p:
				alpha = 1.0 - float(fx["t"])
			paint_stone(self, at(p), stone_r(), board[p] - 1, pal, alpha)
	if live:
		_legal(pal)
		_trail(pal, false)
		_hint(pal)
	_moving_stone(pal)


func _slab(pal: Dictionary) -> void:
	var half := unit * 3.0 + PAD - 1.0
	var rect := Rect2(centre - Vector2(half, half), Vector2(half, half) * 2.0)
	var slab := StyleBoxFlat.new()
	slab.bg_color = pal["slate"]
	slab.set_corner_radius_all(20)
	slab.border_color = pal["slate_edge"]
	slab.set_border_width_all(2)
	slab.border_width_bottom = 5
	slab.shadow_color = Color(0, 0, 0, 0.28)
	slab.shadow_size = 10
	slab.shadow_offset = Vector2(0, 5)
	slab.anti_aliasing = true
	draw_style_box(slab, rect)
	# Bedding lines in the stone: always the same few, so the slab is one particular slab.
	var rng := RandomNumberGenerator.new()
	rng.seed = 1907
	for i in 7:
		var y := rect.position.y + rect.size.y * (0.08 + 0.84 * rng.randf())
		var x0 := rect.position.x + rect.size.x * rng.randf_range(0.04, 0.5)
		var x1 := x0 + rect.size.x * rng.randf_range(0.15, 0.42)
		draw_line(Vector2(x0, y), Vector2(minf(x1, rect.end.x - 10.0), y + rng.randf_range(-5.0, 5.0)), pal["slate_vein"], 1.5, true)


## Chalk in a scratched groove: a soft wide stroke under a bright narrow one.
func _grooves(pal: Dictionary) -> void:
	var segs: Array = []
	for ring in 3:
		for side in 4:
			segs.append([at(ring * 8 + side * 2), at(ring * 8 + (side * 2 + 2) % 8)])
	for spot in [1, 3, 5, 7]:
		segs.append([at(spot), at(16 + spot)])
	for s in segs:
		draw_line(s[0], s[1], Color(pal["chalk"], 0.22), _w(7.0), true)
	for s in segs:
		draw_line(s[0], s[1], pal["chalk"], _w(2.5), true)


## A closed mill shines like a wet line on the slate.
func _mills(board: Array, pal: Dictionary) -> void:
	for line in R.lines():
		var who: int = board[line[0]]
		if who != 0 and board[line[1]] == who and board[line[2]] == who:
			draw_line(at(line[0]), at(line[2]), Color(pal["wet"], 0.34), unit * 0.3, true)
			draw_line(at(line[0]), at(line[2]), pal["wet"], _w(4.0), true)


func _selection_lines(pal: Dictionary) -> void:
	var sel: int = marks["sel"]
	if sel < 0 or R.phase(host.st, host.st["turn"]) == "fly":
		return
	for p in marks["targets"]:
		draw_dashed_line(at(sel), at(p), pal["chalk"], _w(3.0), 7.0, true, true)


func _legal(pal: Dictionary) -> void:
	var r := stone_r()
	for p in marks["movable"]:
		if p != marks["sel"]:
			draw_arc(at(p), r + 4.5, 0.0, TAU, 48, pal["chalk"], _w(2.5), true)
	if marks["sel"] >= 0:
		draw_arc(at(marks["sel"]), r + 5.5, 0.0, TAU, 48, pal["chalk"], _w(5.0), true)
	for p in marks["take"]:
		dashed_ring(self, at(p), r + 5.5, pal["chalk"], _w(3.5))
	for p in marks["shield"]:
		paint_shield(self, at(p) + Vector2(r, -r) * 0.78, maxf(8.0, r * 0.5), pal)


## The other side's last turn, kept on the slate while you think: an arrow for a move, a ring
## for a placed stone, a cross where your stone was taken, numbered when there are two steps.
func _trail(pal: Dictionary, under: bool) -> void:
	var last: Dictionary = host.trail()
	if last.is_empty():
		return
	var r := stone_r()
	var steps: Array = last["steps"]
	for i in steps.size():
		var code: int = steps[i]
		var p := R.to(code)
		var c := at(p)
		match R.kind(code):
			"move":
				if under:
					paint_arrow(self, at(R.from(code)), c, r, pal["ember"], _w(3.5))
			"place":
				if not under:
					draw_arc(c, r + 5.0, 0.0, TAU, 48, pal["ember"], _w(3.5), true)
			"take":
				if under and host.st["board"][p] == 0:
					var k := r * 0.62
					draw_line(c - Vector2(k, k), c + Vector2(k, k), pal["ember"], _w(4.0), true)
					draw_line(c - Vector2(k, -k), c + Vector2(k, -k), pal["ember"], _w(4.0), true)
		if not under and steps.size() > 1 and (R.kind(code) != "take" or host.st["board"][p] == 0):
			_badge(c + Vector2(r, -r) * 0.86, str(i + 1), pal["ember"], pal["on_ember"])


func _hint(pal: Dictionary) -> void:
	if host.hint_steps.is_empty():
		return
	var code: int = host.hint_steps[0]
	var r := stone_r()
	var to_p := R.to(code)
	if R.kind(code) == "move":
		draw_dashed_line(at(R.from(code)), at(to_p), pal["ember"], _w(4.0), 8.0, true, true)
		dashed_ring(self, at(R.from(code)), r + 6.0, pal["ember"], _w(4.0))
	dashed_ring(self, at(to_p), r + 6.0 if host.st["board"][to_p] != 0 else unit * 0.27, pal["ember"], _w(4.0))


func _moving_stone(pal: Dictionary) -> void:
	if fx.is_empty():
		return
	var t: float = fx["t"]
	match fx["kind"]:
		"move":
			paint_stone(self, at(fx["a"]).lerp(at(fx["b"]), t), stone_r() * (1.0 + 0.12 * sin(t * PI)), fx["side"], pal)
		"place":
			paint_stone(self, at(fx["b"]) - Vector2(0, (1.0 - t) * unit * 0.3), stone_r(), fx["side"], pal, t)
		"take":
			var k := stone_r() * 0.62
			draw_line(at(fx["b"]) - Vector2(k, k), at(fx["b"]) + Vector2(k, k), Color(pal["ember"], t), _w(4.0), true)
			draw_line(at(fx["b"]) - Vector2(k, -k), at(fx["b"]) + Vector2(k, -k), Color(pal["ember"], t), _w(4.0), true)


func _badge(c: Vector2, text: String, fill: Color, ink: Color) -> void:
	draw_circle(c, 11.0, fill, true, -1.0, true)
	var font: Font = host.f_num
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16).x
	draw_string(font, c + Vector2(-w / 2.0, (font.get_ascent(16) - font.get_descent(16)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, 16, ink)


# ── shared painters (also used by the plaques, the help sheet and the result) ─
## A water-worn pebble. Side 0 is pale limestone, wide, with a band across it; side 1 is dark
## basalt, tall, with a ring on it. The two never differ by colour alone.
static func paint_stone(ci: CanvasItem, c: Vector2, r: float, side: int, pal: Dictionary, alpha: float = 1.0) -> void:
	ci.draw_set_transform(c + Vector2(0, r * 0.16), 0.0, Vector2(1.0, 0.9))
	ci.draw_circle(Vector2.ZERO, r, Color(0, 0, 0, 0.32 * alpha), true, -1.0, true)
	if side == 0:
		ci.draw_set_transform(c, 0.0, Vector2(1.0, 0.92))
		ci.draw_circle(Vector2.ZERO, r, Color(pal["lime"], alpha), true, -1.0, true)
		ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(pal["lime_mark"], alpha), 1.5, true)
		ci.draw_line(Vector2(-r * 0.7, r * 0.34), Vector2(r * 0.7, -r * 0.2), Color(pal["lime_mark"], alpha), maxf(2.5, r * 0.17), true)
		ci.draw_arc(Vector2.ZERO, r * 0.74, deg_to_rad(200.0), deg_to_rad(250.0), 12, Color(1, 1, 1, 0.7 * alpha), maxf(1.5, r * 0.09), true)
	else:
		ci.draw_set_transform(c, 0.0, Vector2(0.93, 1.0))
		ci.draw_circle(Vector2.ZERO, r, Color(pal["basalt"], alpha), true, -1.0, true)
		ci.draw_arc(Vector2.ZERO, r, 0.0, TAU, 48, Color(pal["basalt_mark"], alpha), 1.5, true)
		ci.draw_arc(Vector2.ZERO, r * 0.5, 0.0, TAU, 32, Color(pal["basalt_mark"], alpha), maxf(2.5, r * 0.15), true)
		ci.draw_arc(Vector2.ZERO, r * 0.8, deg_to_rad(205.0), deg_to_rad(245.0), 12, Color(1, 1, 1, 0.3 * alpha), maxf(1.5, r * 0.08), true)
	ci.draw_set_transform(Vector2.ZERO)


static func dashed_ring(ci: CanvasItem, c: Vector2, r: float, colour: Color, w: float) -> void:
	for i in 10:
		var a := TAU * i / 10.0
		ci.draw_arc(c, r, a, a + TAU / 10.0 * 0.58, 8, colour, w, true)


## A small shield: this stone is safe in its mill.
static func paint_shield(ci: CanvasItem, c: Vector2, s: float, pal: Dictionary) -> void:
	var pts := PackedVector2Array([c + Vector2(-s, -s), c + Vector2(s, -s), c + Vector2(s, s * 0.15), c + Vector2(0, s * 1.15), c + Vector2(-s, s * 0.15)])
	ci.draw_colored_polygon(pts, pal["chalk"])
	pts.append(pts[0])
	ci.draw_polyline(pts, pal["slate_edge"], 2.0, true)
	ci.draw_line(c + Vector2(-s * 0.5, -s * 0.2), c + Vector2(s * 0.5, -s * 0.2), pal["slate_edge"], 2.0, true)


static func paint_arrow(ci: CanvasItem, a: Vector2, b: Vector2, r: float, colour: Color, w: float) -> void:
	var dir := (b - a).normalized()
	var tip := b - dir * (r + 7.0)
	ci.draw_arc(a, r * 0.45, 0.0, TAU, 24, colour, w, true)
	ci.draw_line(a + dir * r * 0.45, tip, colour, w, true)
	var side := dir.orthogonal() * 7.0
	ci.draw_colored_polygon(PackedVector2Array([tip + dir * 9.0, tip + side, tip - side]), colour)
