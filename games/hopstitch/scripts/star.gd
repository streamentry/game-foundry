extends Control
## The felt star: holes, buttons, lit holes, the drawn path and the other sides' threads.
## Reads the host's state and never changes it. A touch picks the nearest hole that means
## something, follows the finger, and counts when it lifts.

const R = preload("res://scripts/rules.gd")
const Sewn = preload("res://scripts/sewn.gd")
const Hole = preload("res://scripts/hole.gd")
const NameTag = preload("res://scripts/name_tag.gd")
const Palette = preload("res://scripts/palette.gd")
const Display = preload("res://scripts/kit/display.gd")

signal tapped(hole: int)  # -1: nothing there

const EDGE := 0.55  # felt outside the outer holes, in hole spacings
const ROUND := 0.6
const WIDE := 13.15  # the whole star, in hole spacings
const TALL := 14.95
const BUTTON := 0.43
const SNAP := 1.25  # how far from a hole a touch still counts
const HOP := 0.2  # seconds per hop

var host = null
var gap := 28.0
var middle := Vector2.ZERO
var holes: Array = []
var tags: Array = []
var pressed_at := -2  # -2: no finger down
var flying := {}  # {"kind", "path", "t"} while a button moves
var _felt := PackedVector2Array()
var _fly: Tween


func setup(h) -> void:
	host = h
	mouse_filter = Control.MOUSE_FILTER_STOP
	custom_minimum_size = Vector2(0, 340)
	for i in R.count():
		var b := Hole.new()
		b.hole = i
		b.name = "Hole%d" % i
		b.visible = false
		b.pressed.connect(func() -> void: tapped.emit(i))
		add_child(b)
		holes.append(b)
	resized.connect(place)


func rebuild_tags() -> void:
	for t in tags:
		remove_child(t)
		t.queue_free()
	tags.clear()
	for side in host.st["n"]:
		var t := NameTag.new()
		t.setup(host, side)
		add_child(t)
		t.minimum_size_changed.connect(func() -> void: place_tags.call_deferred())
		tags.append(t)
	place()


func at(h: int) -> Vector2:
	return middle + R.pos(h) * gap


func place() -> void:
	if size.x <= 0.0 or host == null:
		return
	gap = minf(minf(size.x / WIDE, size.y / TALL), 58.0)
	middle = size / 2.0
	_felt = _star_shape(EDGE, ROUND)
	for b in holes:
		b.size = Vector2(44, 44)
		b.position = (at(b.hole) - Vector2(22, 22)).clamp(Vector2.ZERO, (size - Vector2(44, 44)).max(Vector2.ZERO)).floor()
	place_tags()
	queue_redraw()


## Names sit in the four empty corners, each next to its own point.
func place_tags() -> void:
	var left := middle.x - gap * WIDE / 2.0
	var right := middle.x + gap * WIDE / 2.0
	var top := middle.y - gap * TALL / 2.0
	var bottom := middle.y + gap * TALL / 2.0
	for t in tags:
		if not is_instance_valid(t) or t.side >= host.st["n"]:  # a new game has fewer sides
			continue
		var s: Vector2 = t.get_combined_minimum_size()
		t.size = s
		match R.start_of(host.st, t.side):
			0: t.position = Vector2(left + 2.0, bottom - s.y - 2.0)
			1: t.position = Vector2(left + 2.0, bottom - s.y * 2.0 - 8.0)
			2: t.position = Vector2(left + 2.0, top + s.y + 8.0)
			3: t.position = Vector2(right - s.x - 2.0, top + 2.0)
			4: t.position = Vector2(right - s.x - 2.0, top + s.y + 8.0)
			5: t.position = Vector2(right - s.x - 2.0, bottom - s.y * 2.0 - 8.0)


## The six-point outline with rounded tips, in screen units.
func _star_shape(edge: float, tip_round: float) -> PackedVector2Array:
	var tip := 2.0 * (4.0 * sqrt(3.0) / 2.0 + edge)
	var out := PackedVector2Array()
	for i in 6:
		var a := PI / 2.0 + i * PI / 3.0
		var c := Vector2.from_angle(a) * (tip - 2.0 * tip_round)
		for k in 9:
			out.append(middle + (c + Vector2.from_angle(a - PI / 3.0 + k * PI / 12.0) * tip_round) * gap)
		out.append(middle + Vector2.from_angle(a + PI / 6.0) * tip / sqrt(3.0) * gap)
	return out


