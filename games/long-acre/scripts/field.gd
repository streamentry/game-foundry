extends Control
## The board: posts, hedges and sown fields, drawn in one pass, with a Fence button per open
## hedge on top. Reads the host's state and never changes it.

const R = preload("res://scripts/rules.gd")
const Fence = preload("res://scripts/fence.gd")
const Display = preload("res://scripts/kit/display.gd")

signal planted(edge: int)

const PAD := 22.0  # room outside the outer hedges, so edge targets keep 44 pt
const GROW := 0.16
const SOW := 0.18

var host = null
var n := 0
var cell := 45.0  # the least a hedge square may be; fit.gd makes it 44 on short windows
var gap := 48.0
var origin := Vector2.ZERO
var fences: Array = []
var grow := {}  # edge -> 0..1 while a new hedge grows
var badges: Array = []  # [field, number] per lane, while Lanes is on
var sow := {}  # field -> 0..1 while a new field fades in


func setup(h) -> void:
	host = h
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	resized.connect(_place)


func rebuild(size_n: int) -> void:
	if n == size_n and not fences.is_empty():
		return
	for f in fences:
		remove_child(f)
		f.queue_free()
	fences.clear()
	grow.clear()
	sow.clear()
	n = size_n
	custom_minimum_size = Vector2(0, n * cell + PAD * 2.0)
	for e in R.edge_count(n):
		var f := Fence.new()
		f.edge = e
		f.name = "Fence%d" % e
		f.along = Vector2.RIGHT if R.is_horizontal(n, e) else Vector2.DOWN
		f.pressed.connect(func() -> void: planted.emit(e))
		add_child(f)
		fences.append(f)
	_place()


func post(p: Vector2) -> Vector2:
	return origin + p * gap


func _place() -> void:
	if n == 0 or size.x <= 0.0:
		return
	gap = maxf(20.0, (minf(size.x, size.y) - PAD * 2.0) / n)
	gap = minf(gap, 110.0)
	var side := gap * n
	# On a tall screen the board sits a little low: nearer the thumb and its status line.
	origin = ((size - Vector2(side, side)) * Vector2(0.5, 0.5)).floor()
	origin.y = floorf(PAD + (size.y - side - PAD * 2.0) * 0.72)
	var limit := Rect2(origin - Vector2(PAD, PAD), Vector2(side, side) + Vector2(PAD, PAD) * 2.0)
	for f in fences:
		var ends := R.edge_posts(n, f.edge)
		var mid := (post(ends[0]) + post(ends[1])) / 2.0
		var r := Rect2(mid - Vector2(gap, gap) / 2.0, Vector2(gap, gap)).intersection(limit)
		f.position = r.position
		f.size = r.size
		f.middle = mid - r.position
		f.reach = gap / 2.0
	queue_redraw()


func refresh() -> void:
	var st: Dictionary = host.st
	for f in fences:
		# Looking back, the board is only shown: its hedges are not buttons.
		var open: bool = st["drawn"][f.edge] == 0 and host.walk_at < 0
		if not open and f.has_focus():
			if host.walk_at >= 0:
				host.walk_ui.play.grab_focus(not host.using_keys)
			else:
				_pass_focus(f)
		f.visible = open
		f.ring = host.pal["ink"]
		if open:
			f.accessibility_name = spoken(st, f.edge)
	badges.clear()
	if host.show_lanes:
		for lane in R.lanes(n, st["drawn"]):
			var boxes: Array = lane["boxes"]
			if not boxes.any(func(b: int) -> bool: return b in host.gift):  # those are ringed
				badges.append([boxes[boxes.size() / 2], R.lane_gives(n, st["drawn"], boxes)])
	queue_redraw()


## Keyboard play: when the focused hedge is planted, focus the nearest open one.
func _pass_focus(from: Control) -> void:
	var best: Control = null
	for f in fences:
		if f != from and host.st["drawn"][f.edge] == 0:
			if best == null or f.position.distance_squared_to(from.position) < best.position.distance_squared_to(from.position):
				best = f
	if best != null:
		best.grab_focus(not host.using_keys)  # no focus box after a touch


