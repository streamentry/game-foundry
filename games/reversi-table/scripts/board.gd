extends Control
## The 8x8 board: a felt surface drawn here, 64 square Buttons over it, each holding a Disc.
## show_view() renders the state. play_flips() replays one move's flips ring by ring; it is
## cosmetic only, because the game state is already final when it starts. finish_playback()
## snaps every disc to the final board, so a tap during playback always works.

signal cell_pressed(index: int)

const P = preload("res://scripts/palette.gd")
const R = preload("res://scripts/rules.gd")
const DiscView = preload("res://scripts/disc.gd")
const Look = preload("res://scripts/kit/skin.gd")
const Words = preload("res://scripts/words.gd")
const RING_STEP := 0.07
const CORNER_DIR := {0: Vector2(1, 1), 7: Vector2(-1, 1), 56: Vector2(1, -1), 63: Vector2(-1, -1)}
## The smallest board the game draws: 40 px squares.
const MIN_SIDE := 320.0
## With Larger text the page may scroll, so squares keep 44 px.
const LARGE_SIDE := 352.0

var buttons: Array = []
var discs: Array = []
var cell: float = 40.0
var _final: Array = []
var _playing := false
var _tw: Tween = null
var _arrows: Arrows


## Board side for a column: the width, or the room left for it when that is less (never below `least`).
static func side_for(width: float, room: float, least: float) -> float:
	return floorf(minf(width, maxf(room, least)))

## Height of the rows stacked in a column except `holder`, with `sep` between every row.
static func stacked_height(rows: Array, holder: Control, sep: int) -> float:
	var total := 0.0
	for c in rows:
		if c != holder:
			total += (c as Control).get_combined_minimum_size().y
	return total + sep * (rows.size() - 1)

## Centres `view` in its holder: the free height is split above and below.
static func centre_in(holder: Control, view: Control) -> void:
	var side := view.size.x
	view.position = Vector2(floorf((holder.size.x - side) * 0.5), floorf((holder.size.y - side) * 0.5))

## A corner taken: a LAMP ring that grows and fades over `at` (a global point) on the overlay `layer`.
static func corner_ring(layer: Control, at: Vector2) -> void:
	var ring := Panel.new()
	var sb := StyleBoxFlat.new()
	sb.draw_center = false
	sb.border_color = P.LAMP
	sb.set_border_width_all(4)
	sb.set_corner_radius_all(40)
	ring.add_theme_stylebox_override("panel", sb)
	ring.mouse_filter = Control.MOUSE_FILTER_IGNORE
	ring.size = Vector2(64, 64)
	ring.pivot_offset = Vector2(32, 32)
	ring.position = at - layer.get_global_rect().position - Vector2(32, 32)
	layer.add_child(ring)
	var tw := layer.create_tween().set_parallel(true)
	tw.tween_property(ring, "scale", Vector2(1.6, 1.6), 0.5)
	tw.tween_property(ring, "modulate:a", 0.0, 0.5)
	tw.chain().tween_callback(ring.queue_free)

## Replay numbers: the first `shown` cells of a replay, numbered 1, 2, 3...
static func numbers_for(cells: Array, shown: int) -> Dictionary:
	var out := {}
	for k in mini(shown, cells.size()):
		out[int(cells[k])] = k + 1
	return out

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

## The most recent consecutive moves by the opponent of the side to move (for a finished game, the
## mover of the last entry), oldest first. Entry k was made by history[k-1].side. Two or more when
## the other side had to pass in between. Each item: {cell, side, before, flips}.
static func last_turn(history: Array) -> Array:
	var n := history.size()
	var out: Array = []
	if n < 2:
		return out
	var last_side := int(history[n - 1]["side"])
	var target := -last_side
	if last_side == 0:
		target = int(history[n - 2]["side"])
	if target == 0:
		return out
	for k in range(n - 1, 0, -1):
		var mover := int(history[k - 1]["side"])
		if mover != target:
			break
		var before: Array = history[k - 1]["board"]
		var after: Array = history[k]["board"]
		var cell := int(history[k]["last"])
		out.push_front({"cell": cell, "side": mover, "before": before, "flips": flips_between(before, after, cell)})
	return out

## Squares that changed colour between two boards, other than the placed square, ascending.
static func flips_between(before: Array, after: Array, cell: int) -> Array:
	var out: Array = []
	for i in 64:
		if i != cell and int(before[i]) != 0 and int(before[i]) != int(after[i]):
			out.append(i)
	return out

## Seeded random games until a history where the computer (Bone) moved twice in a row and Ink is to
## move. Returns the history, or [] when no such game is found.
static func find_again_history() -> Array:
	var r := RandomNumberGenerator.new()
	r.seed = 91
	for g in 400:
		var b: Array = R.start()
		var side := R.INK
		var hist: Array = [{"board": b, "side": side, "last": -1}]
		for ply in 120:
			var moves: Array = R.legal_moves(b, side)
			if moves.is_empty():
				break
			var pick: Dictionary = moves[r.randi_range(0, moves.size() - 1)]
			var cell := int(pick["cell"])
			b = R.apply(b, side, cell)
			side = R.next_side(b, side)
			hist.append({"board": b, "side": side, "last": cell})
			if side == R.INK and last_turn(hist).size() >= 2:
				return hist
			if side == 0:
				break
	return []

## Seeded random games until Ink has a pass-forcing or corner move: {board, cell} or {}.
static func find_position(want_pass: bool) -> Dictionary:
	var r := RandomNumberGenerator.new()
	r.seed = 77
	for g in 300:
		var b: Array = R.start()
		var side := R.INK
		for ply in 120:
			var moves: Array = R.legal_moves(b, side)
			if moves.is_empty():
				break
			if side == R.INK:
				for m in moves:
					var c: int = int(m["cell"])
					var hit: bool = R.next_side(R.apply(b, R.INK, c), R.INK) == R.INK if want_pass else P.CORNERS.has(c)
					if hit:
						return {"board": b, "cell": c}
			var pick: Dictionary = moves[r.randi_range(0, moves.size() - 1)]
			b = R.apply(b, side, int(pick["cell"]))
			side = R.next_side(b, side)
			if side == 0:
				break
	return {}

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
	size = Vector2(side, side)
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
	var numbers: Dictionary = view.get("numbers", {})
	_final = vals.duplicate()
	for i in 64:
		var d: DiscView = discs[i]
		d.set_marks(dots and legal.has(i), i == last, i == hint)
		d.set_number(int(numbers.get(i, 0)))
		if not _playing:
			d.snap(int(vals[i]))
		var b: Button = buttons[i]
		b.accessibility_name = Words.spoken_square(i, int(vals[i]), int(legal.get(i, 0)), i == last, i == hint, int(numbers.get(i, 0)))
	var tips := PackedVector2Array()
	if hint >= 0 and bool(view["arrows"]):
		for f in view["flips"]:
			tips.append(centre(int(f)))
	_arrows.set_arrows(centre(hint) if hint >= 0 else Vector2.ZERO, tips, cell)

## Plays a move's flips. `before` is the board before the move; `at` the placed cell; `groups`
## from ring_groups(). Returns the playback length in seconds (0 when instant).
func play_flips(before: Array, at: int, side: int, groups: Array, instant: bool, after: Array = []) -> float:
	finish_playback()
	if after.size() == 64:
		_final = after.duplicate()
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