# ── touch ───────────────────────────────────────────────────────────────────
func _gui_input(event: InputEvent) -> void:
	if event is InputEventMouseButton and event.button_index == MOUSE_BUTTON_LEFT:
		if event.pressed:
			pressed_at = nearest(event.position)
		elif pressed_at != -2:
			var h := nearest(event.position)
			pressed_at = -2
			tapped.emit(h)
		queue_redraw()
		accept_event()
	elif event is InputEventMouseMotion and pressed_at != -2 and event.button_mask & MOUSE_BUTTON_MASK_LEFT:
		var h := nearest(event.position)
		if h != pressed_at:
			pressed_at = h
			queue_redraw()


## The closest hole that would do something, or -1 when the touch is far from all of them.
func nearest(p: Vector2) -> int:
	var best := -1
	var best_d := maxf(SNAP * gap, 30.0)
	for h in host.live_holes():
		var d := at(h).distance_to(p)
		if d < best_d:
			best_d = d
			best = h
	return best


# ── state ───────────────────────────────────────────────────────────────────
func refresh() -> void:
	if tags.size() != host.st["n"]:
		rebuild_tags()
	var live: Array = host.live_holes()
	for b in holes:
		var on: bool = b.hole in live
		if b.visible and not on and b.has_focus():
			_pass_focus(b, live)
		b.visible = on
		if on:
			b.accessibility_name = spoken(b.hole)
	for t in tags:
		t.refresh()
	place_tags.call_deferred()
	queue_redraw()


func _pass_focus(from: Control, live: Array) -> void:
	var best := -1
	for h in live:
		if best == -1 or at(h).distance_to(from.position) < at(best).distance_to(from.position):
			best = h
	if best == -1:
		host.hint_btn.grab_focus(not host.using_keys)
	else:
		holes[best].visible = true
		holes[best].grab_focus(not host.using_keys)


## "Row 3, hole 2": rows from the top, holes from the left.
func where(h: int) -> String:
	var row := R.row_of(h)
	return tr("Row %d, hole %d") % [row + 9, R.row_holes(row).find(h) + 1]


func spoken(h: int) -> String:
	var name_text := where(h)
	if h == host.picked:
		name_text = tr("%s, selected") % name_text
	elif host.reach.has(h):
		var hops: int = host.hops_of(host.reach[h])
		name_text += ", " + (tr("Hops: %d") % hops if hops > 0 else tr("One step"))
		if h == host.aim:
			name_text = tr("%s, selected") % name_text
	else:
		name_text += ", " + host.side_name(0)
	return name_text


## The board in words, for screen readers.
func description() -> String:
	var parts: Array = []
	for side in host.st["n"]:
		parts.append("%s: %s" % [host.side_name(side), "; ".join(R.holes_of(host.st, side).map(where))])
	var walk: Variant = _walk()
	if walk != null:  # looking back: your own move, and the missed hop
		for path in walk.mine():
			parts.append(tr("%s moved: %s") % [host.side_name(0), " > ".join(path.map(where))])
		for path in walk.missed():
			parts.append((tr("Hops: %d") % (path.size() - 1)) + ": " + " > ".join(path.map(where)))
		return ". ".join(parts)
	for i in host.trail():
		var path: Array = host.st["paths"][i]
		parts.append(tr("%s moved: %s") % [host.side_name(host.st["by"][i]), " > ".join(path.map(where))])
	return ". ".join(parts)


## Moves a button along its path. Returns how long it takes.
func fly(kind: int, path: Array, from_kind: int = -1) -> float:
	if _fly != null:
		_fly.kill()
	flying = {}
	if host.instant or host.motion.reduced_motion or host.data["fast"] or not is_inside_tree():
		queue_redraw()
		return 0.0
	flying = {"kind": kind, "path": path, "t": 0.0, "swap": from_kind}
	var seconds := HOP * (path.size() - 1)
	_fly = create_tween()
	_fly.tween_method(func(v: float) -> void:
		if flying.is_empty():
			return
		flying["t"] = v
		queue_redraw(), 0.0, float(path.size() - 1), seconds)
	_fly.tween_callback(land)
	return seconds


func land() -> void:
	flying = {}
	queue_redraw()


# ── drawing ─────────────────────────────────────────────────────────────────
func _draw() -> void:
	if host == null or host.st.is_empty() or _felt.is_empty():
		return
	var pal: Dictionary = host.pal
	var st: Dictionary = host.st
	var under := PackedVector2Array()
	for p in _felt:
		under.append(p + Vector2(0, gap * 0.16))
	draw_colored_polygon(under, Color(0.08, 0.02, 0.1, 0.28))
	draw_colored_polygon(_felt, pal["felt"])
	draw_colored_polygon(_hexagon(), pal["nap"])
	_seams(pal, st)
	for h in R.count():
		draw_circle(at(h), gap * 0.2, pal["hole"], true, -1.0, true)
		draw_arc(at(h), gap * 0.22, 0, TAU, 20, pal["ink"] if Display.high_contrast and pal["ink"].get_luminance() > 0.5 else (Color.WHITE if Display.high_contrast else pal["eyelet"]), maxf(1.2, gap * 0.05), true)
	_threads(pal, st)
	_lit(pal)
	for h in R.count():
		var side: int = st["board"][h]
		if side >= 0 and not (not flying.is_empty() and flying["path"][-1] == h) and h != host.picked:
			Sewn.button(self, at(h), gap * BUTTON, R.start_of(st, side))
	_landings(pal, st)
	_looking(pal, st)
	_picked(pal)
	_flying()
	_rings(pal)


