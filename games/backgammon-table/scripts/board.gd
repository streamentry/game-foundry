extends RefCounted
## Backgammon Table board. A portrait phone is too narrow for twelve points in a row at a
## finger-sized width, so the board stands up: two columns of twelve points, each a wedge
## pointing at the bar in the middle. Your checkers start at the bottom left, run up the
## left column, cross at the top and come down the right column to your home board at the
## bottom right. The bar and both bear-off trays sit in the middle column.
##
## The host owns all state; this only places the cells and marks. Every cell is a real
## Button (a point, your bar, your tray) so it can be focused, named and tapped.

const R = preload("res://scripts/rules.gd")
const P = preload("res://scripts/pieces.gd")
const Look = preload("res://scripts/kit/skin.gd")

const MIN_ROW := 44.0
const MAX_ROW := 60.0
const SHOW := 5          # checkers drawn on a point before the rest collapse to a badge
const BAR_SHOW := 3

var host = null
var root: Control = null
var frame: Panel = null
var cells: Dictionary = {}   # pip 1..24 -> Cell
var bar_me: Cell = null
var bar_cpu: Cell = null
var off_me: Cell = null
var off_cpu: Cell = null


class Cell extends Button:
	var kind := "point"        # point | bar | off
	var pip := 0
	var side_of_pile := 0      # bar and tray: whose pile this is
	var from_left := true
	var tint := Color.WHITE
	var count := 0
	var side := -1             # whose checkers stand on a point
	var lit := false           # a legal landing spot
	var selected := false      # the checker you picked up
	var hinted := false        # the hint's checker
	var hint_to := false       # the hint's landing spot
	var movable := false       # can move with the chosen die
	var hide_top := 0          # newest checkers hidden while a flying copy lands
	var cpu_from := false      # the computer's last turn started here (ringed dot)
	var cpu_to := false        # ... and landed here (gold diamond)
	var look: Dictionary = {}

	func setup(k: String, interactive: bool, l: Dictionary) -> void:
		kind = k
		look = l
		flat = true
		text = ""
		var none := StyleBoxEmpty.new()
		for s in ["normal", "hover", "pressed", "disabled", "focus", "hover_pressed"]:
			add_theme_stylebox_override(s, none)
		if interactive:
			focus_mode = Control.FOCUS_ALL
		else:
			focus_mode = Control.FOCUS_NONE
			mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _radius() -> float:
		if kind == "point":
			return minf(size.y / 2.0 - 3.0, 22.0)
		return minf(size.x / 2.0 - 4.0, 20.0)

	func _pitch(r: float) -> float:
		if kind == "point":
			return minf(2.0 * r + 2.0, (size.x - 8.0 - 2.0 * r) / float(SHOW - 1))
		return minf(2.0 * r + 2.0, (size.y - 8.0 - 2.0 * r) / float(BAR_SHOW - 1))

	## Centre of the i-th checker slot in this cell's own coordinates.
	func slot(i: int) -> Vector2:
		var r := _radius()
		var pitch := _pitch(r)
		if kind == "point":
			var x := 4.0 + r + i * pitch
			return Vector2(x if from_left else size.x - x, size.y / 2.0)
		if kind == "bar":
			var y := 4.0 + r + i * pitch
			return Vector2(size.x / 2.0, y if side_of_pile == 0 else size.y - y)
		var ty: float = size.y - 10.0 - i * 5.0 if side_of_pile == 0 else 10.0 + i * 5.0
		return Vector2(size.x / 2.0, ty)

	## Where the newest checker stands, in canvas coordinates.
	func cap() -> int:
		if kind == "point":
			return SHOW
		return BAR_SHOW if kind == "bar" else 15

	func top_global() -> Vector2:
		return get_global_rect().position + slot(clampi(count - 1, 0, cap() - 1))

	func landing_global() -> Vector2:
		return top_global()

	func _draw() -> void:
		match kind:
			"point":
				_draw_point()
			"bar":
				_draw_bar()
			_:
				_draw_tray()
		if has_focus():
			draw_rect(Rect2(Vector2(1.5, 1.5), size - Vector2(3, 3)), look["focus"], false, 3.0)

	func _draw_point() -> void:
		var poly: PackedVector2Array = P.wedge(Rect2(Vector2.ZERO, size), from_left)
		draw_colored_polygon(poly, tint)
		if lit:
			P.outline(self, poly, look["gold"], 3.5)
		var r := _radius()
		var shown := mini(count, SHOW)
		for i in maxi(0, shown - hide_top):
			var c := slot(i)
			var top: bool = i == shown - 1
			if top and selected:
				P.checker(self, c, r + 2.0, side, look)
				draw_arc(c, r + 5.0, 0.0, TAU, 40, look["gold"], 3.5, true)
			else:
				P.checker(self, c, r, side, look)
			if top and movable and not selected:
				draw_arc(c, r + 3.5, 0.0, TAU, 40, look["gold"], 2.5, true)
		if count > SHOW and hide_top == 0:
			P.badge(self, slot(SHOW - 1), count, look, 18)
		if hinted and shown > 0:
			P.star(self, slot(shown - 1), r * 0.62, look)
		if lit or hint_to:
			var at: Vector2 = slot(count) if count < SHOW else Vector2(size.x - 24.0 if from_left else 24.0, size.y / 2.0)
			if hint_to:
				P.star(self, at, minf(r * 0.7, 14.0), look)
			else:
				P.diamond(self, at, minf(r * 0.55, 11.0), look)
		_draw_cpu_trail()

	## Small marks on the wedge's outer corners, clear of the checkers' centres.
	func _draw_cpu_trail() -> void:
		var bx := 7.0 if from_left else size.x - 7.0
		if cpu_from:
			P.ring_dot(self, Vector2(bx, 7.0), 4.5, look)
		if cpu_to:
			P.diamond(self, Vector2(bx, size.y - 7.0), 5.0, look)

	func _draw_bar() -> void:
		draw_rect(Rect2(Vector2(4, 0), Vector2(size.x - 8, size.y)), look["bar"])
		draw_rect(Rect2(Vector2(4, 0), Vector2(size.x - 8, size.y)), look["tray_edge"], false, 2.0)
		var r := _radius()
		var shown := mini(count, BAR_SHOW)
		for i in shown:
			var c := slot(i)
			if i == shown - 1 and selected:
				P.checker(self, c, r + 2.0, side_of_pile, look)
				draw_arc(c, r + 5.0, 0.0, TAU, 40, look["gold"], 3.5, true)
			else:
				P.checker(self, c, r, side_of_pile, look)
		if count > BAR_SHOW:
			P.badge(self, slot(BAR_SHOW - 1), count, look, 18)
		if hinted and shown > 0:
			P.star(self, slot(shown - 1), r * 0.62, look)
		if cpu_from:
			P.ring_dot(self, Vector2(size.x / 2.0, 9.0), 4.5, look)

	func _draw_tray() -> void:
		var w := size.x - 12.0
		draw_rect(Rect2(Vector2(6, 2), Vector2(w, size.y - 4)), look["tray"])
		draw_rect(Rect2(Vector2(6, 2), Vector2(w, size.y - 4)), look["tray_edge"], false, 2.0)
		var start := Vector2(size.x / 2.0, size.y - 10.0 if side_of_pile == 0 else 10.0)
		for i in count:
			var y: float = start.y - i * 5.0 if side_of_pile == 0 else start.y + i * 5.0
			var rc := Rect2(Vector2(size.x / 2.0 - (w - 8.0) / 2.0, y - 2.0), Vector2(w - 8.0, 4.0))
			if side_of_pile == 0:
				draw_rect(rc, look["bone"])
				draw_rect(rc, look["bone_edge"], false, 1.0)
			else:
				draw_rect(rc, look["ebony"])
				draw_rect(Rect2(rc.position + Vector2(3, 1), rc.size - Vector2(6, 2)), look["ring"], false, 1.0)
		if count > 0:
			var f: Font = look["font"]
			var txt := str(count)
			var tw: float = f.get_string_size(txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20).x
			var ty: float = 24.0 if side_of_pile == 0 else size.y - 12.0
			draw_string(f, Vector2(size.x / 2.0 - tw / 2.0, ty), txt, HORIZONTAL_ALIGNMENT_LEFT, -1, 20, look["on_deep"])
		if lit:
			draw_rect(Rect2(Vector2(6, 2), Vector2(w, size.y - 4)), look["gold"], false, 3.5)
			P.diamond(self, Vector2(size.x / 2.0, size.y / 2.0 + 2.0), 10.0, look)
		if hint_to:
			P.star(self, Vector2(size.x / 2.0, size.y / 2.0 + 2.0), 13.0, look)

	func _notification(what: int) -> void:
		if what in [NOTIFICATION_FOCUS_ENTER, NOTIFICATION_FOCUS_EXIT]:
			queue_redraw()