func spoken(st: Dictionary, e: int) -> String:
	var h := n * (n + 1)
	var name_text := ""
	if e < h:
		var r := e / n
		name_text = tr("Top of row %d, field %d") % [r + 1, e % n + 1] if r < n else tr("Bottom of row %d, field %d") % [n, e % n + 1]
	else:
		var r := (e - h) / (n + 1)
		var c := (e - h) % (n + 1)
		name_text = tr("Left of row %d, field %d") % [r + 1, c + 1] if c < n else tr("Right of row %d, field %d") % [r + 1, n]
	if not R.closes(n, st["drawn"], e).is_empty():
		name_text += ", " + tr("closes a field")
	if e == host.hint_edge:
		name_text = tr("Hint") + ": " + name_text
	return name_text


## The board in words, for screen readers: who has which field, what the computer just
## planted, and what it left open.
func description() -> String:
	var st: Dictionary = host.st
	var parts: Array = []
	for r in n:
		var row: Array = range(n).map(func(c: int) -> String:
			var o: int = st["boxes"][r * n + c]
			return "–" if o == 0 else host.side_name(o - 1))
		if row.any(func(t: String) -> bool: return t != "–"):
			parts.append("%d: %s" % [r + 1, ", ".join(row)])
	var recent: Array = host.trail()
	if not recent.is_empty():
		parts.append(tr("Planted since your turn: %s") % "; ".join(recent.map(func(e: int) -> String: return spoken(st, e))))
	if not host.gift.is_empty():
		parts.append(tr("Left open on purpose: %s") % ", ".join(host.gift.map(func(b: int) -> String: return "%d-%d" % [b / n + 1, b % n + 1])))
	return ". ".join(parts)


## Animate a hedge and the fields it closed. With Reduce motion they simply appear.
func animate(e: int, won: Array) -> void:
	if host.instant or host.motion.reduced_motion or not is_inside_tree():
		queue_redraw()
		return
	_run(grow, e, GROW, 0.0)
	for i in won.size():
		_run(sow, won[i], SOW, GROW * 0.5 + i * 0.06)


func _run(store: Dictionary, key: int, seconds: float, delay: float) -> void:
	store[key] = 0.0
	var tw := create_tween()
	tw.tween_method(func(v: float) -> void:
		store[key] = v
		queue_redraw(), 0.0, 1.0, seconds).set_delay(delay).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void: store.erase(key))


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if n == 0 or host == null or host.st.is_empty() or host.st["n"] != n:
		return
	var st: Dictionary = host.st
	var pal: Dictionary = host.pal
	var ground := StyleBoxFlat.new()
	ground.bg_color = pal["soil"]
	ground.set_corner_radius_all(14)
	draw_style_box(ground, Rect2(post(Vector2.ZERO), Vector2(gap, gap) * n).grow(14.0))
	for b in n * n:
		if st["boxes"][b] > 0:
			paint_crop(self, _box(b), int(st["boxes"][b]), pal, float(sow.get(b, 1.0)))
	if host.show_lanes:
		_lanes(st, pal)
	for b in host.gift:
		if st["boxes"][b] == 0:
			draw_arc(_box(b).get_center(), gap * 0.24, 0.0, TAU, 40, pal["rust"], 3.0, true)
	_guides(st, pal)
	for e in st["drawn"].size():
		if st["drawn"][e] != 0:
			_hedge(e, pal["hedge"], pal["leaf"], float(grow.get(e, 1.0)))
	if host.hint_edge >= 0 and st["drawn"][host.hint_edge] == 0:
		var ends := R.edge_posts(n, host.hint_edge)
		draw_dashed_line(post(ends[0]), post(ends[1]), pal["rust"], maxf(5.0, gap * 0.1), 9.0, true, true)
	for y in n + 1:
		for x in n + 1:
			draw_circle(post(Vector2(x, y)), maxf(4.5, gap * 0.085), pal["ink"], true, -1.0, true)
	_trail(pal)


func _box(b: int) -> Rect2:
	return Rect2(post(Vector2(b % n, b / n)), Vector2(gap, gap))