## The walk row while looking back, or null. The host may not have one yet.
func _walk() -> Variant:
	var w: Variant = host.get("walk_ui")
	return w if w != null and w.active() else null


## While looking back: the missed hop in gold with numbered landings, and your own move as a
## pearl thread. Where both use one segment, they are pulled apart sideways.
func _looking(pal: Dictionary, st: Dictionary) -> void:
	var walk: Variant = _walk()
	if walk == null:
		return
	var gold: Array = walk.missed()
	var mine: Array = walk.mine()
	var gap_off := gap * 0.09 if not gold.is_empty() and not mine.is_empty() and _shares(gold[0], mine[0]) else 0.0
	if not gold.is_empty():
		var path: Array = gold[0]
		Sewn.thread(self, _offset(path, -gap_off), pal["lit"], maxf(3.2, gap * 0.14), pal["hole"])
		for k in range(1, path.size() - 1):
			Sewn.badge(self, at(path[k]), str(k), pal["lit"], pal["on_lit"], gap * 0.34, host.f_num)
		Sewn.button(self, at(path[-1]), gap * BUTTON * 1.1, R.start_of(st, 0), 0.45)
		draw_arc(at(path[-1]), gap * 0.62, 0, TAU, 36, pal["lit"], maxf(3.0, gap * 0.12), true)
	if not mine.is_empty():
		var path: Array = mine[0]
		Sewn.thread(self, _offset(path, gap_off), Palette.FACE[0], maxf(2.0, gap * 0.08), pal["hole"])
		draw_arc(at(path[0]), gap * 0.36, 0, TAU, 28, Palette.FACE[0], maxf(2.0, gap * 0.08), true)
		draw_arc(at(path[-1]), gap * 0.5, 0, TAU, 36, Palette.FACE[0], maxf(2.0, gap * 0.08), true)


## The path's holes, each pushed sideways by `amount` (perpendicular to the path there).
func _offset(path: Array, amount: float) -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in path.size():
		var a: Vector2 = at(path[maxi(i - 1, 0)])
		var b: Vector2 = at(path[mini(i + 1, path.size() - 1)])
		var d := b - a
		out.append(at(path[i]) + Vector2(-d.y, d.x).normalized() * amount)
	return out


## True when two paths share a step, in either direction.
func _shares(a: Array, b: Array) -> bool:
	for i in a.size() - 1:
		for k in b.size() - 1:
			if (a[i] == b[k] and a[i + 1] == b[k + 1]) or (a[i] == b[k + 1] and a[i + 1] == b[k]):
				return true
	return false


func _hexagon() -> PackedVector2Array:
	var out := PackedVector2Array()
	for i in 6:
		out.append(middle + Vector2.from_angle(i * PI / 3.0) * (4.0 * sqrt(3.0) / 2.0 + EDGE) * 2.0 / sqrt(3.0) * gap)
	return out


## The hem: a running stitch round the star. Your goal is hemmed in bold pearl.
func _seams(pal: Dictionary, _st: Dictionary) -> void:
	var hem := _star_shape(EDGE - 0.2, ROUND - 0.2)
	var goal := PackedVector2Array()
	for i in 6:
		var part := PackedVector2Array()
		part.append(hem[(i * 10 - 1 + 60) % 60])
		for k in 10:
			part.append(hem[i * 10 + k])
		if i == 3:
			goal = part
		else:
			_dashes(part, Color(pal["eyelet"], 0.75), maxf(1.4, gap * 0.05))
	_dashes(goal, Palette.FACE[0], maxf(2.6, gap * 0.12))


func _dashes(pts: PackedVector2Array, colour: Color, w: float) -> void:
	var run := 0.0
	var on := gap * 0.34
	var off := gap * 0.2
	for i in pts.size() - 1:
		var a := pts[i]
		var b := pts[i + 1]
		var total := a.distance_to(b)
		var done := 0.0
		while done < total - 0.01:
			var phase := fmod(run, on + off)
			var part := minf((on if phase < on else on + off) - phase, total - done)
			part = maxf(part, 0.05)
			if phase < on:
				draw_line(a.lerp(b, done / total), a.lerp(b, (done + part) / total), colour, w, true)
			done += part
			run += part