func _init(h) -> void:
	host = h


# ── build ───────────────────────────────────────────────────────────────────
func build() -> void:
	frame = Panel.new()
	frame.add_theme_stylebox_override("panel", Look.box(host.WALNUT_DEEP, 16, Color(host.GOLD, 0.45), 2))
	frame.mouse_filter = Control.MOUSE_FILTER_IGNORE
	root.add_child(frame)
	for p in range(1, 25):
		var c := Cell.new()
		c.setup("point", true, host.look)
		c.pip = p
		c.from_left = p >= 13
		c.tint = host.TEAL if p % 2 == 0 else host.RUST
		c.pressed.connect(host.tap_point.bind(p))
		root.add_child(c)
		cells[p] = c
	bar_me = _pile("bar", 0, true, R.BAR)
	bar_cpu = _pile("bar", 1, false, R.BAR)
	off_me = _pile("off", 0, true, 0)
	off_cpu = _pile("off", 1, false, 0)


func _pile(kind: String, owner: int, interactive: bool, pip: int) -> Cell:
	var c := Cell.new()
	c.setup(kind, interactive, host.look)
	c.pip = pip
	c.side_of_pile = owner
	if interactive:
		c.pressed.connect(host.tap_point.bind(pip))
	root.add_child(c)
	return c


