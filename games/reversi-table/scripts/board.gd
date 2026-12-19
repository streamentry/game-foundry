extends Control
## The 8x8 board: a felt surface drawn here, 64 square Buttons over it, each holding a Disc.
## show_view() renders the state. play_flips() replays one move's flips ring by ring; it is
## cosmetic only, because the game state is already final when it starts. finish_playback()
## snaps every disc to the final board, so a tap during playback always works.

signal cell_pressed(index: int)

const P = preload("res://scripts/palette.gd")
const DiscView = preload("res://scripts/disc.gd")
const Look = preload("res://scripts/kit/skin.gd")
const RING_STEP := 0.07
const CORNER_DIR := {0: Vector2(1, 1), 7: Vector2(-1, 1), 56: Vector2(1, -1), 63: Vector2(-1, -1)}

var buttons: Array = []
var discs: Array = []
var cell: float = 40.0
var _final: Array = []
var _playing := false
var _tw: Tween = null
var _arrows: Arrows


## Flips of one move grouped by distance from the placed cell (Chebyshev), nearest first.
static func ring_groups(at: int, flips: Array) -> Array:
	var rings: Array = []
	var far := 0
	for f in flips:
		far = maxi(far, _dist(at, int(f)))
	for d in range(1, far + 1):
		var g: Array = []
		for f in flips:
			if _dist(at, int(f)) == d:
				g.append(int(f))
		if not g.is_empty():
			rings.append(g)
	return rings


static func _dist(a: int, b: int) -> int:
	return maxi(absi(a / 8 - b / 8), absi(a % 8 - b % 8))


func build() -> void:
	mouse_filter = Control.MOUSE_FILTER_IGNORE
	var clear := Look.box(Color(0, 0, 0, 0), 0)
	var tint := Look.box(Color(P.LAMP, 0.14), 0)
	var pressed := Look.box(Color(P.LAMP, 0.30), 0)
	for i in 64:
		var b := Button.new()
		b.text = ""
		Look.dress(b, {"normal": clear, "hover": tint, "pressed": pressed, "focus": Look.focus_ring(P.LAMP, 0)})
		b.pressed.connect(func() -> void: cell_pressed.emit(i))
		add_child(b)
		var d := DiscView.new()
		d.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
		d.corner = CORNER_DIR.get(i, Vector2.ZERO)
		b.add_child(d)
		buttons.append(b)
		discs.append(d)
	_arrows = Arrows.new()
	_arrows.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(_arrows)


func button(i: int) -> Button:
	return buttons[i]


func fit(side: float) -> void:
	cell = side / 8.0
	custom_minimum_size = Vector2(side, side)
	for i in 64:
		var b: Button = buttons[i]
		b.position = Vector2((i % 8) * cell, (i / 8) * cell)
		b.size = Vector2(cell, cell)
	queue_redraw()


func centre(i: int) -> Vector2:
	return Vector2((i % 8 + 0.5) * cell, (i / 8 + 0.5) * cell)


func centre_global(i: int) -> Vector2:
	return buttons[i].get_global_rect().get_center()


## view keys: board (64 ints, final), legal (cell -> flip count, the mover's legal moves),
## last (cell or -1), hint (cell or -1), flips (hint's flips), dots (show legal dots),
## arrows (show hint arrows).
func show_view(view: Dictionary) -> void:
	var vals: Array = view["board"]
	var legal: Dictionary = view["legal"]
	var last: int = view["last"]
	var hint: int = view["hint"]
	var dots: bool = view["dots"]
	_final = vals.duplicate()
	for i in 64:
		var d: DiscView = discs[i]
		d.set_marks(dots and legal.has(i), i == last, i == hint)
		if not _playing:
			d.snap(int(vals[i]))
		var b: Button = buttons[i]
		b.accessibility_name = _describe(i, int(vals[i]), legal, last, hint)
	var tips := PackedVector2Array()
	if hint >= 0 and bool(view["arrows"]):
		for f in view["flips"]:
			tips.append(centre(int(f)))
	_arrows.set_arrows(centre(hint) if hint >= 0 else Vector2.ZERO, tips, cell)


func _describe(i: int, v: int, legal: Dictionary, last: int, hint: int) -> String:
	var text := "empty"
	if v != 0:
		text = "ink disc" if v == 1 else "bone disc"
	elif legal.has(i):
		text += ", legal move, flips %d" % int(legal[i])
	if P.CORNERS.has(i):
		text += ", corner"
	if i == last:
		text += ", last move"
	if i == hint:
		text += ", hint"
	return "Row %d, column %d, %s" % [i / 8 + 1, i % 8 + 1, text]


## Plays a move's flips. `before` is the board before the move; `at` the placed cell; `groups`
## from ring_groups(). Returns the playback length in seconds (0 when instant).
func play_flips(before: Array, at: int, side: int, groups: Array, instant: bool) -> float:
	finish_playback()
	for i in 64:
		discs[i].snap(int(before[i]))
	discs[at].snap(side)
	if instant or groups.is_empty():
		for g in groups:
			for c in g:
				discs[c].snap(side)
		return 0.0
	_playing = true
	_tw = create_tween()
	for g in groups:
		_tw.tween_callback(_flip_ring.bind(g, side))
		_tw.tween_interval(RING_STEP)
	_tw.tween_callback(finish_playback)
	return RING_STEP * groups.size() + DiscView.FLIP_HALF * 2.0


func _flip_ring(g: Array, side: int) -> void:
	for c in g:
		discs[c].flip_to(side, DiscView.FLIP_HALF)


## Ends any playback at once and shows the final board.
func finish_playback() -> void:
	if _tw != null and _tw.is_valid():
		_tw.kill()
	_tw = null
	if _playing and _final.size() == 64:
		for i in 64:
			discs[i].snap(int(_final[i]))
	_playing = false


func _draw() -> void:
	var s := cell * 8.0
	draw_rect(Rect2(Vector2.ZERO, Vector2(s, s)), P.FELT)
	for k in range(1, 8):
		draw_line(Vector2(k * cell, 0.0), Vector2(k * cell, s), P.FELT_LINE, 2.0)
		draw_line(Vector2(0.0, k * cell), Vector2(s, k * cell), P.FELT_LINE, 2.0)
	draw_rect(Rect2(Vector2.ZERO, Vector2(s, s)), P.FELT_LINE, false, 6.0)


## Hint arrows: a short shaft from the hint square to each flipped square, with a head.
class Arrows extends Control:
	const P = preload("res://scripts/palette.gd")
	var origin: Vector2 = Vector2.ZERO
	var tips: PackedVector2Array = PackedVector2Array()
	var cell_size: float = 40.0

	func _init() -> void:
		mouse_filter = Control.MOUSE_FILTER_IGNORE

	func set_arrows(from: Vector2, to: PackedVector2Array, cell: float) -> void:
		origin = from
		tips = to
		cell_size = cell
		queue_redraw()

	func _draw() -> void:
		for p in tips:
			var d: Vector2 = p - origin
			if d.length() < 1.0:
				continue
			var n := d.normalized()
			var a := origin + n * cell_size * 0.3
			var b := p - n * cell_size * 0.34
			draw_line(a, b, P.PERSIMMON, 3.0, true)
			var side := n.orthogonal() * cell_size * 0.14
			draw_colored_polygon(PackedVector2Array([b + n * cell_size * 0.12, b - side, b + side]), P.PERSIMMON)