func _line_of(path: Array) -> PackedVector2Array:
	var out := PackedVector2Array()
	for h in path:
		out.append(at(h))
	return out


## The last move of every side since yours, in that side's colour. While your own path is
## drawn they step back, so there is one path to read.
func _threads(pal: Dictionary, st: Dictionary) -> void:
	if host.aim >= 0 or _walk() != null:
		return
	for i in host.trail():
		var kind := R.start_of(st, st["by"][i])
		var path: Array = st["paths"][i]
		draw_arc(at(path[0]), gap * 0.32, 0, TAU, 28, Palette.FACE[kind], maxf(2.0, gap * 0.08), true)
		Sewn.thread(self, _line_of(path), Palette.FACE[kind], maxf(2.4, gap * 0.1), pal["hole"])


## Numbers on the landings, above the buttons a thread runs over.
func _landings(_pal: Dictionary, st: Dictionary) -> void:
	if host.aim >= 0 or _walk() != null:
		return
	for i in host.trail():
		var kind := R.start_of(st, st["by"][i])
		var path: Array = st["paths"][i]
		for k in range(1, path.size() - 1):
			if st["board"][path[k]] == -1:
				Sewn.badge(self, at(path[k]), str(k), Palette.FACE[kind], Palette.THREAD[kind], gap * 0.31, host.f_num)
		var end := at(path[-1])
		draw_arc(end, gap * 0.5, 0, TAU, 36, Palette.FACE[kind], maxf(2.0, gap * 0.08), true)


func _lit(pal: Dictionary) -> void:
	if host.picked < 0:
		return
	for h in host.reach:
		draw_circle(at(h), gap * 0.42, Color(pal["lit"], 0.3), true, -1.0, true)
		draw_arc(at(h), gap * 0.36, 0, TAU, 28, pal["lit"], maxf(2.4, gap * 0.1), true)


func _picked(pal: Dictionary) -> void:
	if host.picked < 0 or not flying.is_empty():
		return
	for h in host.reach:  # a button to trade places with
		if host.st["board"][h] >= 0:
			draw_arc(at(h), gap * 0.56, 0, TAU, 32, pal["lit"], maxf(2.4, gap * 0.1), true)
	if host.aim >= 0:
		var path: Array = host.reach[host.aim]
		Sewn.thread(self, _line_of(path), pal["lit"], maxf(3.2, gap * 0.14), pal["hole"])
		for k in range(1, path.size() - 1):
			Sewn.badge(self, at(path[k]), str(k), pal["lit"], pal["on_lit"], gap * 0.34, host.f_num)
		Sewn.button(self, at(host.aim), gap * BUTTON * 1.1, R.start_of(host.st, 0), 1.0, 0.4)
		draw_arc(at(host.aim), gap * 0.62, 0, TAU, 36, pal["lit"], maxf(3.0, gap * 0.12), true)
		if path.size() > 2:
			var up := Vector2(gap * 0.5, -gap * 0.5)
			Sewn.badge(self, at(host.aim) + up, str(path.size() - 1), pal["lit"], pal["on_lit"], gap * 0.34, host.f_num)
	Sewn.button(self, at(host.picked) - Vector2(0, gap * 0.08), gap * BUTTON * (0.95 if host.aim >= 0 else 1.18), R.start_of(host.st, 0), 0.55 if host.aim >= 0 else 1.0, 0.5)
	draw_arc(at(host.picked), gap * 0.58, 0, TAU, 36, pal["lit"], maxf(2.4, gap * 0.1), true)


func _flying() -> void:
	if flying.is_empty():
		return
	var path: Array = flying["path"]
	var i := clampi(int(flying["t"]), 0, path.size() - 2)
	var t := clampf(flying["t"] - i, 0.0, 1.0)
	var soft := smoothstep(0.0, 1.0, t)
	var arc := sin(t * PI)
	var p := at(path[i]).lerp(at(path[i + 1]), soft) - Vector2(0, arc * gap * 0.35)
	Sewn.button(self, p, gap * BUTTON * (1.0 + arc * 0.22), flying["kind"], 1.0, arc)


## The hole under the finger, and the keyboard focus.
func _rings(pal: Dictionary) -> void:
	if pressed_at >= 0:
		draw_arc(at(pressed_at), gap * 0.78, 0, TAU, 40, pal["lit"], 3.0, true)
	for b in holes:
		if b.visible and b.has_focus(true):
			draw_arc(at(b.hole), gap * 0.72, 0, TAU, 40, Color.WHITE, 3.0, true)
			draw_arc(at(b.hole), gap * 0.72 + 3.0, 0, TAU, 40, pal["hole"], 2.0, true)