# ── layout ──────────────────────────────────────────────────────────────────
func row_height() -> float:
	return clampf(root.size.y / 12.0, MIN_ROW, MAX_ROW)


func place_all() -> void:
	if root == null or frame == null or root.size.x <= 0.0 or host.st.is_empty():
		return
	var w := root.size.x
	var h := root.size.y
	frame.position = Vector2.ZERO
	frame.size = Vector2(w, h)
	var bar_w := clampf(w * 0.14, 48.0, 64.0)
	var side_w := (w - bar_w) / 2.0
	var rh := row_height()
	var y0 := maxf(0.0, (h - 12.0 * rh) / 2.0)
	for p in range(1, 25):
		var c: Cell = cells[p]
		var i: int = p - 13 if p >= 13 else 12 - p
		c.position = Vector2(0.0 if p >= 13 else side_w + bar_w, y0 + i * rh)
		c.size = Vector2(side_w, rh)
	var segs := [2.5, 3.5, 3.5, 2.5]
	var y := y0
	for k in 4:
		var cell: Cell = [off_cpu, bar_cpu, bar_me, off_me][k]
		cell.position = Vector2(side_w, y)
		cell.size = Vector2(bar_w, segs[k] * rh)
		y += segs[k] * rh
	update_marks()


## Counts, marks and accessibility names from the host's current state.
func update_marks() -> void:
	if host.st.is_empty() or cells.is_empty():
		return
	var b0: Array = host.st["b"][0]
	var b1: Array = host.st["b"][1]
	var trail: Array = host.last_cpu_steps if host.cpu_trail_shown() else []
	var came_from := {}
	var went_to := {}
	for e in trail:
		came_from[e["from"]] = true
		went_to[e["to"]] = true
	for p in range(1, 25):
		var c: Cell = cells[p]
		var n0: int = b0[p]
		var n1: int = b1[25 - p]
		c.count = n0 if n0 > 0 else n1
		c.side = 0 if n0 > 0 else (1 if n1 > 0 else -1)
		c.lit = host.dest.has(p)
		c.selected = host.sel_from == p
		c.hinted = host.hint_from == p
		c.hint_to = host.hint_dest == p
		c.movable = host.movable.has(p) and host.sel_from < 0
		c.cpu_from = came_from.has(p)
		c.cpu_to = went_to.has(p)
		c.accessibility_name = _name_point(c)
		c.tooltip_text = c.accessibility_name
		c.queue_redraw()
	bar_me.count = b0[25]
	bar_me.side = 0
	bar_me.selected = host.sel_from == R.BAR
	bar_me.hinted = host.hint_from == R.BAR
	bar_me.accessibility_name = "Your bar, %d checkers%s" % [bar_me.count, ", picked up" if bar_me.selected else ""]
	bar_cpu.count = b1[25]
	bar_cpu.side = 1
	bar_cpu.cpu_from = came_from.has(host.TRAIL_BAR)
	bar_cpu.accessibility_name = "Computer bar, %d checkers%s" % [bar_cpu.count,
		", computer moved from here" if bar_cpu.cpu_from else ""]
	off_me.count = b0[0]
	off_me.lit = host.dest.has(0)
	off_me.hint_to = host.hint_dest == 0
	off_me.accessibility_name = "Your tray, %d borne off%s" % [off_me.count, ", bear off here" if off_me.lit else ""]
	off_cpu.count = b1[0]
	off_cpu.accessibility_name = "Computer tray, %d borne off" % off_cpu.count
	for c in [bar_me, bar_cpu, off_me, off_cpu]:
		(c as Cell).queue_redraw()