func _guides(st: Dictionary, pal: Dictionary) -> void:
	var colour: Color = pal["soft"] if Display.high_contrast else pal["guide"]
	for e in st["drawn"].size():
		if st["drawn"][e] == 0:
			var ends := R.edge_posts(n, e)
			var a := post(ends[0])
			var b := post(ends[1])
			draw_line(a.lerp(b, 0.22), a.lerp(b, 0.78), colour, 2.0, true)


## A planted hedge: a thick rounded line with clipped bumps along it.
func _hedge(e: int, base: Color, leaf: Color, t: float) -> void:
	var ends := R.edge_posts(n, e)
	var a := post(ends[0])
	var b := post(ends[1])
	var mid := (a + b) / 2.0
	a = mid.lerp(a, t)
	b = mid.lerp(b, t)
	var w := maxf(6.0, gap * 0.13)
	draw_line(a, b, base, w, true)
	var side := (b - a).normalized().orthogonal() * w * 0.32
	for i in 6:
		var p := a.lerp(b, (i + 0.5) / 6.0)
		draw_circle(p + (side if i % 2 == 0 else -side), w * 0.42, base, true, -1.0, true)
		draw_circle(p + (side if i % 2 == 0 else -side) * 0.7, w * 0.17, leaf, true, -1.0, true)


## A sown field. Wheat is ruled with furrows, flax is dotted: the owner never depends on colour.
static func paint_crop(ci: CanvasItem, r: Rect2, owner_no: int, pal: Dictionary, alpha: float = 1.0) -> void:
	var inner := r.grow(-r.size.x * 0.09)
	var wheat := owner_no == 1
	var fill: Color = pal["wheat"] if wheat else pal["flax"]
	var mark: Color = pal["wheat_mark"] if wheat else pal["flax_mark"]
	ci.draw_rect(inner, Color(fill, alpha))
	var s := inner.size.x
	if wheat:
		for i in range(1, 8):
			var d := s * 2.0 * i / 8.0
			var from := Vector2(maxf(0.0, d - s), minf(d, s))
			var to := Vector2(minf(d, s), maxf(0.0, d - s))
			ci.draw_line(inner.position + from, inner.position + to, Color(mark, alpha), maxf(1.5, s * 0.04), true)
	else:
		for y in 3:
			for x in 3:
				ci.draw_circle(inner.position + Vector2(x + 0.5, y + 0.5) * s / 3.0, maxf(1.6, s * 0.065), Color(mark, alpha), true, -1.0, true)


## The strategy layer: each corridor, and how many fields opening it gives away.
func _lanes(st: Dictionary, pal: Dictionary) -> void:
	for lane in R.lanes(n, st["drawn"]):
		for b in lane["boxes"]:
			draw_rect(_box(b).grow(-gap * 0.09), Color(pal["hedge"], 0.24))
	for badge in badges:
		_badge(_box(badge[0]).get_center(), str(badge[1]), pal["hedge"], pal["on_hedge"], clampf(gap * 0.27, 13.0, 22.0))


## Every hedge planted since your turn stays marked, numbered in order.
func _trail(pal: Dictionary) -> void:
	var trail: Array = host.trail()
	for i in trail.size():
		var ends := R.edge_posts(n, trail[i])
		var a := post(ends[0])
		var b := post(ends[1])
		draw_line(a.lerp(b, 0.12), a.lerp(b, 0.88), pal["rust"], maxf(3.0, gap * 0.055), true)
		if trail.size() > 1:
			_badge((a + b) / 2.0, str(i + 1), pal["rust"], pal["on_rust"], 11.0)


func _badge(at: Vector2, text: String, fill: Color, ink: Color, r: float) -> void:
	draw_circle(at, r, fill, true, -1.0, true)
	var px := int(clampf(r * 1.35, 14.0, 26.0))
	var font: Font = host.f_num
	var w := font.get_string_size(text, HORIZONTAL_ALIGNMENT_LEFT, -1, px).x
	draw_string(font, at + Vector2(-w / 2.0, (font.get_ascent(px) - font.get_descent(px)) / 2.0), text, HORIZONTAL_ALIGNMENT_LEFT, -1, px, ink)