func _name_point(c: Cell) -> String:
	var what := "empty"
	if c.count > 0:
		what = "%d of your checkers" % c.count if c.side == 0 else "%d computer checkers" % c.count
		if c.count == 1:
			what = "1 of your checkers" if c.side == 0 else "1 computer checker"
	var extra := ""
	if c.selected:
		extra = ", picked up"
	elif c.lit:
		extra = ", legal move here"
	elif c.hinted:
		extra = ", hint: move this checker"
	elif c.hint_to:
		extra = ", hint: move to here"
	if c.cpu_from:
		extra += ", computer moved from here"
	if c.cpu_to:
		extra += ", computer moved here"
	return "Point %d, %s%s" % [c.pip, what, extra]


func cell_for(pip: int) -> Cell:
	if pip == R.BAR:
		return bar_me
	if pip == 0:
		return off_me
	return cells.get(pip)


## Where a flying checker starts: the newest checker of this cell.
func from_point(pip: int) -> Vector2:
	var c := cell_for(pip)
	return c.top_global() if c != null else Vector2.ZERO


## A checker glides from `start` to the cell's newest slot. State is already updated;
## the landing checker stays hidden until the copy arrives.
func fly(start: Vector2, c: Cell, side: int, layer: Control, seconds: float) -> void:
	if c == null or layer == null or not layer.is_inside_tree():
		return
	var fake := _Flyer.new()
	fake.side = side
	fake.look = host.look
	fake.radius = c._radius()
	fake.size = Vector2(60, 60)
	layer.add_child(fake)
	fake.global_position = start - fake.size / 2.0
	var target: Vector2 = c.landing_global()
	c.hide_top = 1 if c.count > 0 and c.kind != "off" and c.count <= c.cap() else 0
	c.queue_redraw()
	var tw := fake.create_tween()
	tw.tween_property(fake, "global_position", target - fake.size / 2.0, seconds).set_trans(Tween.TRANS_CUBIC).set_ease(Tween.EASE_OUT)
	tw.tween_callback(func() -> void:
		if is_instance_valid(c):
			c.hide_top = 0
			c.queue_redraw()
		if is_instance_valid(fake):
			fake.queue_free())


class _Flyer extends Control:
	var side := 0
	var look: Dictionary = {}
	var radius := 20.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func _draw() -> void:
		var p := load("res://scripts/pieces.gd")
		p.checker(self, size / 2.0, radius + 2.0, side, look)
